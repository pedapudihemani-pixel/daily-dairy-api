import { diffDays, formatIstDate, formatIstDateTime, getCutoffInfo, isoWeekday } from '../utils/ist.js';
import { generateId, HttpError } from '../utils/http.js';
import { getSettings } from './settingsService.js';

/**
 * Determine whether a subscription is scheduled to deliver on `targetDate` (YYYY-MM-DD),
 * taking into account start_date, vacation pause range, frequency, and overrides.
 */
export function isSubscriptionDueOnDate(sub, targetDate, override = null) {
  if (!sub.is_active) return { due: false, quantity: 0, reason: 'inactive' };
  if (targetDate < sub.start_date) return { due: false, quantity: 0, reason: 'before_start' };

  // Check vacation pause range (inclusive)
  if (sub.pause_start && sub.pause_end && targetDate >= sub.pause_start && targetDate <= sub.pause_end) {
    return { due: false, quantity: 0, reason: 'paused' };
  }

  // Check frequency
  let matchesFreq = false;
  if (sub.frequency === 'daily') {
    matchesFreq = true;
  } else if (sub.frequency === 'alternate') {
    const daysSinceStart = diffDays(targetDate, sub.start_date);
    matchesFreq = daysSinceStart >= 0 && daysSinceStart % 2 === 0;
  } else if (sub.frequency === 'weekdays') {
    const allowedDays = JSON.parse(sub.weekdays_json || '[]');
    matchesFreq = allowedDays.includes(isoWeekday(targetDate));
  }

  if (!matchesFreq) {
    return { due: false, quantity: 0, reason: 'off_schedule' };
  }

  // Check per-date override (skip or quantity change)
  if (override) {
    if (override.action === 'skip') {
      return { due: false, quantity: 0, reason: 'skipped' };
    }
    if (override.action === 'quantity' && override.quantity > 0) {
      return { due: true, quantity: override.quantity, reason: 'quantity_override' };
    }
  }

  return { due: true, quantity: sub.quantity, reason: 'scheduled' };
}

/**
 * Compute the single-source-of-truth delivery plan for a given `targetDate` (YYYY-MM-DD).
 * Combines active subscriptions + per-date overrides + scheduled add-ons.
 * Used by BOTH the Admin Demand Sheet AND the Rider Route Generator!
 */
