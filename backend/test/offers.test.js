import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createDatabase } from '../src/db/database.js';
import { seedDatabase } from '../src/db/seed.js';
import { istDateTimeToMs } from '../src/utils/ist.js';
import { evaluateRechargeOffer, evaluateDeliveryOffer } from '../src/services/offerService.js';
import { computeRazorpaySignature, createRazorpayOrder, verifyAndCreditRazorpayPayment } from '../src/services/walletService.js';
import { incrementStreakAndAwardMilestones } from '../src/services/streakService.js';

describe('Offers, Usage Limits, Streaks & Milestone Rewards', () => {
  it('enforces per-customer usage limits on recharge offers', async () => {
    const db = createDatabase(':memory:');
    const nowMs = istDateTimeToMs('2026-12-08', '11:00');
    seedDatabase(db, nowMs);

    // FREE2DAYS has usage_limit_per_user = 1
    const order = await createRazorpayOrder(db, {
      userId: 'usr_cust_01',
      amountPaise: 150000,
      offerCode: 'FREE2DAYS',
      nowMs,
    });
    const sig = computeRazorpaySignature(order.razorpayOrderId, 'pay_free2days_1');
    verifyAndCreditRazorpayPayment(db, {
      razorpayOrderId: order.razorpayOrderId,
      razorpayPaymentId: 'pay_free2days_1',
      razorpaySignature: sig,
      nowMs,
    });

    // Attempting to use FREE2DAYS a second time must be rejected
    assert.throws(
      () =>
        evaluateRechargeOffer(db, {
          userId: 'usr_cust_01',
          offerCode: 'FREE2DAYS',
          amountPaise: 150000,
          nowMs,
        }),
      (err) => err.code === 'OFFER_LIMIT_REACHED',
    );
  });

  it('applies FIRST7 ₹1 milk discount ONLY to eligible new subscribers', () => {
    const db = createDatabase(':memory:');
    const nowMs = istDateTimeToMs('2026-12-08', '06:00');
    seedDatabase(db, nowMs);

    const items = [{ productId: 'prod_cow_milk', name: 'Farm Fresh Cow Milk', pricePaise: 6000, quantity: 1 }];

    // New customer (usr_cust_02) has 0 prior deliveries => gets ₹59 discount (pays ₹1)
    const newCustEval = evaluateDeliveryOffer(db, { userId: 'usr_cust_02', totalPaise: 6000, items, nowMs });
    assert.equal(newCustEval.discountPaise, 5900);

    // Existing customer (usr_cust_01) has 6 prior deliveries => not eligible
    const existingEval = evaluateDeliveryOffer(db, { userId: 'usr_cust_01', totalPaise: 6000, items, nowMs });
    assert.equal(existingEval.discountPaise, 0);
  });

  it('awards 7-day milestone reward exactly once and never duplicates it', () => {
    const db = createDatabase(':memory:');
    const nowMs = istDateTimeToMs('2026-12-08', '06:30');
    seedDatabase(db, nowMs);

    // usr_cust_01 starts at streak_days = 6
    const firstHit = incrementStreakAndAwardMilestones(db, 'usr_cust_01', nowMs);
    assert.equal(firstHit.streakDays, 7);
    assert.equal(firstHit.awardedMilestones.length, 1);
    assert.equal(firstHit.awardedMilestones[0].days, 7);

    // Simulate streak reset & climb back to 7: 7-day milestone must NOT be awarded a second time!
    db.prepare('UPDATE users SET streak_days = 6 WHERE id = ?').run('usr_cust_01');
    const secondHit = incrementStreakAndAwardMilestones(db, 'usr_cust_01', nowMs);
    assert.equal(secondHit.streakDays, 7);
    assert.equal(secondHit.awardedMilestones.length, 0);
  });
});
