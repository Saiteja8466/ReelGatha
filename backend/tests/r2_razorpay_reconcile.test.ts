import assert from 'node:assert/strict';
import fs from 'node:fs';
import type http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { Readable } from 'node:stream';
import { after, before, describe, test } from 'node:test';
import {
  DeleteObjectCommand,
  GetObjectCommand,
  HeadObjectCommand,
  PutObjectCommand,
  type S3Client,
} from '@aws-sdk/client-s3';
import { createReelGathaApp, type AppInstance } from '../src/app.js';
import { loadConfig } from '../src/config/env.js';
import {
  CloudflareR2StorageAdapter,
  validateR2Config,
} from '../src/services/r2StorageAdapter.js';
import { setRazorpayFetchForTesting } from '../src/services/razorpayService.js';
import { setR2AdapterFactoryForTesting } from '../src/services/storageService.js';
import { createHmacSha256Hex } from '../src/utils/crypto.js';

function createMockS3Client(): {
  client: S3Client;
  objects: Map<string, { body: Buffer; contentType: string }>;
} {
  const objects = new Map<string, { body: Buffer; contentType: string }>();

  const mockClient = {
    async send(cmd: any) {
      if (cmd instanceof PutObjectCommand) {
        const key = String(cmd.input.Key);
        const buf = Buffer.isBuffer(cmd.input.Body)
          ? cmd.input.Body
          : Buffer.from(cmd.input.Body);
        objects.set(key, {
          body: buf,
          contentType: String(cmd.input.ContentType || 'application/octet-stream'),
        });
        return { ETag: '"mock-etag"', $metadata: { httpStatusCode: 200 } };
      }

      if (cmd instanceof HeadObjectCommand) {
        const found = objects.get(String(cmd.input.Key));
        if (!found) {
          const err: any = new Error('NotFound');
          err.name = 'NotFound';
          err.$metadata = { httpStatusCode: 404 };
          throw err;
        }
        return {
          ContentLength: found.body.length,
          ContentType: found.contentType,
          $metadata: { httpStatusCode: 200 },
        };
      }

      if (cmd instanceof GetObjectCommand) {
        const found = objects.get(String(cmd.input.Key));
        if (!found) {
          const err: any = new Error('NoSuchKey');
          err.name = 'NoSuchKey';
          err.$metadata = { httpStatusCode: 404 };
          throw err;
        }
        const range = cmd.input.Range as string | undefined;
        if (range) {
          const match = /^bytes=(\d*)-(\d*)$/.exec(range.trim());
          const start = match?.[1] ? Number.parseInt(match[1], 10) : 0;
          const end = Math.min(
            match?.[2] ? Number.parseInt(match[2], 10) : found.body.length - 1,
            found.body.length - 1,
          );
          const slice = found.body.subarray(start, end + 1);
          return {
            Body: Readable.from([slice]),
            ContentLength: slice.length,
            ContentRange: `bytes ${start}-${end}/${found.body.length}`,
            ContentType: found.contentType,
            $metadata: { httpStatusCode: 206 },
          };
        }
        return {
          Body: Readable.from([found.body]),
          ContentLength: found.body.length,
          ContentType: found.contentType,
          $metadata: { httpStatusCode: 200 },
        };
      }

      if (cmd instanceof DeleteObjectCommand) {
        objects.delete(String(cmd.input.Key));
        return { $metadata: { httpStatusCode: 204 } };
      }

      throw new Error(`Unsupported mock S3 command: ${cmd?.constructor?.name}`);
    },
  } as unknown as S3Client;

  return { client: mockClient, objects };
}

