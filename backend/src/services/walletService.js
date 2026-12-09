import crypto from 'node:crypto';
import { config } from '../config.js';
import { runInTransaction } from '../db/database.js';
import { formatIstDateTime } from '../utils/ist.js';
import { generateId, HttpError } from '../utils/http.js';
import { evaluateRechargeOffer, recordOfferRedemption } from './offerService.js';
import { getSettings } from './settingsService.js';
import { notifyUser } from './pushService.js';

/**
 * Idempotently mutate a user's wallet inside an existing or new transaction.
 * If `idempotencyKey` was already processed, returns the existing transaction without double-charging/crediting.
 */
export function applyWalletMutation(db, {
  userId,
  type,
  amountPaise,
  description,
  referenceId = null,
  idempotencyKey,
  nowMs = Date.now(),
}) {
  if (!idempotencyKey) {
    throw new Error('idempotencyKey is required for all wallet mutations');
  }

  const existing = db.prepare(
    'SELECT * FROM wallet_transactions WHERE idempotency_key = ?',
  ).get(idempotencyKey);

  if (existing) {
    return { duplicate: true, transaction: existing };
  }

  const user = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get(userId);
  if (!user) {
    throw new HttpError(404, 'USER_NOT_FOUND', 'User not found');
  }

  const newBalance = user.wallet_balance_paise + amountPaise;
  const txId = generateId('tx');
  const nowStr = formatIstDateTime(nowMs);

  db.prepare('UPDATE users SET wallet_balance_paise = ? WHERE id = ?').run(newBalance, userId);
  db.prepare(`
    INSERT INTO wallet_transactions (
      id, user_id, type, amount_paise, balance_after_paise, description, reference_id, idempotency_key, created_at
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(txId, userId, type, amountPaise, newBalance, description, referenceId, idempotencyKey, nowStr);

  const tx = db.prepare('SELECT * FROM wallet_transactions WHERE id = ?').get(txId);
  return { duplicate: false, transaction: tx };
}

/**
 * Compute daily subscription cost and low-balance warning (< 2 days by default).
 */
export function getWalletOverview(db, userId) {
  const user = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get(userId);
  if (!user) throw new HttpError(404, 'USER_NOT_FOUND', 'User not found');

  const subs = db.prepare(`
    SELECT s.quantity, s.frequency, s.weekdays_json, p.price_paise
    FROM subscriptions s
    JOIN products p ON p.id = s.product_id
    WHERE s.user_id = ? AND s.is_active = 1 AND p.is_active = 1
  `).all(userId);

  let avgDailyCostPaise = 0;
  for (const s of subs) {
    const unitTotal = s.quantity * s.price_paise;
    if (s.frequency === 'daily') {
      avgDailyCostPaise += unitTotal;
    } else if (s.frequency === 'alternate') {
      avgDailyCostPaise += Math.round(unitTotal / 2);
    } else if (s.frequency === 'weekdays') {
      const days = JSON.parse(s.weekdays_json || '[]');
      avgDailyCostPaise += Math.round((unitTotal * Math.max(1, days.length)) / 7);
    }
  }

  const settings = getSettings(db);
  const daysCovered = avgDailyCostPaise > 0
    ? Number((user.wallet_balance_paise / avgDailyCostPaise).toFixed(1))
    : null;
  const lowBalanceWarning = avgDailyCostPaise > 0 && user.wallet_balance_paise < avgDailyCostPaise * settings.lowBalanceDays;

  const transactions = db.prepare(`
    SELECT * FROM wallet_transactions
    WHERE user_id = ?
    ORDER BY created_at DESC, rowid DESC
    LIMIT 100
  `).all(userId);

  return {
    balancePaise: user.wallet_balance_paise,
    avgDailyCostPaise,
    daysCovered,
    lowBalanceThresholdDays: settings.lowBalanceDays,
    lowBalanceWarning,
    warningMessage: lowBalanceWarning
      ? `Low wallet balance: covers ${daysCovered} days (< ${settings.lowBalanceDays} days). Recharge now to keep your streak!`
      : null,
    transactions,
  };
}

/**
 * Step 1 of Razorpay Test Mode recharge: Create a payment order on the server.
 * Secret key NEVER leaves the backend.
 */
export async function createRazorpayOrder(db, { userId, amountPaise, offerCode = null, nowMs = Date.now() }) {
  if (!Number.isInteger(amountPaise) || amountPaise < 10000) {
    throw new HttpError(400, 'INVALID_AMOUNT', 'Minimum recharge amount is ₹100 (10000 paise).');
  }

  const { offer, bonusPaise, message } = evaluateRechargeOffer(db, {
    userId,
    offerCode,
    amountPaise,
    nowMs,
  });

  let razorpayOrderId = `order_test_${crypto.randomBytes(6).toString('hex')}`;
  let mode = 'razorpay_test_simulated';

  // If real Razorpay test credentials (non-placeholder) are configured, call Razorpay Orders API
  const isRealTestKey = config.razorpayKeyId.startsWith('rzp_test_') &&
    !config.razorpayKeyId.includes('DailyDairyDemo');

  if (isRealTestKey) {
    const auth = Buffer.from(`${config.razorpayKeyId}:${config.razorpayKeySecret}`).toString('base64');
    const resp = await fetch('https://api.razorpay.com/v1/orders', {
      method: 'POST',
      headers: {
        Authorization: `Basic ${auth}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        amount: amountPaise,
        currency: 'INR',
        receipt: generateId('rcpt'),
        notes: { userId, offerCode: offer?.code || '' },
      }),
    });
    if (!resp.ok) {
      const errText = await resp.text();
      throw new HttpError(502, 'RAZORPAY_ORDER_FAILED', `Razorpay order creation failed: ${errText}`);
    }
    const data = await resp.json();
    razorpayOrderId = data.id;
    mode = 'razorpay_test_live';
  }

  const orderId = generateId('ord');
  db.prepare(`
    INSERT INTO payment_orders (id, user_id, razorpay_order_id, amount_paise, offer_id, bonus_paise, status, created_at)
    VALUES (?, ?, ?, ?, ?, ?, 'created', ?)
  `).run(orderId, userId, razorpayOrderId, amountPaise, offer?.id || null, bonusPaise, formatIstDateTime(nowMs));

  return {
    orderId,
    razorpayOrderId,
    razorpayKeyId: config.razorpayKeyId, // Public key ID only; secret NEVER sent
    amountPaise,
    currency: 'INR',
    offer: offer ? { id: offer.id, code: offer.code, title: offer.title, bonusPaise } : null,
    bonusPaise,
    totalCreditPaise: amountPaise + bonusPaise,
    savingMessage: message,
    mode,
  };
}