export function computePlannedStopsForDate(db, targetDate, { riderId = null } = {}) {
  const userQuery = riderId
    ? `SELECT * FROM users WHERE role = 'consumer' AND rider_id = ? ORDER BY id ASC`
    : `SELECT * FROM users WHERE role = 'consumer' ORDER BY rider_id ASC, id ASC`;
  const consumers = riderId ? db.prepare(userQuery).all(riderId) : db.prepare(userQuery).all();

  const subs = db.prepare(`
    SELECT s.*, p.name AS product_name, p.unit AS product_unit, p.price_paise, p.image_emoji, p.is_active AS product_active
    FROM subscriptions s
    JOIN products p ON p.id = s.product_id
    WHERE s.is_active = 1 AND p.is_active = 1
  `).all();

  const overrides = db.prepare(`
    SELECT * FROM subscription_overrides WHERE delivery_date = ?
  `).all(targetDate);
  const overrideMap = new Map(overrides.map((o) => [o.subscription_id, o]));

  const addons = db.prepare(`
    SELECT a.*, p.name AS product_name, p.unit AS product_unit, p.price_paise, p.image_emoji
    FROM addons a
    JOIN products p ON p.id = a.product_id
    WHERE a.delivery_date = ? AND a.status = 'scheduled' AND p.is_active = 1
  `).all(targetDate);

  const subsByUser = new Map();
  for (const s of subs) {
    if (!subsByUser.has(s.user_id)) subsByUser.set(s.user_id, []);
    subsByUser.get(s.user_id).push(s);
  }

  const addonsByUser = new Map();
  for (const a of addons) {
    if (!addonsByUser.has(a.user_id)) addonsByUser.set(a.user_id, []);
    addonsByUser.get(a.user_id).push(a);
  }

  const stops = [];
  const demandByProduct = new Map();

  for (const user of consumers) {
    const userSubs = subsByUser.get(user.id) || [];
    const userAddons = addonsByUser.get(user.id) || [];
    const itemMap = new Map();

    for (const s of userSubs) {
      const check = isSubscriptionDueOnDate(s, targetDate, overrideMap.get(s.id));
      if (!check.due) continue;

      const existing = itemMap.get(s.product_id);
      if (existing) {
        existing.quantity += check.quantity;
      } else {
        itemMap.set(s.product_id, {
          productId: s.product_id,
          name: s.product_name,
          unit: s.product_unit,
          pricePaise: s.price_paise,
          imageEmoji: s.image_emoji,
          quantity: check.quantity,
          isAddon: false,
        });
      }
    }

    for (const a of userAddons) {
      const existing = itemMap.get(a.product_id);
      if (existing) {
        existing.quantity += a.quantity;
        existing.hasAddon = true;
      } else {
        itemMap.set(a.product_id, {
          productId: a.product_id,
          name: a.product_name,
          unit: a.product_unit,
          pricePaise: a.price_paise,
          imageEmoji: a.image_emoji,
          quantity: a.quantity,
          isAddon: true,
        });
      }
    }

    const items = Array.from(itemMap.values());
    if (items.length === 0) continue;

    const totalPaise = items.reduce((sum, it) => sum + it.pricePaise * it.quantity, 0);

    for (const it of items) {
      const cur = demandByProduct.get(it.productId) || {
        productId: it.productId,
        name: it.name,
        unit: it.unit,
        imageEmoji: it.imageEmoji,
        pricePaise: it.pricePaise,
        totalQuantity: 0,
        totalValuePaise: 0,
      };
      cur.totalQuantity += it.quantity;
      cur.totalValuePaise += it.pricePaise * it.quantity;
      demandByProduct.set(it.productId, cur);
    }

    stops.push({
      userId: user.id,
      customerName: user.name,
      customerPhone: user.phone,
      address: user.address,
      lat: user.lat,
      lng: user.lng,
      deliveryInstructions: user.delivery_instructions,
      riderId: user.rider_id,
      items,
      totalPaise,
    });
  }

  return {
    date: targetDate,
    stopCount: stops.length,
    stops,
    demandSummary: Array.from(demandByProduct.values()),
  };
}

/**
 * Sync the materialized `deliveries` table for a future/pending date so any skip, pause,
 * quantity update, or add-on immediately reflects on the rider's route too.
 */
export function syncPendingDeliveriesForDate(db, targetDate) {
  const planned = computePlannedStopsForDate(db, targetDate);
  const plannedByUser = new Map(planned.stops.map((s) => [s.userId, s]));

  const existingRows = db.prepare('SELECT * FROM deliveries WHERE delivery_date = ?').all(targetDate);
  const existingByUser = new Map(existingRows.map((r) => [r.user_id, r]));

  // Remove or mark skipped any pending delivery that is no longer planned
  for (const row of existingRows) {
    if (row.status === 'pending' && !plannedByUser.has(row.user_id)) {
      db.prepare(`
        UPDATE deliveries SET status = 'skipped', items_json = '[]', total_paise = 0
        WHERE id = ?
      `).run(row.id);
    }
  }

  // Insert or update pending deliveries for planned stops
  const riderStopCounters = new Map();
  for (const stop of planned.stops) {
    const rKey = stop.riderId || 'unassigned';
    const nextOrder = (riderStopCounters.get(rKey) || 0) + 1;
    riderStopCounters.set(rKey, nextOrder);

    const existing = existingByUser.get(stop.userId);
    if (!existing) {
      db.prepare(`
        INSERT INTO deliveries (
          id, user_id, rider_id, delivery_date, stop_order, status,
          total_paise, discount_paise, charged_paise, items_json
        ) VALUES (?, ?, ?, ?, ?, 'pending', ?, 0, 0, ?)
      `).run(
        `del_${targetDate}_${stop.userId}`,
        stop.userId,
        stop.riderId,
        targetDate,
        nextOrder,
        stop.totalPaise,
        JSON.stringify(stop.items),
      );
    } else if (existing.status === 'pending' || existing.status === 'skipped') {
      db.prepare(`
        UPDATE deliveries
        SET status = 'pending', rider_id = ?, total_paise = ?, items_json = ?
        WHERE id = ?
      `).run(stop.riderId, stop.totalPaise, JSON.stringify(stop.items), existing.id);
    }
  }

  return planned;
}

