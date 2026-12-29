import assert from 'node:assert/strict';
import fs from 'node:fs';
import type http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { after, before, describe, test } from 'node:test';
import { createReelGathaApp, type AppInstance } from '../src/app.js';
import { loadConfig } from '../src/config/env.js';
import { createHmacSha256Hex } from '../src/utils/crypto.js';

describe('ReelGatha End-to-End OTT Backend API & Security Suite', () => {
  let instance: AppInstance;
  let server: http.Server;
  let baseUrl = '';
  let tempRoot = '';
  const testJwtSecret = 'test-jwt-secret-reelgatha-32-chars-minimum-key';
  const testStreamSecret = 'test-stream-secret-reelgatha-32-chars-min';
  const adminEmail = 'founder.admin@reelgatha.test';
  const adminPassword = 'StrongAdminPassword!2026';

  let userAToken = '';
  let userBToken = '';
  let adminToken = '';
  let referCodeA = '';

  async function apiJson<T = any>(
    endpoint: string,
    options: RequestInit & { token?: string } = {},
  ): Promise<{ status: number; body: T }> {
    const headers: Record<string, string> = {
      ...(options.headers as Record<string, string> | undefined),
    };
    if (options.token) {
      headers.Authorization = `Bearer ${options.token}`;
    }
    if (options.body && !(options.body instanceof FormData) && !headers['Content-Type']) {
      headers['Content-Type'] = 'application/json';
    }
    const res = await fetch(`${baseUrl}${endpoint}`, {
      ...options,
      headers,
    });
    const text = await res.text();
    let parsed: any = text;
    try {
      parsed = JSON.parse(text);
    } catch {
      // plain text or binary response
    }
    return { status: res.status, body: parsed as T };
  }

  before(async () => {
    tempRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'reelgatha-api-test-'));
    const sqlitePath = path.join(tempRoot, 'test.db');
    const uploadDir = path.join(tempRoot, 'storage');

    const provisionalConfig = loadConfig({
      port: 0,
      sqlitePath,
      uploadDir,
      jwtSecret: testJwtSecret,
      streamSigningSecret: testStreamSecret,
      razorpayMode: 'sandbox_local',
      razorpayKeySecret: 'rzp_test_secret_for_unit_suite',
      razorpayWebhookSecret: 'rzp_webhook_secret_for_unit_suite',
      adminBootstrapEmail: adminEmail,
      adminBootstrapPassword: adminPassword,
      adminBootstrapName: 'Founder Test Admin',
    });

    instance = createReelGathaApp(provisionalConfig);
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
    await new Promise<void>((resolve, reject) => {
      server.close((err) => (err ? reject(err) : resolve()));
    });
    await instance.db.close();
    fs.rmSync(tempRoot, { recursive: true, force: true });
  });

  test('health endpoint & seeded catalog pagination return full Indian drama catalog', async () => {
    const health = await apiJson('/health');
    assert.equal(health.status, 200);
    assert.equal(health.body.status, 'ok');
    assert.equal(health.body.dbMode, 'sqlite');

    const bootstrap = await apiJson('/api/v1/catalog/bootstrap');
    assert.equal(bootstrap.status, 200);
    assert.equal(bootstrap.body.genres.length, 10);
    assert.equal(bootstrap.body.membershipPlans.length, 3);
    assert.equal(bootstrap.body.allSeries.length, 10);

    const detail = await apiJson('/api/v1/catalog/series/series_hyderabad_heir?page=1&limit=10');
    assert.equal(detail.status, 200);
    assert.equal(detail.body.episodes.length, 10);
    assert.equal(detail.body.pagination.total, 36);
    assert.equal(detail.body.pagination.hasMore, true);
    assert.equal(detail.body.seasons.length, 1);
    assert.ok(detail.body.series.castInfo.length >= 2);
    // Episodes 1-6 free for guests, 7-10 locked requiring login
    assert.equal(detail.body.episodes[0].isFree, true);
    assert.equal(detail.body.episodes[0].isLocked, false);
    assert.equal(detail.body.episodes[6].isLocked, true);
    assert.equal(detail.body.episodes[6].requiresLogin, true);
  });

  test('guest mode allows free episodes 1-6, blocks ep 7+ and protected endpoints', async () => {
    const freeEp = await apiJson('/api/v1/episodes/series_hyderabad_heir_ep_6/playback-session', {
      method: 'POST',
    });
    assert.equal(freeEp.status, 200);
    assert.equal(freeEp.body.authorized, true);
    assert.equal(freeEp.body.reason, 'free_episode');

    const lockedEp = await apiJson('/api/v1/episodes/series_hyderabad_heir_ep_7/playback-session', {
      method: 'POST',
    });
    assert.equal(lockedEp.status, 403);
    assert.equal(lockedEp.body.error.code, 'LOGIN_REQUIRED');

    const guestWallet = await apiJson('/api/v1/wallet/summary');
    assert.equal(guestWallet.status, 401);
  });

  test('registration, referral rewards, IST daily check-in, and coin unlock work atomically', async () => {
    const regA = await apiJson('/api/v1/auth/register', {
      method: 'POST',
      body: JSON.stringify({
        fullName: 'Aarav Viewer',
        email: 'aarav@reelgatha.test',
        password: 'Password!1234',
        preferredLanguage: 'te',
      }),
    });
    assert.equal(regA.status, 201);
    userAToken = regA.body.accessToken;
    referCodeA = regA.body.user.referralCode;
    assert.equal(regA.body.wallet.balanceCoins, 25);

    const regB = await apiJson('/api/v1/auth/register', {
      method: 'POST',
      body: JSON.stringify({
        fullName: 'Bhavna Viewer',
        email: 'bhavna@reelgatha.test',
        password: 'Password!1234',
        referralCode: referCodeA,
      }),
    });
    assert.equal(regB.status, 201);
    userBToken = regB.body.accessToken;
    assert.equal(regB.body.wallet.balanceCoins, 50);

    // Self-referral or duplicate referral must be rejected
    const dupRef = await apiJson('/api/v1/wallet/apply-referral', {
      method: 'POST',
      token: userAToken,
      body: JSON.stringify({ referralCode: referCodeA }),
    });
    assert.equal(dupRef.status, 400);
    assert.equal(dupRef.body.error.code, 'SELF_REFERRAL_FORBIDDEN');

    // User A now has 25 welcome + 50 referral = 75 coins; daily checkin adds +15 -> 90 coins
    const checkin = await apiJson('/api/v1/wallet/checkin', {
      method: 'POST',
      token: userAToken,
    });
    assert.equal(checkin.status, 201);
    assert.equal(checkin.body.balanceCoins, 90);

    const checkinAgain = await apiJson('/api/v1/wallet/checkin', {
      method: 'POST',
      token: userAToken,
    });
    assert.equal(checkinAgain.status, 409);
    assert.equal(checkinAgain.body.error.code, 'ALREADY_CHECKED_IN');

    // Spend 30 coins to unlock ep 7 -> balance 60; repeat does NOT spend again
    const coinUnlock = await apiJson('/api/v1/wallet/unlock-episode', {
      method: 'POST',
      token: userAToken,
      body: JSON.stringify({ episodeId: 'series_hyderabad_heir_ep_7' }),
    });
    assert.equal(coinUnlock.status, 201);
    assert.equal(coinUnlock.body.balanceCoins, 60);

    const coinUnlockAgain = await apiJson('/api/v1/wallet/unlock-episode', {
      method: 'POST',
      token: userAToken,
      body: JSON.stringify({ episodeId: 'series_hyderabad_heir_ep_7' }),
    });
    assert.equal(coinUnlockAgain.status, 409);

    const ep7Session = await apiJson('/api/v1/episodes/series_hyderabad_heir_ep_7/playback-session', {
      method: 'POST',
      token: userAToken,
    });
    assert.equal(ep7Session.status, 200);
    assert.equal(ep7Session.body.reason, 'episode_unlock');
  });

  test('rewarded ad unlocks reject free eps, reject duplicate proof, and enforce 10/day IST cap', async () => {
    const freeAttempt = await apiJson('/api/v1/monetization/rewarded-ad/verify', {
      method: 'POST',
      token: userBToken,
      body: JSON.stringify({
        episodeId: 'series_hyderabad_heir_ep_1',
        adVerificationId: 'ad_free_attempt_1',
      }),
    });
    assert.equal(freeAttempt.status, 400);
    assert.equal(freeAttempt.body.error.code, 'EPISODE_ALREADY_FREE');

    for (let ep = 7; ep <= 16; ep += 1) {
      const unlock = await apiJson('/api/v1/monetization/rewarded-ad/verify', {
        method: 'POST',
        token: userBToken,
        body: JSON.stringify({
          episodeId: `series_hyderabad_heir_ep_${ep}`,
          adVerificationId: `ad_proof_unique_${ep}`,
        }),
      });
      assert.equal(unlock.status, 201);
      assert.equal(unlock.body.dailyAdUsed, ep - 6);
    }

    const dupProof = await apiJson('/api/v1/monetization/rewarded-ad/verify', {
      method: 'POST',
      token: userBToken,
      body: JSON.stringify({
        episodeId: 'series_hyderabad_heir_ep_17',
        adVerificationId: 'ad_proof_unique_7',
      }),
    });
    assert.equal(dupProof.status, 409);
    assert.equal(dupProof.body.error.code, 'DUPLICATE_AD_VERIFICATION');

    const eleventh = await apiJson('/api/v1/monetization/rewarded-ad/verify', {
      method: 'POST',
      token: userBToken,
      body: JSON.stringify({
        episodeId: 'series_hyderabad_heir_ep_17',
        adVerificationId: 'ad_proof_unique_17',
      }),
    });
    assert.equal(eleventh.status, 429);
    assert.equal(eleventh.body.error.code, 'DAILY_AD_QUOTA_REACHED');
  });

  test('admin RBAC, drama creation, multipart video upload, HTTP 206 streaming & Razorpay passes/membership', async () => {
    // Non-admin rejected
    const forbidden = await apiJson('/api/v1/admin/overview', { token: userAToken });
    assert.equal(forbidden.status, 403);

    const adminLogin = await apiJson('/api/v1/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email: adminEmail, password: adminPassword }),
    });
    assert.equal(adminLogin.status, 200);
    adminToken = adminLogin.body.accessToken;
    assert.equal(adminLogin.body.user.adminRole, 'super_admin');

    // Create a brand new original drama in draft
    const createdDrama = await apiJson('/api/v1/admin/series', {
      method: 'POST',
      token: adminToken,
      body: JSON.stringify({
        title: 'Guntur Shadows',
        description: 'An original vertical suspense drama produced for ReelGatha.',
        genreId: 'genre_thriller',
        language: 'te',
        castInfo: [{ name: 'Kiran Sai', role: 'Lead', characterName: 'Inspector Ajay' }],
        freeEpisodeCount: 1,
        seriesPricePaise: 200,
        publicationStatus: 'draft',
      }),
    });
    assert.equal(createdDrama.status, 201);
    const seriesId = createdDrama.body.series.id;

    // Draft series hidden from public catalog until published
    const publicBefore = await apiJson(`/api/v1/catalog/series/${seriesId}`);
    assert.equal(publicBefore.status, 404);

    // Upload poster PNG
    const posterForm = new FormData();
    posterForm.append(
      'file',
      new Blob([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])], {
        type: 'image/png',
      }),
      'poster.png',
    );
    const posterRes = await fetch(`${baseUrl}/api/v1/admin/series/${seriesId}/poster`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${adminToken}` },
      body: posterForm,
    });
    assert.equal(posterRes.status, 201);

    // Create Ep 1 (free) and Ep 2 (locked standard)
    const ep1Res = await apiJson(`/api/v1/admin/series/${seriesId}/episodes`, {
      method: 'POST',
      token: adminToken,
      body: JSON.stringify({
        episodeNumber: 1,
        title: 'Ep 1: First Clue',
        accessRule: 'free',
        publicationStatus: 'published',
      }),
    });
    assert.equal(ep1Res.status, 201);
    const ep1Id = ep1Res.body.episode.id;

    const ep2Res = await apiJson(`/api/v1/admin/series/${seriesId}/episodes`, {
      method: 'POST',
      token: adminToken,
      body: JSON.stringify({
        episodeNumber: 2,
        title: 'Ep 2: Locked Evidence',
        accessRule: 'standard',
        publicationStatus: 'published',
      }),
    });
    assert.equal(ep2Res.status, 201);
    const ep2Id = ep2Res.body.episode.id;

    // Upload real MP4 byte payload to Ep 1 and Ep 2
    const sampleMp4Bytes = Buffer.from(
      '00000018667479706d703432000000006d70343269736f6dREELGATHA_STREAM_DATA_BLOCK_0123456789ABCDEF',
      'utf8',
    );
    for (const targetEpId of [ep1Id, ep2Id]) {
      const videoForm = new FormData();
      videoForm.append('file', new Blob([sampleMp4Bytes], { type: 'video/mp4' }), 'episode.mp4');
      const vRes = await fetch(`${baseUrl}/api/v1/admin/episodes/${targetEpId}/video`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${adminToken}` },
        body: videoForm,
      });
      assert.equal(vRes.status, 201);
    }

    // Publish the new drama
    const publishRes = await apiJson(`/api/v1/admin/series/${seriesId}`, {
      method: 'PATCH',
      token: adminToken,
      body: JSON.stringify({ publicationStatus: 'published' }),
    });
    assert.equal(publishRes.status, 200);

    // Direct video directory bypass must fail with 403
    const directVideoAttempt = await apiJson('/api/v1/media/files/videos/anything.mp4');
    assert.equal(directVideoAttempt.status, 403);

    // Guest streams Ep 1 with HTTP 206 Partial Content byte range
    const guestSession = await apiJson(`/api/v1/episodes/${ep1Id}/playback-session`, {
      method: 'POST',
    });
    assert.equal(guestSession.status, 200);
    assert.equal(guestSession.body.hasVideoMedia, true);
    assert.ok(guestSession.body.streamUrl);

    const rangeRes = await fetch(guestSession.body.streamUrl, {
      headers: { Range: 'bytes=0-15' },
    });
    assert.equal(rangeRes.status, 206);
    assert.equal(
      rangeRes.headers.get('content-range'),
      `bytes 0-15/${sampleMp4Bytes.length}`,
    );
    const chunkBuf = Buffer.from(await rangeRes.arrayBuffer());
    assert.deepEqual(chunkBuf, sampleMp4Bytes.subarray(0, 16));

    // User A is locked from Ep 2 until paying ₹2 series pass
    const lockedEp2 = await apiJson(`/api/v1/episodes/${ep2Id}/playback-session`, {
      method: 'POST',
      token: userAToken,
    });
    assert.equal(lockedEp2.status, 403);

    // Create ₹2 Series Pass Razorpay Order
    const passOrder = await apiJson('/api/v1/payments/razorpay/create-order', {
      method: 'POST',
      token: userAToken,
      body: JSON.stringify({ productType: 'series_pass', seriesId }),
    });
    assert.equal(passOrder.status, 201);
    assert.equal(passOrder.body.amountPaise, 200);
    assert.equal(passOrder.body.currency, 'INR');

    // Tampered HMAC signature MUST be rejected
    const badVerify = await apiJson('/api/v1/payments/razorpay/verify', {
      method: 'POST',
      token: userAToken,
      body: JSON.stringify({
        razorpay_order_id: passOrder.body.orderId,
        razorpay_payment_id: 'pay_tampered_1',
        razorpay_signature: '00'.repeat(32),
      }),
    });
    assert.equal(badVerify.status, 400);
    assert.equal(badVerify.body.error.code, 'INVALID_PAYMENT_SIGNATURE');

    // Valid HMAC signature grants 24-hour Series Pass idempotently
    const paymentId = 'pay_valid_200paise_1';
    const validSig = createHmacSha256Hex(
      `${passOrder.body.orderId}|${paymentId}`,
      'rzp_test_secret_for_unit_suite',
    );
    const goodVerify = await apiJson('/api/v1/payments/razorpay/verify', {
      method: 'POST',
      token: userAToken,
      body: JSON.stringify({
        razorpay_order_id: passOrder.body.orderId,
        razorpay_payment_id: paymentId,
        razorpay_signature: validSig,
      }),
    });
    assert.equal(goodVerify.status, 200);
    assert.equal(goodVerify.body.status, 'verified');
    assert.equal(goodVerify.body.alreadyProcessed, false);

    // Verify 24h duration and idempotency on replay
    const purchasedMs = Date.parse(goodVerify.body.seriesPass.purchasedAt);
    const expiresMs = Date.parse(goodVerify.body.seriesPass.expiresAt);
    assert.equal(expiresMs - purchasedMs, 24 * 60 * 60 * 1000);

    const replayVerify = await apiJson('/api/v1/payments/razorpay/verify', {
      method: 'POST',
      token: userAToken,
      body: JSON.stringify({
        razorpay_order_id: passOrder.body.orderId,
        razorpay_payment_id: paymentId,
        razorpay_signature: validSig,
      }),
    });
    assert.equal(replayVerify.status, 200);
    assert.equal(replayVerify.body.alreadyProcessed, true);

    // User A can now stream Ep 2 (`reason: 'series_pass'`)
    const ep2PassSession = await apiJson(`/api/v1/episodes/${ep2Id}/playback-session`, {
      method: 'POST',
      token: userAToken,
    });
    assert.equal(ep2PassSession.status, 200);
    assert.equal(ep2PassSession.body.reason, 'series_pass');

    // CRITICAL: ₹2 series pass MUST NOT activate membership or unlock other series
    const otherLocked = await apiJson('/api/v1/episodes/series_monsoon_contract_ep_7/playback-session', {
      method: 'POST',
      token: userAToken,
    });
    assert.equal(otherLocked.status, 403);

    // Simulate expiry -> locked again & repeat purchase succeeds
    instance.db.run(
      'UPDATE series_purchases SET expires_at = ? WHERE id = ?',
      new Date(Date.now() - 60_000).toISOString(),
      goodVerify.body.seriesPass.id,
    );
    const expiredCheck = await apiJson(`/api/v1/episodes/${ep2Id}/playback-session`, {
      method: 'POST',
      token: userAToken,
    });
    assert.equal(expiredCheck.status, 403);

    const repeatPassOrder = await apiJson('/api/v1/payments/razorpay/create-order', {
      method: 'POST',
      token: userAToken,
      body: JSON.stringify({ productType: 'series_pass', seriesId }),
    });
    assert.equal(repeatPassOrder.status, 201);

    // ₹699 Membership order + Razorpay webhook capture + cancel (retains period end) + refund (revokes)
    const subOrder = await apiJson('/api/v1/payments/razorpay/create-order', {
      method: 'POST',
      token: userAToken,
      body: JSON.stringify({
        productType: 'membership',
        planCode: 'reelgatha_premium_monthly_699',
      }),
    });
    assert.equal(subOrder.status, 201);
    assert.equal(subOrder.body.amountPaise, 69900);

    const webhookPayload = JSON.stringify({
      event: 'payment.captured',
      payload: {
        payment: {
          entity: {
            id: 'pay_sub_699_webhook_1',
            order_id: subOrder.body.orderId,
            amount: 69900,
            currency: 'INR',
          },
        },
      },
    });
    const badHook = await fetch(`${baseUrl}/api/v1/webhooks/razorpay`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-razorpay-signature': 'invalid' },
      body: webhookPayload,
    });
    assert.equal(badHook.status, 401);

    const hookSig = createHmacSha256Hex(webhookPayload, 'rzp_webhook_secret_for_unit_suite');
    const goodHook = await fetch(`${baseUrl}/api/v1/webhooks/razorpay`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-razorpay-signature': hookSig,
        'x-razorpay-event-id': 'evt_sub_1',
      },
      body: webhookPayload,
    });
    assert.equal(goodHook.status, 200);

    // Membership unlocks series_monsoon_contract ep 7
    const memberAccess = await apiJson('/api/v1/episodes/series_monsoon_contract_ep_7/playback-session', {
      method: 'POST',
      token: userAToken,
    });
    assert.equal(memberAccess.status, 200);
    assert.equal(memberAccess.body.reason, 'membership');

    // Cancelling stops autoRenew while retaining access until current_period_end
    const cancelRes = await apiJson('/api/v1/subscriptions/cancel', {
      method: 'POST',
      token: userAToken,
    });
    assert.equal(cancelRes.status, 200);
    assert.equal(cancelRes.body.status, 'cancelled');
    assert.equal(cancelRes.body.autoRenew, false);

    const cancelledStillActive = await apiJson(
      '/api/v1/episodes/series_monsoon_contract_ep_7/playback-session',
      { method: 'POST', token: userAToken },
    );
    assert.equal(cancelledStillActive.status, 200);
    assert.equal(cancelledStillActive.body.reason, 'membership');

    // Admin refund revokes membership immediately
    const refundRes = await apiJson(
      `/api/v1/admin/transactions/${subOrder.body.transactionId}/refund`,
      {
        method: 'POST',
        token: adminToken,
        body: JSON.stringify({ action: 'refunded', reason: 'Test refund' }),
      },
    );
    assert.equal(refundRes.status, 200);

    const afterRefund = await apiJson(
      '/api/v1/episodes/series_monsoon_contract_ep_7/playback-session',
      { method: 'POST', token: userAToken },
    );
    assert.equal(afterRefund.status, 403);

    // Delete drama requires confirm=true
    const unsafeDelete = await apiJson(`/api/v1/admin/series/${seriesId}`, {
      method: 'DELETE',
      token: adminToken,
    });
    assert.equal(unsafeDelete.status, 400);
    // Delete purchased drama safely archives instead of breaking financial audit FK
    const safeArchive = await apiJson(`/api/v1/admin/series/${seriesId}?confirm=true`, {
      method: 'DELETE',
      token: adminToken,
    });
    assert.equal(safeArchive.status, 200);
    assert.equal(safeArchive.body.archived, true);

    // Unpurchased draft drama hard-deletes cleanly
    const tempDrama = await apiJson('/api/v1/admin/series', {
      method: 'POST',
      token: adminToken,
      body: JSON.stringify({
        title: 'Temporary Draft Drama',
        description: 'Temporary test series for hard delete verification.',
        genreId: 'genre_drama',
      }),
    });
    assert.equal(tempDrama.status, 201);
    const hardDel = await apiJson(`/api/v1/admin/series/${tempDrama.body.series.id}?confirm=true`, {
      method: 'DELETE',
      token: adminToken,
    });
    assert.equal(hardDel.status, 200);
    assert.equal(hardDel.body.deleted, true);
  });
});
