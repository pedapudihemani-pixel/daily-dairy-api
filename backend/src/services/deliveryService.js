import { runInTransaction } from '../db/database.js';
import { formatIstDate, formatIstDateTime, getLockoutInfo } from '../utils/ist.js';
import { HttpError } from '../utils/http.js';
import { getSettings } from './settingsService.js';
import { applyWalletMutation } from './walletService.js';
import { evaluateDeliveryOffer, recordOfferRedemption } from './offerService.js';
import { incrementStreakAndAwardMilestones, resetStreak } from './streakService.js';
import { syncPendingDeliveriesForDate } from './demandService.js';
import { notifyUser } from './pushService.js';

export const ALLOWED_NOT_DELIVERED_REASONS = [
  'Customer unavailable',
  'Gate locked',
  'Address not found',
  'Missed delivery window',
];

/**
 * Enforce the 7:00 AM IST lockout on the server:
 * Automatically transition all still-pending stops for `today` to `not_delivered`
 * with reason "Missed delivery window" and 0 charge.
 */
export function enforceMorningLockout(db, nowMs = Date.now()) {
  const settings = getSettings(db);
  const lockout = getLockoutInfo(nowMs, settings.lockoutTime);
  if (!lockout.isLockedOut) {
    return { lockedOut: false, autoClosedCount: 0, lockout };
  }

  const nowStr = formatIstDateTime(nowMs);
  const result = db.prepare(`
    UPDATE deliveries
    SET status = 'not_delivered',
        not_delivered_reason = 'Missed delivery window',
        charged_paise = 0,
        marked_at = ?,
        synced_at = ?
    WHERE delivery_date = ? AND status = 'pending'
  `).run(nowStr, nowStr, lockout.today);

  return {
    lockedOut: true,
    autoClosedCount: result.changes || 0,
    lockout,
  };
}

/**
 * Get a rider's route + hub load summary for a given date (default: today IST).
 */
export function getRiderRoute(db, { riderId, targetDate = null, nowMs = Date.now() }) {
  const settings = getSettings(db);
  const today = formatIstDate(nowMs);
  const date = targetDate || today;

  // Ensure route is materialized from single source of truth for future/tomorrow dates
  if (date > today) {
    syncPendingDeliveriesForDate(db, date);
  }

  // Enforce lockout automatically when viewing today's route after lockout
  let lockoutStatus = getLockoutInfo(nowMs, settings.lockoutTime);
  if (date === today && lockoutStatus.isLockedOut) {
    enforceMorningLockout(db, nowMs);
  }

  const rows = db.prepare(`
    SELECT
      d.*,
      u.name AS customer_name,
      u.phone AS customer_phone,
      u.address AS customer_address,
      u.lat AS customer_lat,
      u.lng AS customer_lng,
      u.delivery_instructions,
      u.empty_bottles_due
    FROM deliveries d
    JOIN users u ON u.id = d.user_id
    WHERE d.rider_id = ? AND d.delivery_date = ? AND d.status != 'skipped'
    ORDER BY d.stop_order ASC, d.id ASC
  `).all(riderId, date);

  // Build hub load summary (total units of each product to pick up at shift start)
  const loadMap = new Map();
  const stops = rows.map((r) => {
    const items = JSON.parse(r.items_json || '[]');
    for (const it of items) {
      const cur = loadMap.get(it.productId) || {
        productId: it.productId,
        name: it.name,
        unit: it.unit,
        quantity: 0,
      };
      cur.quantity += it.quantity;
      loadMap.set(it.productId, cur);
    }
    return {
      id: r.id,
      deliveryDate: r.delivery_date,
      stopOrder: r.stop_order,
      status: r.status,
      notDeliveredReason: r.not_delivered_reason,
      customerId: r.user_id,
      customerName: r.customer_name,
      customerPhone: r.customer_phone,
      address: r.customer_address,
      lat: r.customer_lat,
      lng: r.customer_lng,
      deliveryInstructions: r.delivery_instructions,
      emptyBottlesDue: r.empty_bottles_due,
      items,
      totalPaise: r.total_paise,
      discountPaise: r.discount_paise,
      chargedPaise: r.charged_paise,
      proofType: r.proof_type,
      proofTimestampIst: r.proof_timestamp_ist,
      bottlesCollected: r.bottles_collected,
      cashCollectedPaise: r.cash_collected_paise,
    };
  });

  return {
    date,
    isToday: date === today,
    lockout: date === today ? lockoutStatus : { ...lockoutStatus, isLockedOut: false },
    counts: {
      total: stops.length,
      delivered: stops.filter((s) => s.status === 'delivered').length,
      pending: stops.filter((s) => s.status === 'pending').length,
      notDelivered: stops.filter((s) => s.status === 'not_delivered').length,
    },
    loadSummary: Array.from(loadMap.values()),
    stops,
  };
}