/**
 * Consumer action: Create a new recurring subscription.
 */
export function createSubscription(db, {
  userId,
  productId,
  quantity,
  frequency,
  weekdays = [],
  startDate = null,
  nowMs = Date.now(),
}) {
  const settings = getSettings(db);
  const cutoff = getCutoffInfo(nowMs, settings.cutoffTime);

  const product = db.prepare('SELECT * FROM products WHERE id = ? AND is_active = 1').get(productId);
  if (!product) throw new HttpError(404, 'PRODUCT_NOT_FOUND', 'Product not found or inactive.');

  if (!Number.isInteger(quantity) || quantity < 1 || quantity > 20) {
    throw new HttpError(400, 'INVALID_QUANTITY', 'Quantity must be between 1 and 20.');
  }
  if (!['daily', 'alternate', 'weekdays'].includes(frequency)) {
    throw new HttpError(400, 'INVALID_FREQUENCY', 'Frequency must be daily, alternate, or weekdays.');
  }
  if (frequency === 'weekdays' && (!Array.isArray(weekdays) || weekdays.length === 0)) {
    throw new HttpError(400, 'WEEKDAYS_REQUIRED', 'Please choose at least one weekday (1=Mon..7=Sun).');
  }

  // Enforce cutoff: start date cannot be earlier than earliestEditableDate
  const requestedStart = startDate || cutoff.earliestEditableDate;
  const effectiveStartDate = requestedStart < cutoff.earliestEditableDate
    ? cutoff.earliestEditableDate
    : requestedStart;
  const adjustedForCutoff = effectiveStartDate !== requestedStart;

  const id = generateId('sub');
  const nowStr = formatIstDateTime(nowMs);
  db.prepare(`
    INSERT INTO subscriptions (
      id, user_id, product_id, quantity, frequency, weekdays_json,
      start_date, is_active, created_at, updated_at
    ) VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?)
  `).run(id, userId, productId, quantity, frequency, JSON.stringify(weekdays), effectiveStartDate, nowStr, nowStr);

  // Sync tomorrow/effective date so rider & admin see it immediately
  syncPendingDeliveriesForDate(db, effectiveStartDate);

  const subscription = db.prepare('SELECT * FROM subscriptions WHERE id = ?').get(id);
  return {
    subscription,
    cutoffApplied: adjustedForCutoff || cutoff.afterCutoff,
    effectiveDate: effectiveStartDate,
    message: adjustedForCutoff
      ? `Past ${settings.cutoffTime} IST cutoff — subscription starts from ${effectiveStartDate} (day after tomorrow).`
      : `Subscription active from ${effectiveStartDate}.`,
  };
}

/**
 * Consumer action: Skip tomorrow (or earliest editable date if after 8:00 PM IST cutoff).
 */
