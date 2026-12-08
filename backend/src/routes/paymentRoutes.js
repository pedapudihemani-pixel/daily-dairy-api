import crypto from 'node:crypto';
import { config } from '../config.js';
import { generateId, HttpError } from '../utils/http.js';
import {
  computeRazorpaySignature,
  createRazorpayOrder,
  verifyAndCreditRazorpayPayment,
} from '../services/walletService.js';
import { evaluateRechargeOffer } from '../services/offerService.js';

export function registerPaymentRoutes(router) {
  // Preview offer saving before payment (server-side truth)
  router.post('/api/payments/preview-offer', ({ db, user, body, nowMs }) => {
    if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Please sign in first.');
    const amountPaise = Number(body.amountPaise || 0);
    const result = evaluateRechargeOffer(db, {
      userId: user.sub,
      offerCode: body.offerCode || null,
      amountPaise,
      nowMs,
    });
    return {
      amountPaise,
      bonusPaise: result.bonusPaise,
      totalCreditPaise: amountPaise + result.bonusPaise,
      offer: result.offer ? { id: result.offer.id, code: result.offer.code, title: result.offer.title } : null,
      savingMessage: result.message,
    };
  });

  // Step 1: Create Razorpay Test Mode Order on backend
  router.post('/api/payments/razorpay/order', async ({ db, user, body, nowMs }) => {
    if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Please sign in first.');
    return createRazorpayOrder(db, {
      userId: user.sub,
      amountPaise: Number(body.amountPaise),
      offerCode: body.offerCode || null,
      nowMs,
    });
  });

  // Step 2: Verify Razorpay HMAC-SHA256 signature on backend & credit wallet idempotently
  router.post('/api/payments/razorpay/verify', ({ db, user, body, nowMs }) => {
    if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Please sign in first.');
    return verifyAndCreditRazorpayPayment(db, {
      razorpayOrderId: body.razorpayOrderId,
      razorpayPaymentId: body.razorpayPaymentId,
      razorpaySignature: body.razorpaySignature,
      paymentMethod: body.paymentMethod || 'UPI',
      nowMs,
    });
  });

  // Test-mode checkout simulator (ONLY for rzp_test_* keys):
  // Simulates Razorpay's test card / UPI callback by generating a valid test payment ID & HMAC signature on the server,
  // then running the exact same server-side verification & idempotent wallet credit path.
  // Secret key NEVER leaves the backend!
  router.post('/api/payments/razorpay/test-complete', ({ db, user, body, nowMs }) => {
    if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Please sign in first.');
    if (!config.razorpayKeyId.startsWith('rzp_test_')) {
      throw new HttpError(403, 'TEST_MODE_ONLY', 'Test completion is disabled outside Razorpay test mode.');
    }

    const { razorpayOrderId, paymentMethod = 'UPI (success@razorpay)' } = body;
    if (!razorpayOrderId) {
      throw new HttpError(400, 'ORDER_ID_REQUIRED', 'razorpayOrderId is required.');
    }

    const razorpayPaymentId = `pay_test_${generateId()}`;
    const razorpaySignature = computeRazorpaySignature(razorpayOrderId, razorpayPaymentId);

    return verifyAndCreditRazorpayPayment(db, {
      razorpayOrderId,
      razorpayPaymentId,
      razorpaySignature,
      paymentMethod,
      nowMs,
    });
  });

  // Razorpay Webhook handler (verifies X-Razorpay-Signature header, idempotently credits wallet)
  router.post('/api/payments/razorpay/webhook', ({ db, req, body, rawBody, nowMs }) => {
    const sigHeader = req.headers['x-razorpay-signature'];
    if (!sigHeader) {
      throw new HttpError(400, 'MISSING_WEBHOOK_SIGNATURE', 'X-Razorpay-Signature header is required.');
    }

    const expected = crypto
      .createHmac('sha256', config.razorpayWebhookSecret)
      .update(rawBody)
      .digest('hex');

    const a = Buffer.from(String(sigHeader));
    const b = Buffer.from(expected);
    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
      throw new HttpError(400, 'INVALID_WEBHOOK_SIGNATURE', 'Webhook signature verification failed.');
    }

    const event = body.event;
    if (event === 'payment.captured' || event === 'order.paid') {
      const entity = body.payload?.payment?.entity;
      if (entity?.order_id && entity?.id) {
        const sig = computeRazorpaySignature(entity.order_id, entity.id);
        return verifyAndCreditRazorpayPayment(db, {
          razorpayOrderId: entity.order_id,
          razorpayPaymentId: entity.id,
          razorpaySignature: sig,
          paymentMethod: entity.method || 'webhook',
          nowMs,
        });
      }
    }

    return { ok: true, ignoredEvent: event };
  });
}