/**
 * Compute Razorpay HMAC-SHA256 payment signature.
 */
export function computeRazorpaySignature(razorpayOrderId, razorpayPaymentId, secret = config.razorpayKeySecret) {
  return crypto
    .createHmac('sha256', secret)
    .update(`${razorpayOrderId}|${razorpayPaymentId}`)
    .digest('hex');
}

/**
 * Step 2 of Razorpay Test Mode recharge: Verify signature on server & credit wallet idempotently.
 * Repeated callbacks or webhooks with the same payment/order NEVER credit twice.
 */
export function verifyAndCreditRazorpayPayment(db, {
  razorpayOrderId,
  razorpayPaymentId,
  razorpaySignature,
  paymentMethod = 'UPI',
  nowMs = Date.now(),
}) {
  if (!razorpayOrderId || !razorpayPaymentId || !razorpaySignature) {
    throw new HttpError(400, 'MISSING_PAYMENT_FIELDS', 'razorpayOrderId, razorpayPaymentId, and razorpaySignature are required.');
  }

  const expectedSig = computeRazorpaySignature(razorpayOrderId, razorpayPaymentId);
  const a = Buffer.from(String(razorpaySignature));
  const b = Buffer.from(expectedSig);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
    throw new HttpError(400, 'INVALID_SIGNATURE', 'Razorpay payment signature verification failed.');
  }

  return runInTransaction(db, () => {
    const order = db.prepare(
      'SELECT * FROM payment_orders WHERE razorpay_order_id = ?',
    ).get(razorpayOrderId);

    if (!order) {
      throw new HttpError(404, 'ORDER_NOT_FOUND', 'Payment order not found.');
    }

    if (order.status === 'paid') {
      const user = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get(order.user_id);
      return {
        alreadyProcessed: true,
        orderId: order.id,
        razorpayOrderId,
        razorpayPaymentId: order.razorpay_payment_id,
        creditedPaise: order.amount_paise,
        bonusPaise: order.bonus_paise,
        balancePaise: user.wallet_balance_paise,
      };
    }

    const nowStr = formatIstDateTime(nowMs);
    db.prepare(`
      UPDATE payment_orders
      SET status = 'paid', razorpay_payment_id = ?, paid_at = ?
      WHERE id = ?
    `).run(razorpayPaymentId, nowStr, order.id);

    // Credit base recharge amount idempotently
    applyWalletMutation(db, {
      userId: order.user_id,
      type: 'credit',
      amountPaise: order.amount_paise,
      description: `Wallet recharge via Razorpay Test (${paymentMethod})`,
      referenceId: razorpayPaymentId,
      idempotencyKey: `razorpay_credit:${razorpayOrderId}`,
      nowMs,
    });

    // Credit offer bonus if applicable (server-side verified)
    if (order.offer_id && order.bonus_paise > 0) {
      const offer = db.prepare('SELECT code, title FROM offers WHERE id = ?').get(order.offer_id);
      recordOfferRedemption(db, {
        offerId: order.offer_id,
        userId: order.user_id,
        discountPaise: order.bonus_paise,
        referenceId: razorpayPaymentId,
        idempotencyKey: `offer_redemption:${razorpayOrderId}`,
        nowMs,
      });

      applyWalletMutation(db, {
        userId: order.user_id,
        type: 'offer_bonus',
        amountPaise: order.bonus_paise,
        description: `Offer ${offer?.code || ''}: ${offer?.title || 'Recharge Bonus'}`,
        referenceId: order.offer_id,
        idempotencyKey: `razorpay_bonus:${razorpayOrderId}`,
        nowMs,
      });
    }

    const user = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get(order.user_id);
    notifyUser(db, {
      userId: order.user_id,
      title: 'Wallet Recharged!',
      body: `₹${(order.amount_paise / 100).toFixed(0)}${order.bonus_paise > 0 ? ` + ₹${(order.bonus_paise / 100).toFixed(0)} offer bonus` : ''} credited. New balance: ₹${(user.wallet_balance_paise / 100).toFixed(0)}.`,
      type: 'wallet_recharge',
      data: { orderId: order.id },
      nowMs,
    });
    return {
      alreadyProcessed: false,
      orderId: order.id,
      razorpayOrderId,
      razorpayPaymentId,
      creditedPaise: order.amount_paise,
      bonusPaise: order.bonus_paise,
      balancePaise: user.wallet_balance_paise,
    };
  });
}

/**
 * Admin manual wallet adjustment with required reason.
 */
export function adminAdjustWallet(db, { userId, amountPaise, reason, adminId, nowMs = Date.now() }) {
  if (!reason || !reason.trim()) {
    throw new HttpError(400, 'REASON_REQUIRED', 'A reason is required for manual wallet adjustments.');
  }
  if (!Number.isInteger(amountPaise) || amountPaise === 0) {
    throw new HttpError(400, 'INVALID_AMOUNT', 'amountPaise must be a non-zero integer.');
  }

  return runInTransaction(db, () => {
    const type = amountPaise > 0 ? 'admin_credit' : 'admin_debit';
    const result = applyWalletMutation(db, {
      userId,
      type,
      amountPaise,
      description: `Admin adjustment: ${reason.trim()}`,
      referenceId: adminId,
      idempotencyKey: `admin_adj:${generateId()}`,
      nowMs,
    });
    return result.transaction;
  });
}
