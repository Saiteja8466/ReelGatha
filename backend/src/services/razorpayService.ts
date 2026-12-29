import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { AppError } from '../middleware/errorHandler.js';
import {
  createHmacSha256Hex,
  newId,
  nowIso,
  verifyHmacSha256Hex,
} from '../utils/crypto.js';
import {
  getActiveMembership,
  getActiveSeriesPass,
  OFFICIAL_MONTHLY_PLAN_CODE,
} from './entitlementService.js';

interface SeriesRow {
  id: string;
  title: string;
  series_price_paise: number;
  publication_status: string;
}

interface PlanRow {
  id: string;
  code: string;
  name: string;
  description: string;
  price_paise: number;
  currency: string;
  billing_cycle_days: number;
  benefits_json: string;
  is_active: number;
}

interface TransactionRow {
  id: string;
  user_id: string;
  transaction_type: string;
  provider: string;
  provider_transaction_id: string;
  razorpay_order_id: string | null;
  razorpay_payment_id: string | null;
  product_id: string;
  plan_id: string | null;
  series_id: string | null;
  amount_paise: number;
  currency: string;
  status: string;
  is_sandbox: number;
  verified_at: string | null;
}

export interface CreatedOrderResult {
  transactionId: string;
  orderId: string;
  amountPaise: number;
  currency: 'INR';
  keyId: string;
  razorpayMode: AppConfig['razorpayMode'];
  isSandbox: boolean;
  productType: 'series_pass' | 'membership';
  productId: string;
  productName: string;
  description: string;
  notes: Record<string, string>;
}

export interface VerifiedPaymentResult {
  transactionId: string;
  status: 'verified';
  alreadyProcessed: boolean;
  productType: 'series_pass' | 'membership';
  seriesPass?: {
    id: string;
    seriesId: string;
    purchasedAt: string;
    expiresAt: string;
  };
  subscription?: {
    id: string;
    planCode: string;
    status: string;
    currentPeriodStart: string;
    currentPeriodEnd: string;
    autoRenew: boolean;
  };
}

function getEffectiveSigningSecret(config: AppConfig): string {
  if (config.razorpayMode === 'sandbox_local' && !config.isProduction) {
    return config.razorpayKeySecret || config.jwtSecret;
  }
  if (!config.razorpayKeySecret) {
    throw new AppError(
      503,
      'RAZORPAY_NOT_CONFIGURED',
      'RAZORPAY_KEY_SECRET is not configured on the server.',
    );
  }
  return config.razorpayKeySecret;
}

function getEffectiveWebhookSecret(config: AppConfig): string {
  if (config.razorpayMode === 'sandbox_local' && !config.isProduction) {
    return config.razorpayWebhookSecret || config.jwtSecret;
  }
  if (!config.razorpayWebhookSecret) {
    throw new AppError(
      503,
      'RAZORPAY_WEBHOOK_NOT_CONFIGURED',
      'RAZORPAY_WEBHOOK_SECRET is not configured on the server.',
    );
  }
  return config.razorpayWebhookSecret;
}

let razorpayFetchOverride: typeof fetch | null = null;

export function setRazorpayFetchForTesting(fn: typeof fetch | null): void {
  razorpayFetchOverride = fn;
}

function effectiveFetch(): typeof fetch {
  return razorpayFetchOverride ?? fetch;
}

function assertRazorpayLiveSecurity(config: AppConfig): void {
  if (config.razorpayMode !== 'razorpay_live') return;
  if (
    !config.razorpayKeyId.startsWith('rzp_live_') ||
    !config.razorpayKeySecret.trim() ||
    !config.razorpayWebhookSecret.trim()
  ) {
    throw new AppError(
      503,
      'RAZORPAY_LIVE_NOT_CONFIGURED',
      'Live payments remain disabled until valid rzp_live_* key ID, key secret, and webhook secret are configured.',
    );
  }
}

