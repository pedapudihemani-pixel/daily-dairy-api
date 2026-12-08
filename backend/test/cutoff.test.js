import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createDatabase } from '../src/db/database.js';
import { seedDatabase } from '../src/db/seed.js';
import { getCutoffInfo, istDateTimeToMs } from '../src/utils/ist.js';
import { getAdminDemandSheet, skipNextDelivery } from '../src/services/demandService.js';
import { getRiderRoute } from '../src/services/deliveryService.js';
import { updateSettings } from '../src/services/settingsService.js';

describe('Order Cutoff & Single Source of Truth (IST)', () => {
  it('applies changes to tomorrow when before 8:00 PM IST', () => {
    const nowMs = istDateTimeToMs('2026-12-08', '19:55');
    const info = getCutoffInfo(nowMs, '20:00');
    assert.equal(info.afterCutoff, false);
    assert.equal(info.today, '2026-12-08');
    assert.equal(info.earliestEditableDate, '2026-12-09');
  });

  it('applies changes to day after tomorrow at/after 8:00 PM IST', () => {
    const nowMs = istDateTimeToMs('2026-12-08', '20:05');
    const info = getCutoffInfo(nowMs, '20:00');
    assert.equal(info.afterCutoff, true);
    assert.equal(info.earliestEditableDate, '2026-12-10');
  });

  it('respects admin-configured cutoff time', () => {
    const db = createDatabase(':memory:');
    const nowMs = istDateTimeToMs('2026-12-08', '18:30');
    seedDatabase(db, nowMs);
    updateSettings(db, { cutoffTime: '18:00' }, nowMs);

    const res = skipNextDelivery(db, { userId: 'usr_cust_01', nowMs });
    assert.equal(res.afterCutoff, true);
    assert.equal(res.skippedDate, '2026-12-10');
  });

  it('removes stop from rider route and reduces admin demand sheet when consumer skips before cutoff', () => {
    const db = createDatabase(':memory:');
    const nowMs = istDateTimeToMs('2026-12-08', '19:00');
    seedDatabase(db, nowMs);

    const demandBefore = getAdminDemandSheet(db, { targetDate: '2026-12-09', nowMs });
    const cowMilkBefore = demandBefore.products.find((p) => p.productId === 'prod_cow_milk').totalQuantity;

    // Consumer 1 (Priya) skips tomorrow before 8:00 PM IST (she has 2x Cow Milk + 1x Curd)
    const skipRes = skipNextDelivery(db, { userId: 'usr_cust_01', nowMs });
    assert.equal(skipRes.afterCutoff, false);
    assert.equal(skipRes.skippedDate, '2026-12-09');

    // Admin demand sheet immediately reflects -2 Cow Milk
    const demandAfter = getAdminDemandSheet(db, { targetDate: '2026-12-09', nowMs });
    const cowMilkAfter = demandAfter.products.find((p) => p.productId === 'prod_cow_milk').totalQuantity;
    assert.equal(cowMilkAfter, cowMilkBefore - 2);

    // Rider 1 route for tomorrow no longer contains Priya (usr_cust_01)
    const routeTomorrow = getRiderRoute(db, { riderId: 'usr_rider_1', targetDate: '2026-12-09', nowMs });
    const priyaStop = routeTomorrow.stops.find((s) => s.customerId === 'usr_cust_01');
    assert.equal(priyaStop, undefined);
  });
});