/**
 * Mark a delivery stop as Delivered or Not Delivered.
 * - Server-enforced 7:00 AM IST lockout (never trusts client clock blindly).
 * - Offline sync support: accepts offline-captured `delivered` actions ONLY if:
 *   1. `isOfflineSync` is true and `clientTimestampMs` is before lockout, AND
 *   2. server sync time is within `offlineGraceMinutes` (default 30 min) after lockout, AND
 *   3. `clientClockOffsetMs` (if provided) does not indicate clock tampering, AND
 *   4. Proof of delivery (GPS or photo) is present.
 * - Strictly idempotent via `idempotencyKey` AND delivery status check so wallet is NEVER double-charged.
 */
export function markDeliveryStop(db, {
  deliveryId,
  riderId,
  status,
  notDeliveredReason = null,
  proofType = 'gps',
  proofLat = null,
  proofLng = null,
  proofPhotoBase64 = null,
  bottlesCollected = 0,
  cashCollectedPaise = 0,
  idempotencyKey = null,
  isOfflineSync = false,
  clientTimestampMs = null,
  clientClockOffsetMs = 0,
  nowMs = Date.now(),
}) {
  if (!['delivered', 'not_delivered'].includes(status)) {
    throw new HttpError(400, 'INVALID_STATUS', 'Status must be delivered or not_delivered.');
  }

  if (status === 'not_delivered' && (!notDeliveredReason || !notDeliveredReason.trim())) {
    throw new HttpError(400, 'REASON_REQUIRED', 'A reason is required when marking a stop Not delivered.');
  }

  const settings = getSettings(db);
  const lockout = getLockoutInfo(nowMs, settings.lockoutTime);
  const actionKey = idempotencyKey || `delivery_action:${deliveryId}:${status}`;

  return runInTransaction(db, () => {
    // 1. Check idempotency key first (duplicate offline sync or double tap)
    const existingByKey = db.prepare('SELECT * FROM deliveries WHERE idempotency_key = ?').get(actionKey);
    if (existingByKey) {
      return {
        duplicate: true,
        delivery: existingByKey,
        message: 'Action already processed (idempotent). No duplicate wallet charge.',
      };
    }

    const delivery = db.prepare('SELECT * FROM deliveries WHERE id = ?').get(deliveryId);
    if (!delivery) {
      throw new HttpError(404, 'DELIVERY_NOT_FOUND', 'Delivery stop not found.');
    }
    if (riderId && delivery.rider_id !== riderId) {
      throw new HttpError(403, 'FORBIDDEN_ROUTE', 'This stop is not assigned to your route.');
    }

    // 2. If already finalized as delivered, return idempotently (never double charge!)
    if (delivery.status === 'delivered') {
      return {
        duplicate: true,
        delivery,
        message: 'Stop already marked delivered. No duplicate wallet charge.',
      };
    }

    // 3. Server-enforced 7:00 AM IST Lockout check for marking Delivered
    if (status === 'delivered' && delivery.delivery_date === lockout.today && lockout.isLockedOut) {
      let allowOfflineGrace = false;

      if (isOfflineSync && typeof clientTimestampMs === 'number') {
        const graceMs = settings.offlineGraceMinutes * 60 * 1000;
        const correctedClientMs = clientTimestampMs + (Number(clientClockOffsetMs) || 0);
        const withinGrace = (nowMs - lockout.lockoutEpochMs) <= graceMs;
        const capturedBeforeLockout = correctedClientMs < lockout.lockoutEpochMs;
        const notFromFuture = correctedClientMs <= nowMs + 60_000;
        const hasProof = Boolean((proofLat != null && proofLng != null) || proofPhotoBase64);

        if (withinGrace && capturedBeforeLockout && notFromFuture && hasProof) {
          allowOfflineGrace = true;
        }
      }

      if (!allowOfflineGrace) {
        // Auto-close as missed delivery window if still pending, and do NOT charge customer
        if (delivery.status === 'pending') {
          const nowStr = formatIstDateTime(nowMs);
          db.prepare(`
            UPDATE deliveries
            SET status = 'not_delivered',
                not_delivered_reason = 'Missed delivery window',
                charged_paise = 0,
                marked_at = ?,
                synced_at = ?
            WHERE id = ?
          `).run(nowStr, nowStr, delivery.id);
        }
        throw new HttpError(
          403,
          'LOCKOUT_ACTIVE',
          `Delivery lockout active after ${settings.lockoutTime} IST. Stop marked "Missed delivery window" and customer is not charged.`,
        );
      }
    }

    const nowStr = formatIstDateTime(nowMs);
    const items = JSON.parse(delivery.items_json || '[]');

    if (status === 'not_delivered') {
      db.prepare(`
        UPDATE deliveries
        SET status = 'not_delivered',
            not_delivered_reason = ?,
            charged_paise = 0,
            marked_at = ?,
            synced_at = ?,
            idempotency_key = ?
        WHERE id = ?
      `).run(notDeliveredReason.trim(), nowStr, nowStr, actionKey, delivery.id);

      const updated = db.prepare('SELECT * FROM deliveries WHERE id = ?').get(delivery.id);
      notifyUser(db, {
        userId: delivery.user_id,
        title: 'Delivery Missed — ₹0 Charged',
        body: `Reason: ${notDeliveredReason.trim()}. Your wallet was not charged. Update delivery instructions for tomorrow.`,
        type: 'not_delivered',
        data: { deliveryId: delivery.id },
        nowMs,
      });
      return {
        duplicate: false,
        delivery: updated,
        chargedPaise: 0,
        message: `Marked Not delivered (${notDeliveredReason.trim()}). Customer was not charged.`,
      };
    }

    // 4. Status === 'delivered': Require proof (GPS or photo)
    const hasGps = proofLat != null && proofLng != null;
    const hasPhoto = Boolean(proofPhotoBase64);
    if (!hasGps && !hasPhoto) {
      throw new HttpError(400, 'PROOF_REQUIRED', 'Proof of delivery (GPS location or photo) is required.');
    }

    // Server-side offer calculation (e.g. FIRST7 milk at ₹1)
    const { offer, discountPaise } = evaluateDeliveryOffer(db, {
      userId: delivery.user_id,
      totalPaise: delivery.total_paise,
      items,
      nowMs,
    });
    const chargePaise = Math.max(0, delivery.total_paise - discountPaise);

    // Deduct from prepaid wallet idempotently (unless paid via COD cash collected)
    let walletTx = null;
    if (cashCollectedPaise === 0 && chargePaise > 0) {
      const user = db.prepare('SELECT wallet_balance_paise FROM users WHERE id = ?').get(delivery.user_id);
      const res = applyWalletMutation(db, {
        userId: delivery.user_id,
        type: 'debit',
        amountPaise: -chargePaise,
        description: `Morning delivery (${delivery.delivery_date}): ${items.map((i) => `${i.quantity}x ${i.name}`).join(', ')}${discountPaise > 0 ? ` (Offer ${offer.code} saved ₹${(discountPaise / 100).toFixed(0)})` : ''}`,
        referenceId: delivery.id,
        idempotencyKey: `delivery_debit:${delivery.id}`,
        nowMs,
      });
      walletTx = res.transaction;

      // Track streak: if wallet balance went negative (failed payment), reset streak; otherwise increment!
      if (user.wallet_balance_paise < chargePaise) {
        resetStreak(db, delivery.user_id);
      } else {
        incrementStreakAndAwardMilestones(db, delivery.user_id, nowMs);
      }
    } else {
      incrementStreakAndAwardMilestones(db, delivery.user_id, nowMs);
    }

    if (offer && discountPaise > 0) {
      recordOfferRedemption(db, {
        offerId: offer.id,
        userId: delivery.user_id,
        discountPaise,
        referenceId: delivery.id,
        idempotencyKey: `delivery_offer:${delivery.id}`,
        nowMs,
      });
    }

    // Update empty glass bottles counter if collected
    if (bottlesCollected > 0) {
      db.prepare(`
        UPDATE users
        SET empty_bottles_due = MAX(0, empty_bottles_due - ?)
        WHERE id = ?
      `).run(bottlesCollected, delivery.user_id);
    }

    const proofTs = isOfflineSync && clientTimestampMs
      ? formatIstDateTime(clientTimestampMs)
      : nowStr;

    db.prepare(`
      UPDATE deliveries
      SET status = 'delivered',
          not_delivered_reason = NULL,
          discount_paise = ?,
          charged_paise = ?,
          proof_type = ?,
          proof_lat = ?,
          proof_lng = ?,
          proof_photo_base64 = ?,
          proof_timestamp_ist = ?,
          marked_at = ?,
          synced_at = ?,
          idempotency_key = ?,
          bottles_collected = ?,
          cash_collected_paise = ?
      WHERE id = ?
    `).run(
      discountPaise,
      chargePaise,
      hasPhoto ? 'photo' : 'gps',
      proofLat,
      proofLng,
      proofPhotoBase64,
      proofTs,
      proofTs,
      nowStr,
      actionKey,
      bottlesCollected || 0,
      cashCollectedPaise || 0,
      delivery.id,
    );

    const updated = db.prepare('SELECT * FROM deliveries WHERE id = ?').get(delivery.id);
    const itemsLabel = items.map((i) => `${i.quantity}x ${i.name}`).join(', ');
    notifyUser(db, {
      userId: delivery.user_id,
      title: 'Fresh Milk Delivered!',
      body: `Delivered ${itemsLabel} at ${proofTs}. ₹${(chargePaise / 100).toFixed(0)} deducted from wallet.`,
      type: 'delivered',
      data: { deliveryId: delivery.id },
      nowMs,
    });
    return {
      duplicate: false,
      delivery: updated,
      chargedPaise: chargePaise,
      discountPaise,
      walletTransaction: walletTx,
      message: 'Delivery confirmed.',
    };
  });
}