export function skipNextDelivery(db, { userId, subscriptionId = null, targetDate = null, nowMs = Date.now() }) {
  const settings = getSettings(db);
  const cutoff = getCutoffInfo(nowMs, settings.cutoffTime);

  const requestedDate = targetDate || cutoff.tomorrow;
  const effectiveDate = requestedDate < cutoff.earliestEditableDate
    ? cutoff.earliestEditableDate
    : requestedDate;
  const appliedAfterCutoff = requestedDate < cutoff.earliestEditableDate;

  const subs = subscriptionId
    ? db.prepare('SELECT * FROM subscriptions WHERE id = ? AND user_id = ? AND is_active = 1').all(subscriptionId, userId)
    : db.prepare('SELECT * FROM subscriptions WHERE user_id = ? AND is_active = 1').all(userId);

  if (subs.length === 0) {
    throw new HttpError(404, 'NO_ACTIVE_SUBSCRIPTION', 'No active subscription found to skip.');
  }

  const nowStr = formatIstDateTime(nowMs);
  const upsert = db.prepare(`
    INSERT INTO subscription_overrides (id, subscription_id, user_id, delivery_date, action, quantity, created_at)
    VALUES (?, ?, ?, ?, 'skip', 0, ?)
    ON CONFLICT(subscription_id, delivery_date) DO UPDATE SET action = 'skip', quantity = 0, created_at = excluded.created_at
  `);

  for (const s of subs) {
    upsert.run(generateId('ovr'), s.id, userId, effectiveDate, nowStr);
  }

  // Immediately update single-source-of-truth deliveries for effectiveDate
  syncPendingDeliveriesForDate(db, effectiveDate);

  return {
    skippedDate: effectiveDate,
    requestedDate,
    afterCutoff: appliedAfterCutoff,
    cutoffTime: settings.cutoffTime,
    message: appliedAfterCutoff
      ? `It is past the ${settings.cutoffTime} IST cutoff — tomorrow's delivery is already locked. Your skip has been applied to ${effectiveDate} (day after tomorrow).`
      : `Delivery for ${effectiveDate} has been skipped and removed from tomorrow's route and dairy demand sheet.`,
  };
}

/**
 * Consumer action: Pause subscription for a vacation date range.
 */
export function pauseSubscription(db, { userId, subscriptionId, pauseStart, pauseEnd, nowMs = Date.now() }) {
  const settings = getSettings(db);
  const cutoff = getCutoffInfo(nowMs, settings.cutoffTime);

  if (!pauseStart || !pauseEnd || pauseEnd < pauseStart) {
    throw new HttpError(400, 'INVALID_DATE_RANGE', 'pauseStart and pauseEnd must be valid YYYY-MM-DD dates with pauseEnd >= pauseStart.');
  }

  const effectiveStart = pauseStart < cutoff.earliestEditableDate ? cutoff.earliestEditableDate : pauseStart;
  const adjustedForCutoff = effectiveStart !== pauseStart;
  const effectiveEnd = pauseEnd < effectiveStart ? effectiveStart : pauseEnd;

  const sub = db.prepare('SELECT * FROM subscriptions WHERE id = ? AND user_id = ?').get(subscriptionId, userId);
  if (!sub) throw new HttpError(404, 'SUBSCRIPTION_NOT_FOUND', 'Subscription not found.');

  db.prepare(`
    UPDATE subscriptions SET pause_start = ?, pause_end = ?, updated_at = ?
    WHERE id = ?
  `).run(effectiveStart, effectiveEnd, formatIstDateTime(nowMs), subscriptionId);

  syncPendingDeliveriesForDate(db, effectiveStart);

  return {
    subscriptionId,
    pauseStart: effectiveStart,
    pauseEnd: effectiveEnd,
    afterCutoff: adjustedForCutoff,
    message: adjustedForCutoff
      ? `Past ${settings.cutoffTime} IST cutoff — vacation pause starts from ${effectiveStart} through ${effectiveEnd}. Your delivery streak stays safely frozen!`
      : `Subscription paused from ${effectiveStart} to ${effectiveEnd}. Your delivery streak stays safely frozen!`,
  };
}

/**
 * Consumer action: Change subscription quantity (applies from tomorrow before cutoff, day after tomorrow after cutoff).
 */