describe('Cloudflare R2 S3 Adapter & Razorpay Test-Mode Reconciliation', () => {
  let instance: AppInstance;
  let server: http.Server;
  let baseUrl = '';
  let tempRoot = '';
  const mockS3 = createMockS3Client();

  before(async () => {
    tempRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'reelgatha-r2-rp-test-'));
    const cfg = loadConfig({
      port: 0,
      sqlitePath: path.join(tempRoot, 'r2.db'),
      uploadDir: path.join(tempRoot, 'storage'),
      jwtSecret: 'test-r2-jwt-secret-min-32-chars-value',
      streamSigningSecret: 'test-r2-stream-secret-min-32-chars-val',
      storageMode: 'cloudflare_r2',
      cloudflareR2: {
        accountId: 'testacct123',
        bucket: 'reelgatha-media',
        accessKeyId: 'test_r2_ak',
        secretAccessKey: 'test_r2_sk',
        publicUrl: '',
      },
      razorpayMode: 'razorpay_test',
      razorpayKeyId: 'rzp_test_unit_key_id',
      razorpayKeySecret: 'rzp_test_unit_secret_value',
      razorpayWebhookSecret: 'rzp_test_webhook_secret_val',
      adminBootstrapEmail: 'r2admin@reelgatha.test',
      adminBootstrapPassword: 'StrongAdminPassword!2026',
    });

    setR2AdapterFactoryForTesting(
      (c) => new CloudflareR2StorageAdapter(c.cloudflareR2, mockS3.client),
    );

    instance = createReelGathaApp(cfg);
    await new Promise<void>((resolve) => {
      server = instance.app.listen(0, () => {
        const addr = server.address();
        if (addr && typeof addr === 'object') {
          baseUrl = `http://127.0.0.1:${addr.port}`;
          instance.config.publicBaseUrl = baseUrl;
        }
        resolve();
      });
    });
  });

  after(async () => {
    setR2AdapterFactoryForTesting(null);
    setRazorpayFetchForTesting(null);
    await new Promise<void>((resolve, reject) => {
      server.close((err) => (err ? reject(err) : resolve()));
    });
    await instance.db.close();
    fs.rmSync(tempRoot, { recursive: true, force: true });
  });

  test('validates Cloudflare R2 configuration & handles upload, range retrieval, head, and delete', async () => {
    assert.throws(
      () =>
        validateR2Config({
          accountId: '',
          bucket: 'b',
          accessKeyId: '',
          secretAccessKey: '',
          publicUrl: '',
        }),
      /CLOUDFLARE_R2_NOT_CONFIGURED|missing/i,
    );

    const adapter = new CloudflareR2StorageAdapter(
      instance.config.cloudflareR2,
      mockS3.client,
    );
    const bytes = Buffer.from('REELGATHA_R2_VIDEO_BYTES_1234567890');
    await adapter.uploadBuffer({
      key: 'videos/unit_check.mp4',
      body: bytes,
      contentType: 'video/mp4',
    });
    const head = await adapter.headObject('videos/unit_check.mp4');
    assert.equal(head.exists, true);
    assert.equal(head.contentLength, bytes.length);

    const range = await adapter.getObjectStream({
      key: 'videos/unit_check.mp4',
      rangeHeader: 'bytes=0-9',
    });
    assert.equal(range.statusCode, 206);
    assert.equal(range.contentRange, `bytes 0-9/${bytes.length}`);
    const chunks: Buffer[] = [];
    for await (const c of range.stream) chunks.push(Buffer.from(c));
    assert.equal(Buffer.concat(chunks).toString('utf8'), 'REELGATHA_');

    await adapter.deleteObject('videos/unit_check.mp4');
    const afterDelete = await adapter.headObject('videos/unit_check.mp4');
    assert.equal(afterDelete.exists, false);
  });

  test('E2E Admin R2 upload -> playback-session -> HTTP 206 R2 stream -> delete cleans R2 object', async () => {
    const adminLoginRes = await fetch(`${baseUrl}/api/v1/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'r2admin@reelgatha.test',
        password: 'StrongAdminPassword!2026',
      }),
    });
    const adminJson = (await adminLoginRes.json()) as any;
    const adminToken = adminJson.accessToken as string;

    const dramaRes = await fetch(`${baseUrl}/api/v1/admin/series`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${adminToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        title: 'R2 Drama Test',
        description: 'Stored directly in Cloudflare R2',
        genreId: 'genre_action',
        language: 'en',
        publicationStatus: 'published',
      }),
    });
    const dramaBody = (await dramaRes.json()) as any;
    const seriesId = dramaBody.series.id as string;

    const posterForm = new FormData();
    posterForm.append(
      'file',
      new Blob([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])], {
        type: 'image/png',
      }),
      'poster.png',
    );
    const posterUpload = await fetch(`${baseUrl}/api/v1/admin/series/${seriesId}/poster`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${adminToken}` },
      body: posterForm,
    });
    assert.equal(posterUpload.status, 201);
    const posterJson = (await posterUpload.json()) as any;
    assert.equal(posterJson.storageProvider, 'cloudflare_r2');

    // Artwork proxy fetches cleanly from R2
    const artworkFetch = await fetch(posterJson.posterUrl);
    assert.equal(artworkFetch.status, 200);

    const epRes = await fetch(`${baseUrl}/api/v1/admin/series/${seriesId}/episodes`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${adminToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        episodeNumber: 1,
        title: 'Ep 1: R2 Stream',
        accessRule: 'free',
        publicationStatus: 'published',
      }),
    });
    const epId = ((await epRes.json()) as any).episode.id as string;

    const mp4Bytes = Buffer.from('FTYP_R2_VIDEO_STREAM_BYTES_ABCDEFGHIJKLMNOPQRSTUVWXYZ');
    const vForm = new FormData();
    vForm.append('file', new Blob([mp4Bytes], { type: 'video/mp4' }), 'ep1.mp4');
    const vUpload = await fetch(`${baseUrl}/api/v1/admin/episodes/${epId}/video`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${adminToken}` },
      body: vForm,
    });
    assert.equal(vUpload.status, 201);
    const vJson = (await vUpload.json()) as any;
    assert.equal(vJson.asset.storageProvider, 'cloudflare_r2');
    assert.equal(
      [...mockS3.objects.keys()].some((k) => k.startsWith('videos/')),
      true,
    );

    const sessionRes = await fetch(`${baseUrl}/api/v1/episodes/${epId}/playback-session`, {
      method: 'POST',
    });
    assert.equal(sessionRes.status, 200);
    const sessionBody = (await sessionRes.json()) as any;

    const rangeRes = await fetch(sessionBody.streamUrl, {
      headers: { Range: 'bytes=5-19' },
    });
    assert.equal(rangeRes.status, 206);
    assert.equal(rangeRes.headers.get('content-range'), `bytes 5-19/${mp4Bytes.length}`);
    assert.equal(await rangeRes.text(), 'R2_VIDEO_STREAM');

    const delRes = await fetch(`${baseUrl}/api/v1/admin/series/${seriesId}?confirm=true`, {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${adminToken}` },
    });
    assert.equal(delRes.status, 200);
    assert.equal(
      [...mockS3.objects.keys()].some((k) => k.startsWith('videos/')),
      false,
    );
  });

  test('Razorpay test-mode order creation, reconciliation, dispute webhook & live credential guard work properly', async () => {
    // Register a regular viewer
    const regRes = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        fullName: 'Reconcile Tester',
        email: 'reconcile@reelgatha.test',
        password: 'Password!1234',
      }),
    });
    const viewerToken = ((await regRes.json()) as any).accessToken as string;

    // Sandbox complete MUST fail with 403 in razorpay_test mode
    const sandboxDenied = await fetch(`${baseUrl}/api/v1/payments/razorpay/sandbox-complete`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${viewerToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ razorpay_order_id: 'order_dummy' }),
    });
    assert.equal(sandboxDenied.status, 403);

    // Mock Razorpay Orders & Payments REST API
    setRazorpayFetchForTesting(async (url, init) => {
      const target = String(url);
      if (target === 'https://api.razorpay.com/v1/orders' && init?.method === 'POST') {
        return new Response(JSON.stringify({ id: 'order_rp_test_999' }), {
          status: 200,
          headers: { 'Content-Type': 'application/json' },
        });
      }
      if (target === 'https://api.razorpay.com/v1/orders/order_rp_test_999/payments') {
        return new Response(
          JSON.stringify({
            items: [
              {
                id: 'pay_rp_captured_999',
                status: 'captured',
                amount: 69900,
                currency: 'INR',
              },
            ],
          }),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        );
      }
      throw new Error(`Unexpected external fetch in test: ${target}`);
    });

    const createOrderRes = await fetch(`${baseUrl}/api/v1/payments/razorpay/create-order`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${viewerToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        productType: 'membership',
        planCode: 'reelgatha_premium_monthly_699',
      }),
    });
    assert.equal(createOrderRes.status, 201);
    const orderData = (await createOrderRes.json()) as any;
    assert.equal(orderData.orderId, 'order_rp_test_999');
    assert.equal(orderData.razorpayMode, 'razorpay_test');

    // Dropped client callback recovered via Payment Reconciliation endpoint!
    const reconcileRes = await fetch(
      `${baseUrl}/api/v1/payments/razorpay/reconcile/${orderData.transactionId}`,
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${viewerToken}` },
      },
    );
    assert.equal(reconcileRes.status, 200);
    const reconcileData = (await reconcileRes.json()) as any;
    assert.equal(reconcileData.reconciled, true);
    assert.equal(reconcileData.status, 'verified');

    // Membership is now active across catalog
    const ep7Res = await fetch(
      `${baseUrl}/api/v1/episodes/series_monsoon_contract_ep_7/playback-session`,
      { method: 'POST', headers: { Authorization: `Bearer ${viewerToken}` } },
    );
    assert.equal(ep7Res.status, 200);
    assert.equal(((await ep7Res.json()) as any).reason, 'membership');

    // Razorpay chargeback dispute webhook revokes membership immediately
    const disputePayload = JSON.stringify({
      event: 'payment.dispute.created',
      payload: { payment: { entity: { id: 'pay_rp_captured_999' } } },
    });
    const disputeSig = createHmacSha256Hex(disputePayload, 'rzp_test_webhook_secret_val');
    const hookRes = await fetch(`${baseUrl}/api/v1/webhooks/razorpay`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-razorpay-signature': disputeSig,
        'x-razorpay-event-id': 'evt_dispute_999',
      },
      body: disputePayload,
    });
    assert.equal(hookRes.status, 200);

    const ep7AfterDispute = await fetch(
      `${baseUrl}/api/v1/episodes/series_monsoon_contract_ep_7/playback-session`,
      { method: 'POST', headers: { Authorization: `Bearer ${viewerToken}` } },
    );
    assert.equal(ep7AfterDispute.status, 403);
  });
});
