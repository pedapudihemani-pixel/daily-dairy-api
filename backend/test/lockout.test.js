import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createDatabase } from '../src/db/database.js';
import { seedDatabase } from '../src/db/seed.js';
import { istDateTimeToMs } from '../src/utils/ist.js';
import {
  enforceMorningLockout,
  markDeliveryStop,
  syncOfflineRiderActions,
} from '../src/services/deliveryService.js';

describe('Rider 7:00 AM IST Lockout & Offline Sync Integrity', () => {
  it('blocks marking Delivered after 7:00 AM IST and auto-marks pending stops as Missed delivery window with zero charge', () => {
    const db = createDatabase(':memory:');
    const seedMs = istDateTimeToMs('2026-12-08', '06:00');
    seedDatabase(db, seedMs);

    const balanceBefore = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get('usr_cust_01').wallet_balance_paise;

    // 7:05 AM IST: lockout active
    const afterLockoutMs = istDateTimeToMs('2026-12-08', '07:05');
    assert.throws(
      () =>
        markDeliveryStop(db, {
          deliveryId: 'del_2026-12-08_usr_cust_01',
          riderId: 'usr_rider_1',
          status: 'delivered',
          proofLat: 12.9718,
          proofLng: 77.6412,
          nowMs: afterLockoutMs,
        }),
      (err) => err.code === 'LOCKOUT_ACTIVE' && err.status === 403,
    );

    // Enforce lockout across remaining stops
    const res = enforceMorningLockout(db, afterLockoutMs);
    assert.equal(res.lockedOut, true);
    assert.ok(res.autoClosedCount > 0);

    const del = db.prepare('SELECT status, not_delivered_reason, charged_paise FROM deliveries WHERE id = ?')
      .get('del_2026-12-08_usr_cust_01');
    assert.equal(del.status, 'not_delivered');
    assert.equal(del.not_delivered_reason, 'Missed delivery window');
    assert.equal(del.charged_paise, 0);

    // Customer wallet must remain completely untouched
    const balanceAfter = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get('usr_cust_01').wallet_balance_paise;
    assert.equal(balanceAfter, balanceBefore);
  });

  it('accepts offline delivery captured at 6:55 AM with GPS proof syncing at 7:20 AM within grace window', () => {
    const db = createDatabase(':memory:');
    const seedMs = istDateTimeToMs('2026-12-08', '06:00');
    seedDatabase(db, seedMs);

    const capturedAtMs = istDateTimeToMs('2026-12-08', '06:55');
    const syncedAtMs = istDateTimeToMs('2026-12-08', '07:20');

    const syncRes = syncOfflineRiderActions(db, {
      riderId: 'usr_rider_1',
      nowMs: syncedAtMs,
      actions: [
        {
          idempotencyKey: 'offline_act_1',
          deliveryId: 'del_2026-12-08_usr_cust_01',
          status: 'delivered',
          proofType: 'gps',
          proofLat: 12.9718,
          proofLng: 77.6412,
          clientTimestampMs: capturedAtMs,
          clientClockOffsetMs: 0,
        },
      ],
    });

    assert.equal(syncRes.results[0].ok, true);
    assert.equal(syncRes.results[0].status, 'delivered');
  });

  it('rejects tampered phone clock (device turned back 1 hour) when syncing after lockout', () => {
    const db = createDatabase(':memory:');
    const seedMs = istDateTimeToMs('2026-12-08', '06:00');
    seedDatabase(db, seedMs);

    // Phone clock claims 6:50 AM, but server-measured clock offset is +3600s (+1 hr => real time 7:50 AM)
    const fakeClientMs = istDateTimeToMs('2026-12-08', '06:50');
    const serverNowMs = istDateTimeToMs('2026-12-08', '07:20');

    const syncRes = syncOfflineRiderActions(db, {
      riderId: 'usr_rider_1',
      nowMs: serverNowMs,
      actions: [
        {
          idempotencyKey: 'offline_tampered_1',
          deliveryId: 'del_2026-12-08_usr_cust_01',
          status: 'delivered',
          proofType: 'gps',
          proofLat: 12.9718,
          proofLng: 77.6412,
          clientTimestampMs: fakeClientMs,
          clientClockOffsetMs: 60 * 60 * 1000, // +1 hour offset reveals clock manipulation
        },
      ],
    });

    assert.equal(syncRes.results[0].ok, false);
    assert.equal(syncRes.results[0].code, 'LOCKOUT_ACTIVE');
  });
});
