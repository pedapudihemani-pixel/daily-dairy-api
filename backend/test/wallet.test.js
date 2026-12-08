import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createDatabase } from '../src/db/database.js';
import { seedDatabase } from '../src/db/seed.js';
import { istDateTimeToMs } from '../src/utils/ist.js';
import { markDeliveryStop, syncOfflineRiderActions } from '../src/services/deliveryService.js';
import {
  computeRazorpaySignature,
  createRazorpayOrder,
  getWalletOverview,
  verifyAndCreditRazorpayPayment,
} from '../src/services/walletService.js';

describe('Wallet Deductions, Idempotency & Razorpay Verification', () => {
  it('never double-charges a customer when marking a delivery twice or syncing an offline action twice', () => {
    const db = createDatabase(':memory:');
    const nowMs = istDateTimeToMs('2026-12-08', '06:15');
    seedDatabase(db, nowMs);

    const balBefore = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get('usr_cust_01').wallet_balance_paise;

    // First delivery mark
    const first = markDeliveryStop(db, {
      deliveryId: 'del_2026-12-08_usr_cust_01',
      riderId: 'usr_rider_1',
      status: 'delivered',
      proofLat: 12.9718,
      proofLng: 77.6412,
      idempotencyKey: 'act_dup_test_1',
      nowMs,
    });
    assert.equal(first.duplicate, false);

    const balAfterFirst = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get('usr_cust_01').wallet_balance_paise;
    // Priya's order: 2x Cow Milk (12000) + 1x Curd (4500) = 16500 paise
    // Also hitting her 7-day streak awards ₹25 (2500 paise) milestone credit!
    assert.equal(balAfterFirst, balBefore - 16500 + 2500);

    // Second duplicate mark with DIFFERENT idempotency key (e.g. accidental double tap)
    const second = markDeliveryStop(db, {
      deliveryId: 'del_2026-12-08_usr_cust_01',
      riderId: 'usr_rider_1',
      status: 'delivered',
      proofLat: 12.9718,
      proofLng: 77.6412,
      idempotencyKey: 'act_dup_test_2',
      nowMs,
    });
    assert.equal(second.duplicate, true);

    // Third duplicate via offline sync
    const third = syncOfflineRiderActions(db, {
      riderId: 'usr_rider_1',
      nowMs,
      actions: [
        {
          idempotencyKey: 'act_dup_test_1',
          deliveryId: 'del_2026-12-08_usr_cust_01',
          status: 'delivered',
          proofLat: 12.9718,
          proofLng: 77.6412,
          clientTimestampMs: nowMs,
        },
      ],
    });
    assert.equal(third.results[0].duplicate, true);

    const balAfterDuplicates = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get('usr_cust_01').wallet_balance_paise;
    assert.equal(balAfterDuplicates, balAfterFirst);
  });

  it('verifies Razorpay HMAC signature on server and never credits twice on repeated callback', async () => {
    const db = createDatabase(':memory:');
    const nowMs = istDateTimeToMs('2026-12-08', '10:00');
    seedDatabase(db, nowMs);

    const balBefore = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get('usr_cust_01').wallet_balance_paise;

    // Create order with BONUS100 offer on ₹2,000 recharge
    const order = await createRazorpayOrder(db, {
      userId: 'usr_cust_01',
      amountPaise: 200000,
      offerCode: 'BONUS100',
      nowMs,
    });
    assert.equal(order.bonusPaise, 10000);

    // Tampered signature must fail
    assert.throws(
      () =>
        verifyAndCreditRazorpayPayment(db, {
          razorpayOrderId: order.razorpayOrderId,
          razorpayPaymentId: 'pay_test_fake',
          razorpaySignature: 'invalid_sig',
          nowMs,
        }),
      (err) => err.code === 'INVALID_SIGNATURE',
    );

    // Valid signature credits ₹2,000 + ₹100 bonus = ₹2,100
    const validSig = computeRazorpaySignature(order.razorpayOrderId, 'pay_test_valid_1');
    const verified = verifyAndCreditRazorpayPayment(db, {
      razorpayOrderId: order.razorpayOrderId,
      razorpayPaymentId: 'pay_test_valid_1',
      razorpaySignature: validSig,
      nowMs,
    });
    assert.equal(verified.alreadyProcessed, false);
    assert.equal(verified.balancePaise, balBefore + 210000);

    // Repeated callback / webhook must be idempotent and NOT credit again
    const repeated = verifyAndCreditRazorpayPayment(db, {
      razorpayOrderId: order.razorpayOrderId,
      razorpayPaymentId: 'pay_test_valid_1',
      razorpaySignature: validSig,
      nowMs,
    });
    assert.equal(repeated.alreadyProcessed, true);
    assert.equal(repeated.balancePaise, balBefore + 210000);
  });

  it('triggers low-balance warning when wallet covers fewer than 2 days of subscription', () => {
    const db = createDatabase(':memory:');
    seedDatabase(db, istDateTimeToMs('2026-12-08', '10:00'));

    // usr_cust_03 has ₹90 balance and ₹130/day subscription => 0.7 days covered (< 2 days)
    const overview = getWalletOverview(db, 'usr_cust_03');
    assert.equal(overview.lowBalanceWarning, true);
    assert.ok(overview.daysCovered < 2);
  });
});