async function createRemoteRazorpayOrder(
  config: AppConfig,
  params: {
    amountPaise: number;
    receipt: string;
    notes: Record<string, string>;
  },
): Promise<{ id: string }> {
  assertRazorpayLiveSecurity(config);
  if (!config.razorpayKeyId || !config.razorpayKeySecret) {
    throw new AppError(
      503,
      'RAZORPAY_KEYS_MISSING',
      'RAZORPAY_KEY_ID and RAZORPAY_KEY_SECRET are required for razorpay_test/razorpay_live mode.',
    );
  }

  const basicAuth = Buffer.from(
    `${config.razorpayKeyId}:${config.razorpayKeySecret}`,
  ).toString('base64');

  const response = await effectiveFetch()('https://api.razorpay.com/v1/orders', {
    method: 'POST',
    headers: {
      Authorization: `Basic ${basicAuth}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      amount: params.amountPaise,
      currency: 'INR',
      receipt: params.receipt.slice(0, 40),
      notes: params.notes,
    }),
  });

  const payload = (await response.json()) as {
    id?: string;
    error?: { description?: string; code?: string };
  };

  if (!response.ok || !payload.id) {
    throw new AppError(
      502,
      'RAZORPAY_ORDER_FAILED',
      payload.error?.description ||
        `Razorpay order creation failed with HTTP ${response.status}.`,
    );
  }

  return { id: payload.id };
}

export async function createPaymentOrder(
  db: DatabaseClient,
  config: AppConfig,
  params: {
    userId: string;
    productType: 'series_pass' | 'membership';
    seriesId?: string;
    planCode?: string;
    now?: Date;
  },
): Promise<CreatedOrderResult> {
  const now = params.now ?? new Date();
  const ts = nowIso(now);
  const transactionId = newId();
  const isSandbox = config.razorpayMode !== 'razorpay_live';

  let amountPaise = 0;
  let productId = '';
  let productName = '';
  let description = '';
  let planId: string | null = null;
  let seriesId: string | null = null;
  let transactionType: 'series_purchase' | 'subscription_initial' = 'series_purchase';

  if (params.productType === 'series_pass') {
    if (!params.seriesId) {
      throw new AppError(400, 'SERIES_ID_REQUIRED', 'seriesId is required for a series pass.');
    }
    const series = db.get<SeriesRow>(
      'SELECT id, title, series_price_paise, publication_status FROM series WHERE id = ?',
      params.seriesId,
    );
    if (!series || series.publication_status !== 'published') {
      throw new AppError(404, 'SERIES_NOT_FOUND', 'Published series not found.');
    }
    const activePass = getActiveSeriesPass(db, params.userId, series.id, now);
    if (activePass) {
      throw new AppError(
        409,
        'SERIES_PASS_ALREADY_ACTIVE',
        `You already have an active 24-hour pass for ${series.title} until ${activePass.expiresAt}.`,
      );
    }
    amountPaise = series.series_price_paise;
    if (amountPaise <= 0) {
      throw new AppError(400, 'INVALID_SERIES_PRICE', 'Series price must be positive.');
    }
    productId = `series_pass_${series.id}`;
    productName = `${series.title} — 24h Series Pass`;
    description = `One-time 24-hour unlock for all standard episodes of ${series.title}. No recurring charges.`;
    seriesId = series.id;
    transactionType = 'series_purchase';
  } else {
    const requestedCode = params.planCode || OFFICIAL_MONTHLY_PLAN_CODE;
    const plan = db.get<PlanRow>(
      'SELECT * FROM membership_plans WHERE code = ? AND is_active = 1',
      requestedCode,
    );
    if (!plan) {
      throw new AppError(
        404,
        'MEMBERSHIP_PLAN_NOT_FOUND',
        `Membership plan '${requestedCode}' is not available.`,
      );
    }
    const existingMembership = getActiveMembership(db, params.userId, now);
    if (existingMembership && existingMembership.status === 'active') {
      throw new AppError(
        409,
        'MEMBERSHIP_ALREADY_ACTIVE',
        `You already have an active ${existingMembership.planCode} membership until ${existingMembership.currentPeriodEnd}.`,
      );
    }
    amountPaise = plan.price_paise;
    productId = plan.code;
    productName = plan.name;
    description = plan.description;
    planId = plan.id;
    transactionType = 'subscription_initial';
  }

  const notes: Record<string, string> = {
    reelgatha_transaction_id: transactionId,
    user_id: params.userId,
    product_type: params.productType,
    product_id: productId,
    ...(seriesId ? { series_id: seriesId } : {}),
  };

  let orderId: string;
  if (config.razorpayMode === 'sandbox_local') {
    orderId = `order_rg_sandbox_${newId().replace(/-/g, '').slice(0, 14)}`;
  } else {
    const remote = await createRemoteRazorpayOrder(config, {
      amountPaise,
      receipt: transactionId,
      notes,
    });
    orderId = remote.id;
  }

  db.run(
    `INSERT INTO payment_transactions (
      id, user_id, transaction_type, provider, provider_transaction_id,
      razorpay_order_id, razorpay_signature_verified, product_id, plan_id, series_id,
      amount_paise, currency, status, is_sandbox, created_at, updated_at
    ) VALUES (?, ?, ?, 'razorpay', ?, ?, 0, ?, ?, ?, ?, 'INR', 'pending', ?, ?, ?)`,
    transactionId,
    params.userId,
    transactionType,
    orderId,
    orderId,
    productId,
    planId,
    seriesId,
    amountPaise,
    isSandbox ? 1 : 0,
    ts,
    ts,
  );

  return {
    transactionId,
    orderId,
    amountPaise,
    currency: 'INR',
    keyId: config.razorpayKeyId || 'rzp_test_sandbox_local',
    razorpayMode: config.razorpayMode,
    isSandbox,
    productType: params.productType,
    productId,
    productName,
    description,
    notes,
  };
}

export function verifyAndGrantRazorpayPayment(
  db: DatabaseClient,
  config: AppConfig,
  params: {
    userId: string;
    orderId: string;
    paymentId: string;
    signature: string;
    now?: Date;
  },
): VerifiedPaymentResult {
  const now = params.now ?? new Date();
  const ts = nowIso(now);

  if (!params.orderId || !params.paymentId || !params.signature) {
    throw new AppError(
      400,
      'PAYMENT_PROOF_REQUIRED',
      'razorpay_order_id, razorpay_payment_id, and razorpay_signature are all required.',
    );
  }

  const secret = getEffectiveSigningSecret(config);
  const expectedPayload = `${params.orderId}|${params.paymentId}`;
  const isSignatureValid = verifyHmacSha256Hex(
    expectedPayload,
    secret,
    params.signature,
  );

  if (!isSignatureValid) {
    throw new AppError(
      400,
      'INVALID_PAYMENT_SIGNATURE',
      'Razorpay payment signature verification failed.',
    );
  }

  return db.transaction(() => {
    const tx = db.get<TransactionRow>(
      'SELECT * FROM payment_transactions WHERE razorpay_order_id = ? AND user_id = ?',
      params.orderId,
      params.userId,
    );

    if (!tx) {
      throw new AppError(
        404,
        'PAYMENT_ORDER_NOT_FOUND',
        'No pending payment order was found for this account.',
      );
    }

    if (tx.currency !== 'INR') {
      throw new AppError(400, 'INVALID_CURRENCY', 'Only INR payments are accepted.');
    }

    if (tx.status === 'refunded' || tx.status === 'chargeback') {
      throw new AppError(
        409,
        'PAYMENT_REVOKED',
        `Cannot grant entitlement for a ${tx.status} transaction.`,
      );
    }

    // Prevent reusing the same razorpay_payment_id across different orders
    const duplicatePayment = db.get<{ id: string }>(
      'SELECT id FROM payment_transactions WHERE razorpay_payment_id = ? AND id <> ?',
      params.paymentId,
      tx.id,
    );
    if (duplicatePayment) {
      throw new AppError(
        409,
        'DUPLICATE_PAYMENT_ID',
        'This Razorpay payment ID has already been applied to another transaction.',
      );
    }

    // Idempotent retry on already-verified same order & payment ID
    if (tx.status === 'verified' && tx.razorpay_payment_id === params.paymentId) {
      if (tx.transaction_type === 'series_purchase') {
        const existingPass = db.get<{
          id: string;
          series_id: string;
          purchased_at: string;
          expires_at: string;
        }>(
          'SELECT id, series_id, purchased_at, expires_at FROM series_purchases WHERE transaction_id = ?',
          tx.id,
        );
        return {
          transactionId: tx.id,
          status: 'verified',
          alreadyProcessed: true,
          productType: 'series_pass',
          ...(existingPass
            ? {
                seriesPass: {
                  id: existingPass.id,
                  seriesId: existingPass.series_id,
                  purchasedAt: existingPass.purchased_at,
                  expiresAt: existingPass.expires_at,
                },
              }
            : {}),
        };
      }

      const existingSub = db.get<{
        id: string;
        plan_code: string;
        status: string;
        current_period_start: string;
        current_period_end: string;
        auto_renew: number;
      }>(
        'SELECT id, plan_code, status, current_period_start, current_period_end, auto_renew FROM subscriptions WHERE latest_transaction_id = ?',
        tx.id,
      );
      return {
        transactionId: tx.id,
        status: 'verified',
        alreadyProcessed: true,
        productType: 'membership',
        ...(existingSub
          ? {
              subscription: {
                id: existingSub.id,
                planCode: existingSub.plan_code,
                status: existingSub.status,
                currentPeriodStart: existingSub.current_period_start,
                currentPeriodEnd: existingSub.current_period_end,
                autoRenew: existingSub.auto_renew === 1,
              },
            }
          : {}),
      };
    }

    if (tx.status !== 'pending') {
      throw new AppError(
        409,
        'ORDER_ALREADY_FINALIZED',
        `Payment order is already in status '${tx.status}'.`,
      );
    }

    if (tx.transaction_type === 'series_purchase') {
      if (!tx.series_id) {
        throw new AppError(400, 'MISSING_SERIES_ID', 'Order is missing series_id.');
      }
      const series = db.get<SeriesRow>(
        'SELECT id, title, series_price_paise, publication_status FROM series WHERE id = ?',
        tx.series_id,
      );
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Target series does not exist.');
      }
      if (tx.amount_paise !== series.series_price_paise) {
        throw new AppError(
          400,
          'AMOUNT_MISMATCH',
          'Transaction amount does not match authoritative series price.',
        );
      }

      db.run(
        `UPDATE payment_transactions
         SET provider_transaction_id = ?, razorpay_payment_id = ?, razorpay_signature_verified = 1,
             status = 'verified', raw_verification_payload = ?, verified_at = ?, updated_at = ?
         WHERE id = ?`,
        params.paymentId,
        params.paymentId,
        JSON.stringify({
          orderId: params.orderId,
          paymentId: params.paymentId,
          method: 'hmac_sha256',
        }),
        ts,
        ts,
        tx.id,
      );

      // Grant exactly 24-hour series access from verified payment time; never activates membership
      const expiresAt = nowIso(new Date(now.getTime() + 24 * 60 * 60 * 1000));
      const purchaseId = newId();
      db.run(
        `INSERT INTO series_purchases (id, user_id, series_id, transaction_id, status, purchased_at, expires_at)
         VALUES (?, ?, ?, ?, 'active', ?, ?)`,
        purchaseId,
        params.userId,
        series.id,
        tx.id,
        ts,
        expiresAt,
      );

      db.run(
        `INSERT INTO notifications (id, user_id, title, body, notification_type, series_id, is_read, created_at)
         VALUES (?, ?, ?, ?, 'purchase', ?, 0, ?)`,
        newId(),
        params.userId,
        '24-Hour Series Pass Activated',
        `Your ₹${(tx.amount_paise / 100).toFixed(0)} pass for "${series.title}" is active for 24 hours.`,
        series.id,
        ts,
      );

      return {
        transactionId: tx.id,
        status: 'verified',
        alreadyProcessed: false,
        productType: 'series_pass',
        seriesPass: {
          id: purchaseId,
          seriesId: series.id,
          purchasedAt: ts,
          expiresAt,
        },
      };
    }

    if (
      tx.transaction_type === 'subscription_initial' ||
      tx.transaction_type === 'subscription_renewal'
    ) {
      const plan = db.get<PlanRow>(
        'SELECT * FROM membership_plans WHERE (id = ? OR code = ?) AND is_active = 1',
        tx.plan_id ?? '',
        tx.product_id,
      );
      if (!plan) {
        throw new AppError(404, 'MEMBERSHIP_PLAN_NOT_FOUND', 'Membership plan not found.');
      }
      if (tx.amount_paise !== plan.price_paise || tx.amount_paise < 69900) {
        throw new AppError(
          400,
          'MEMBERSHIP_AMOUNT_MISMATCH',
          'Transaction amount does not satisfy the authoritative membership plan price.',
        );
      }

      db.run(
        `UPDATE payment_transactions
         SET provider_transaction_id = ?, razorpay_payment_id = ?, razorpay_signature_verified = 1,
             status = 'verified', raw_verification_payload = ?, verified_at = ?, updated_at = ?
         WHERE id = ?`,
        params.paymentId,
        params.paymentId,
        JSON.stringify({
          orderId: params.orderId,
          paymentId: params.paymentId,
          method: 'hmac_sha256',
        }),
        ts,
        ts,
        tx.id,
      );

      const periodEnd = nowIso(
        new Date(now.getTime() + plan.billing_cycle_days * 24 * 60 * 60 * 1000),
      );
      const subscriptionId = newId();
      db.run(
        `INSERT INTO subscriptions (
          id, user_id, plan_code, plan_id, provider, provider_subscription_id,
          latest_transaction_id, status, price_paise, currency, benefits_json,
          current_period_start, current_period_end, auto_renew, created_at, updated_at
        ) VALUES (?, ?, ?, ?, 'razorpay', ?, ?, 'active', ?, 'INR', ?, ?, ?, 1, ?, ?)`,
        subscriptionId,
        params.userId,
        plan.code,
        plan.id,
        `rg_sub_${params.paymentId}`,
        tx.id,
        plan.price_paise,
        plan.benefits_json,
        ts,
        periodEnd,
        ts,
        ts,
      );

      db.run(
        `INSERT INTO notifications (id, user_id, title, body, notification_type, is_read, created_at)
         VALUES (?, ?, ?, ?, 'membership', 0, ?)`,
        newId(),
        params.userId,
        `${plan.name} Activated`,
        `Your ₹${(plan.price_paise / 100).toFixed(0)} membership is active until ${periodEnd}.`,
        ts,
      );

      return {
        transactionId: tx.id,
        status: 'verified',
        alreadyProcessed: false,
        productType: 'membership',
        subscription: {
          id: subscriptionId,
          planCode: plan.code,
          status: 'active',
          currentPeriodStart: ts,
          currentPeriodEnd: periodEnd,
          autoRenew: true,
        },
      };
    }

    throw new AppError(
      400,
      'UNSUPPORTED_TRANSACTION_TYPE',
      `Cannot verify transaction type '${tx.transaction_type}'.`,
    );
  });
}

export function generateSandboxPaymentSignature(
  config: AppConfig,
  orderId: string,
  paymentId: string,
): string {
  if (config.razorpayMode !== 'sandbox_local' || config.isProduction) {
    throw new AppError(
      403,
      'SANDBOX_DISABLED',
      'Sandbox signature simulation is only enabled when RAZORPAY_MODE=sandbox_local in non-production environments.',
    );
  }
  const secret = getEffectiveSigningSecret(config);
  return createHmacSha256Hex(`${orderId}|${paymentId}`, secret);
}

export function cancelUserSubscription(
  db: DatabaseClient,
  params: { userId: string; subscriptionId?: string; now?: Date },
): {
  id: string;
  status: 'cancelled';
  currentPeriodEnd: string;
  autoRenew: false;
} {
  const ts = nowIso(params.now ?? new Date());
  const sub = params.subscriptionId
    ? db.get<{
        id: string;
        status: string;
        current_period_end: string;
        revoked_at: string | null;
      }>(
        'SELECT id, status, current_period_end, revoked_at FROM subscriptions WHERE id = ? AND user_id = ?',
        params.subscriptionId,
        params.userId,
      )
    : db.get<{
        id: string;
        status: string;
        current_period_end: string;
        revoked_at: string | null;
      }>(
        `SELECT id, status, current_period_end, revoked_at FROM subscriptions
         WHERE user_id = ? AND status IN ('active', 'grace_period') AND revoked_at IS NULL
         ORDER BY current_period_end DESC LIMIT 1`,
        params.userId,
      );

  if (!sub) {
    throw new AppError(
      404,
      'SUBSCRIPTION_NOT_FOUND',
      'No active subscription found to cancel.',
    );
  }

  if (sub.status === 'refunded' || sub.revoked_at) {
    throw new AppError(
      409,
      'SUBSCRIPTION_REVOKED',
      'Refunded or revoked subscriptions cannot be cancelled.',
    );
  }

  // User keeps access ONLY until already-paid current_period_end; auto_renew becomes false
  db.run(
    `UPDATE subscriptions
     SET status = 'cancelled', auto_renew = 0, cancelled_at = COALESCE(cancelled_at, ?), updated_at = ?
     WHERE id = ?`,
    ts,
    ts,
    sub.id,
  );

  return {
    id: sub.id,
    status: 'cancelled',
    currentPeriodEnd: sub.current_period_end,
    autoRenew: false,
  };
}

export function refundOrChargebackTransaction(
  db: DatabaseClient,
  params: {
    transactionId: string;
    action: 'refunded' | 'chargeback';
    reason?: string;
    now?: Date;
  },
): { transactionId: string; status: 'refunded' | 'chargeback' } {
  const ts = nowIso(params.now ?? new Date());
  return db.transaction(() => {
    const tx = db.get<TransactionRow>(
      'SELECT * FROM payment_transactions WHERE id = ?',
      params.transactionId,
    );
    if (!tx) {
      throw new AppError(404, 'TRANSACTION_NOT_FOUND', 'Payment transaction not found.');
    }

    db.run(
      `UPDATE payment_transactions SET status = ?, updated_at = ? WHERE id = ?`,
      params.action,
      ts,
      tx.id,
    );

    db.run(
      `UPDATE series_purchases
       SET status = 'refunded', revoked_at = ?
       WHERE transaction_id = ?`,
      ts,
      tx.id,
    );

    db.run(
      `UPDATE subscriptions
       SET status = 'refunded', auto_renew = 0, revoked_at = ?, revoke_reason = ?, updated_at = ?
       WHERE latest_transaction_id = ?`,
      ts,
      params.reason || params.action,
      ts,
      tx.id,
    );

    db.run(
      `INSERT INTO notifications (id, user_id, title, body, notification_type, is_read, created_at)
       VALUES (?, ?, ?, ?, 'purchase', 0, ?)`,
      newId(),
      tx.user_id,
      params.action === 'refunded' ? 'Payment Refunded' : 'Payment Dispute / Chargeback',
      `Transaction ${tx.id} was marked ${params.action}. Associated paid access has been updated.`,
      ts,
    );

    return { transactionId: tx.id, status: params.action };
  });
}

export function processRazorpayWebhook(
  db: DatabaseClient,
  config: AppConfig,
  params: {
    rawBody: string;
    signatureHeader: string;
    eventIdHeader?: string;
  },
): { processed: boolean; duplicate: boolean; eventType: string } {
  if (!params.signatureHeader) {
    throw new AppError(401, 'WEBHOOK_SIGNATURE_MISSING', 'Missing x-razorpay-signature header.');
  }

  const webhookSecret = getEffectiveWebhookSecret(config);
  const valid = verifyHmacSha256Hex(params.rawBody, webhookSecret, params.signatureHeader);
  if (!valid) {
    throw new AppError(401, 'INVALID_WEBHOOK_SIGNATURE', 'Invalid Razorpay webhook signature.');
  }

  let parsed: {
    event?: string;
    payload?: {
      payment?: {
        entity?: {
          id?: string;
          order_id?: string;
          amount?: number;
          currency?: string;
        };
      };
      refund?: {
        entity?: {
          payment_id?: string;
        };
      };
    };
  };

  try {
    parsed = JSON.parse(params.rawBody);
  } catch {
    throw new AppError(400, 'INVALID_WEBHOOK_JSON', 'Webhook body is not valid JSON.');
  }

  const eventType = parsed.event || 'unknown';
  const eventId =
    params.eventIdHeader ||
    createHmacSha256Hex(`${eventType}:${params.rawBody}`, webhookSecret).slice(0, 32);
  const ts = nowIso();

  return db.transaction(() => {
    const existingEvent = db.get<{ event_id: string }>(
      'SELECT event_id FROM razorpay_webhook_events WHERE event_id = ?',
      eventId,
    );
    if (existingEvent) {
      return { processed: true, duplicate: true, eventType };
    }

    db.run(
      'INSERT INTO razorpay_webhook_events (event_id, event_type, received_at) VALUES (?, ?, ?)',
      eventId,
      eventType,
      ts,
    );

    const paymentEntity = parsed.payload?.payment?.entity;

    if (eventType === 'payment.captured' && paymentEntity?.order_id && paymentEntity?.id) {
      const tx = db.get<TransactionRow>(
        'SELECT * FROM payment_transactions WHERE razorpay_order_id = ?',
        paymentEntity.order_id,
      );
      if (tx && tx.status === 'pending') {
        if (
          paymentEntity.currency === 'INR' &&
          paymentEntity.amount === tx.amount_paise
        ) {
          const derivedSig = createHmacSha256Hex(
            `${paymentEntity.order_id}|${paymentEntity.id}`,
            getEffectiveSigningSecret(config),
          );
          verifyAndGrantRazorpayPayment(db, config, {
            userId: tx.user_id,
            orderId: paymentEntity.order_id,
            paymentId: paymentEntity.id,
            signature: derivedSig,
          });
        }
      }
    } else if (eventType === 'payment.failed' && paymentEntity?.order_id) {
      db.run(
        `UPDATE payment_transactions SET status = 'failed', updated_at = ? WHERE razorpay_order_id = ? AND status = 'pending'`,
        ts,
        paymentEntity.order_id,
      );
    } else if (
      eventType === 'payment.dispute.created' &&
      paymentEntity?.id
    ) {
      const tx = db.get<TransactionRow>(
        'SELECT * FROM payment_transactions WHERE razorpay_payment_id = ?',
        paymentEntity.id,
      );
      if (tx) {
        refundOrChargebackTransaction(db, {
          transactionId: tx.id,
          action: 'chargeback',
          reason: 'razorpay_webhook:payment.dispute.created',
        });
      }
    } else if (
      (eventType === 'refund.created' || eventType === 'payment.refunded') &&
      (parsed.payload?.refund?.entity?.payment_id || paymentEntity?.id)
    ) {
      const paymentId =
        parsed.payload?.refund?.entity?.payment_id || paymentEntity?.id || '';
      const tx = db.get<TransactionRow>(
        'SELECT * FROM payment_transactions WHERE razorpay_payment_id = ?',
        paymentId,
      );
      if (tx) {
        refundOrChargebackTransaction(db, {
          transactionId: tx.id,
          action: 'refunded',
          reason: `razorpay_webhook:${eventType}`,
        });
      }
    }

    return { processed: true, duplicate: false, eventType };
  });
}

export async function reconcileRazorpayOrder(
  db: DatabaseClient,
  config: AppConfig,
  params: {
    transactionId: string;
    requesterUserId?: string;
    isAdmin?: boolean;
  },
): Promise<{
  transactionId: string;
  reconciled: boolean;
  status: string;
  message: string;
}> {
  const tx = db.get<TransactionRow>(
    'SELECT * FROM payment_transactions WHERE id = ?',
    params.transactionId,
  );
  if (!tx) {
    throw new AppError(404, 'TRANSACTION_NOT_FOUND', 'Payment transaction not found.');
  }
  if (!params.isAdmin && tx.user_id !== params.requesterUserId) {
    throw new AppError(403, 'FORBIDDEN', 'Cannot reconcile another user transaction.');
  }
  if (config.razorpayMode === 'sandbox_local' || !tx.razorpay_order_id) {
    return {
      transactionId: tx.id,
      reconciled: false,
      status: tx.status,
      message:
        'Local sandbox transactions have no remote Razorpay Orders API record to poll.',
    };
  }
  assertRazorpayLiveSecurity(config);
  if (!config.razorpayKeyId || !config.razorpayKeySecret) {
    throw new AppError(
      503,
      'RAZORPAY_KEYS_MISSING',
      'RAZORPAY_KEY_ID and RAZORPAY_KEY_SECRET are required for reconciliation.',
    );
  }

  const basicAuth = Buffer.from(
    `${config.razorpayKeyId}:${config.razorpayKeySecret}`,
  ).toString('base64');

  const response = await effectiveFetch()(
    `https://api.razorpay.com/v1/orders/${encodeURIComponent(tx.razorpay_order_id)}/payments`,
    {
      method: 'GET',
      headers: { Authorization: `Basic ${basicAuth}` },
    },
  );
  if (!response.ok) {
    throw new AppError(
      502,
      'RAZORPAY_RECONCILE_FAILED',
      `Failed to fetch order payments from Razorpay (HTTP ${response.status}).`,
    );
  }

  const data = (await response.json()) as {
    items?: Array<{
      id?: string;
      status?: string;
      amount?: number;
      currency?: string;
      amount_refunded?: number;
    }>;
  };
  const items = data.items || [];
  const captured = items.find(
    (p) =>
      p.status === 'captured' &&
      p.currency === 'INR' &&
      p.amount === tx.amount_paise &&
      Boolean(p.id),
  );
  const refunded = items.find((p) => p.status === 'refunded');

  if (refunded && (tx.status === 'verified' || tx.status === 'pending')) {
    refundOrChargebackTransaction(db, {
      transactionId: tx.id,
      action: 'refunded',
      reason: 'razorpay_order_reconcile:refunded',
    });
    return {
      transactionId: tx.id,
      reconciled: true,
      status: 'refunded',
      message: 'Reconciled refund from Razorpay Orders API and revoked entitlement.',
    };
  }

  if (captured && captured.id && tx.status === 'pending') {
    const derivedSig = createHmacSha256Hex(
      `${tx.razorpay_order_id}|${captured.id}`,
      getEffectiveSigningSecret(config),
    );
    verifyAndGrantRazorpayPayment(db, config, {
      userId: tx.user_id,
      orderId: tx.razorpay_order_id,
      paymentId: captured.id,
      signature: derivedSig,
    });
    return {
      transactionId: tx.id,
      reconciled: true,
      status: 'verified',
      message: `Reconciled captured Razorpay payment ${captured.id} and granted entitlement.`,
    };
  }

  const anyFailed = items.some((p) => p.status === 'failed');
  if (!captured && anyFailed && tx.status === 'pending') {
    db.run(
      `UPDATE payment_transactions SET status = 'failed', updated_at = ? WHERE id = ?`,
      nowIso(),
      tx.id,
    );
    return {
      transactionId: tx.id,
      reconciled: true,
      status: 'failed',
      message: 'Reconciled failed Razorpay payment status.',
    };
  }

  return {
    transactionId: tx.id,
    reconciled: false,
    status: tx.status,
    message: `Transaction status remains '${tx.status}'.`,
  };
}