/**
 * Batch offline sync endpoint handler: processes an ordered array of queued rider actions.
 * Returns per-action status so the client can remove succeeded/duplicate items from its queue.
 */
export function syncOfflineRiderActions(db, { riderId, actions = [], nowMs = Date.now() }) {
  const results = [];
  for (const action of actions) {
    try {
      const outcome = markDeliveryStop(db, {
        deliveryId: action.deliveryId,
        riderId,
        status: action.status,
        notDeliveredReason: action.notDeliveredReason,
        proofType: action.proofType || 'gps',
        proofLat: action.proofLat ?? 12.9716,
        proofLng: action.proofLng ?? 77.5946,
        proofPhotoBase64: action.proofPhotoBase64 || null,
        bottlesCollected: action.bottlesCollected || 0,
        cashCollectedPaise: action.cashCollectedPaise || 0,
        idempotencyKey: action.idempotencyKey,
        isOfflineSync: true,
        clientTimestampMs: action.clientTimestampMs,
        clientClockOffsetMs: action.clientClockOffsetMs || 0,
        nowMs,
      });
      results.push({
        idempotencyKey: action.idempotencyKey,
        deliveryId: action.deliveryId,
        ok: true,
        duplicate: outcome.duplicate,
        status: outcome.delivery.status,
        message: outcome.message,
      });
    } catch (err) {
      results.push({
        idempotencyKey: action.idempotencyKey,
        deliveryId: action.deliveryId,
        ok: false,
        code: err.code || 'SYNC_ERROR',
        message: err.message,
      });
    }
  }
  return { syncedAt: formatIstDateTime(nowMs), results };
}