export function updateSubscriptionQuantity(db, { userId, subscriptionId, quantity, nowMs = Date.now() }) {
  const settings = getSettings(db);
  const cutoff = getCutoffInfo(nowMs, settings.cutoffTime);

  if (!Number.isInteger(quantity) || quantity < 1 || quantity > 20) {
    throw new HttpError(400, 'INVALID_QUANTITY', 'Quantity must be between 1 and 20.');
  }

  const sub = db.prepare('SELECT * FROM subscriptions WHERE id = ? AND user_id = ?').get(subscriptionId, userId);
  if (!sub) throw new HttpError(404, 'SUBSCRIPTION_NOT_FOUND', 'Subscription not found.');

  const nowStr = formatIstDateTime(nowMs);
  if (cutoff.afterCutoff) {
    // Preserve tomorrow's locked quantity via override, then update base subscription for day-after-tomorrow onwards
    db.prepare(`
      INSERT OR IGNORE INTO subscription_overrides (id, subscription_id, user_id, delivery_date, action, quantity, created_at)
      VALUES (?, ?, ?, ?, 'quantity', ?, ?)
    `).run(generateId('ovr'), sub.id, userId, cutoff.tomorrow, sub.quantity, nowStr);
  }

  db.prepare('UPDATE subscriptions SET quantity = ?, updated_at = ? WHERE id = ?')
    .run(quantity, nowStr, subscriptionId);

  syncPendingDeliveriesForDate(db, cutoff.earliestEditableDate);

  return {
    subscriptionId,
    quantity,
    effectiveDate: cutoff.earliestEditableDate,
    afterCutoff: cutoff.afterCutoff,
    message: cutoff.afterCutoff
      ? `Past ${settings.cutoffTime} IST cutoff — quantity change to ${quantity} applies from ${cutoff.dayAfterTomorrow} (day after tomorrow).`
      : `Quantity updated to ${quantity} starting tomorrow (${cutoff.tomorrow}).`,
  };
}

/**
 * Consumer action: One-time add-on for tomorrow's delivery (or day after tomorrow if past cutoff).
 */
export function createAddon(db, { userId, productId, quantity, targetDate = null, nowMs = Date.now() }) {
  const settings = getSettings(db);
  const cutoff = getCutoffInfo(nowMs, settings.cutoffTime);

  const product = db.prepare('SELECT * FROM products WHERE id = ? AND is_active = 1').get(productId);
  if (!product) throw new HttpError(404, 'PRODUCT_NOT_FOUND', 'Product not found or inactive.');
  if (!Number.isInteger(quantity) || quantity < 1 || quantity > 20) {
    throw new HttpError(400, 'INVALID_QUANTITY', 'Quantity must be between 1 and 20.');
  }

  const requestedDate = targetDate || cutoff.tomorrow;
  const effectiveDate = requestedDate < cutoff.earliestEditableDate ? cutoff.earliestEditableDate : requestedDate;
  const appliedAfterCutoff = requestedDate < cutoff.earliestEditableDate;

  const id = generateId('add');
  db.prepare(`
    INSERT INTO addons (id, user_id, product_id, quantity, delivery_date, status, created_at)
    VALUES (?, ?, ?, ?, ?, 'scheduled', ?)
  `).run(id, userId, productId, quantity, effectiveDate, formatIstDateTime(nowMs));

  syncPendingDeliveriesForDate(db, effectiveDate);

  return {
    addon: db.prepare('SELECT * FROM addons WHERE id = ?').get(id),
    effectiveDate,
    afterCutoff: appliedAfterCutoff,
    message: appliedAfterCutoff
      ? `Past ${settings.cutoffTime} IST cutoff — add-on scheduled for ${effectiveDate} (day after tomorrow).`
      : `Added ${quantity}x ${product.name} for ${effectiveDate}.`,
  };
}

/**
 * Admin Demand Sheet for a date (defaults to tomorrow IST).
 */
export function getAdminDemandSheet(db, { targetDate = null, nowMs = Date.now() }) {
  const settings = getSettings(db);
  const cutoff = getCutoffInfo(nowMs, settings.cutoffTime);
  const date = targetDate || cutoff.tomorrow;
  const planned = computePlannedStopsForDate(db, date);

  const isLocked = date <= formatIstDate(nowMs) || (date === cutoff.tomorrow && cutoff.afterCutoff);

  return {
    date,
    isLocked,
    cutoffTime: settings.cutoffTime,
    afterCutoff: cutoff.afterCutoff,
    stopCount: planned.stopCount,
    totalUnits: planned.demandSummary.reduce((s, d) => s + d.totalQuantity, 0),
    totalValuePaise: planned.demandSummary.reduce((s, d) => s + d.totalValuePaise, 0),
    products: planned.demandSummary,
  };
}
