import { formatIstDate, formatIstDateTime } from '../utils/ist.js';
import { generateId, HttpError } from '../utils/http.js';

/**
 * Check if a user is considered a "new_subscriber" (0 prior paid deliveries).
 */
export function isNewSubscriber(db, userId) {
  const row = db.prepare(`
    SELECT COUNT(*) as cnt FROM deliveries
    WHERE user_id = ? AND status = 'delivered' AND charged_paise > 0
  `).get(userId);
  return row.cnt === 0;
}

/**
 * Count how many times a user has redeemed an offer.
 */
export function getUserOfferUsageCount(db, offerId, userId) {
  const row = db.prepare(
    'SELECT COUNT(*) as cnt FROM offer_redemptions WHERE offer_id = ? AND user_id = ?',
  ).get(offerId, userId);
  return row.cnt;
}

/**
 * List active offers with eligibility & remaining uses for a specific consumer.
 */
export function listOffersForConsumer(db, userId, nowMs = Date.now()) {
  const today = formatIstDate(nowMs);
  const isNew = isNewSubscriber(db, userId);
  const offers = db.prepare(`
    SELECT * FROM offers
    WHERE is_active = 1 AND start_date <= ? AND end_date >= ?
    ORDER BY created_at ASC
  `).all(today, today);

  return offers.map((o) => {
    const usedCount = getUserOfferUsageCount(db, o.id, userId);
    const eligibleByType = o.eligibility === 'all' || (o.eligibility === 'new_subscriber' && isNew);
    const eligible = eligibleByType && usedCount < o.usage_limit_per_user;
    return {
      ...o,
      usedCount,
      remainingUses: Math.max(0, o.usage_limit_per_user - usedCount),
      eligible,
      ineligibleReason: !eligibleByType
        ? 'Only for new subscribers'
        : usedCount >= o.usage_limit_per_user
          ? 'Usage limit reached'
          : null,
    };
  });
}

/**
 * Server-side calculation of recharge offer bonus.
 * Never trusts discount/bonus values sent by the client.
 */
export function evaluateRechargeOffer(db, { userId, offerCode, amountPaise, nowMs = Date.now() }) {
  if (!offerCode) {
    return { offer: null, bonusPaise: 0, message: null };
  }

  const today = formatIstDate(nowMs);
  const offer = db.prepare('SELECT * FROM offers WHERE UPPER(code) = UPPER(?)').get(offerCode.trim());
  if (!offer) {
    throw new HttpError(404, 'OFFER_NOT_FOUND', `Offer code "${offerCode}" does not exist.`);
  }
  if (!offer.is_active) {
    throw new HttpError(400, 'OFFER_INACTIVE', 'This offer is currently switched off.');
  }
  if (today < offer.start_date || today > offer.end_date) {
    throw new HttpError(400, 'OFFER_EXPIRED', 'This offer is outside its valid date window.');
  }
  if (offer.type !== 'recharge_bonus' && offer.type !== 'prepaid_free_days') {
    throw new HttpError(400, 'OFFER_NOT_FOR_RECHARGE', 'This offer applies to deliveries, not wallet recharges.');
  }
  if (offer.eligibility === 'new_subscriber' && !isNewSubscriber(db, userId)) {
    throw new HttpError(400, 'OFFER_INELIGIBLE', 'This offer is only available to new subscribers.');
  }
  const usedCount = getUserOfferUsageCount(db, offer.id, userId);
  if (usedCount >= offer.usage_limit_per_user) {
    throw new HttpError(400, 'OFFER_LIMIT_REACHED', `You have already used "${offer.code}" the maximum ${offer.usage_limit_per_user} time(s).`);
  }
  if (amountPaise < offer.min_recharge_paise) {
    throw new HttpError(
      400,
      'MIN_RECHARGE_NOT_MET',
      `Minimum recharge of ₹${(offer.min_recharge_paise / 100).toFixed(0)} required for ${offer.code}.`,
    );
  }

  return {
    offer,
    bonusPaise: offer.value_paise,
    message: `You save ₹${(offer.value_paise / 100).toFixed(0)} extra credit with ${offer.code}!`,
  };
}

/**
 * Server-side calculation of delivery-level offer (e.g. FIRST7: first 7 days of milk at ₹1).
 * Returns { offerId, discountPaise } for a single delivery.
 */
export function evaluateDeliveryOffer(db, { userId, totalPaise, items, nowMs = Date.now() }) {
  const today = formatIstDate(nowMs);
  const offer = db.prepare(`
    SELECT * FROM offers
    WHERE type = 'first_n_days_at_price'
      AND is_active = 1
      AND start_date <= ? AND end_date >= ?
    ORDER BY created_at ASC
    LIMIT 1
  `).get(today, today);

  if (!offer) return { offer: null, discountPaise: 0 };

  const usedCount = getUserOfferUsageCount(db, offer.id, userId);
  if (usedCount >= offer.usage_limit_per_user) {
    return { offer: null, discountPaise: 0 };
  }

  // Must either be a brand new subscriber OR already partway through their FIRST7 trial
  const priorNonOfferDeliveries = db.prepare(`
    SELECT COUNT(*) as cnt FROM deliveries
    WHERE user_id = ? AND status = 'delivered' AND discount_paise = 0 AND charged_paise > 0
  `).get(userId).cnt;

  if (offer.eligibility === 'new_subscriber' && priorNonOfferDeliveries > 0 && usedCount === 0) {
    return { offer: null, discountPaise: 0 };
  }

  // Discount the first milk unit to offer.value_paise (e.g. ₹1 = 100 paise)
  const milkItem = items.find((i) => i.pricePaise > offer.value_paise);
  if (!milkItem || totalPaise <= offer.value_paise) {
    return { offer: null, discountPaise: 0 };
  }

  const discountPaise = Math.max(0, milkItem.pricePaise - offer.value_paise);
  return { offer, discountPaise };
}

/**
 * Record an offer redemption idempotently (must be called inside a transaction).
 */
export function recordOfferRedemption(db, { offerId, userId, discountPaise, referenceId, idempotencyKey, nowMs = Date.now() }) {
  const existing = db.prepare('SELECT id FROM offer_redemptions WHERE idempotency_key = ?').get(idempotencyKey);
  if (existing) return existing;

  const id = generateId('red');
  db.prepare(`
    INSERT INTO offer_redemptions (id, offer_id, user_id, discount_paise, reference_id, idempotency_key, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `).run(id, offerId, userId, discountPaise, referenceId, idempotencyKey, formatIstDateTime(nowMs));
  return { id };
}

/**
 * Admin listing of all offers with usage stats (customers used + total discount given).
 */
export function listOffersWithStats(db) {
  return db.prepare(`
    SELECT
      o.*,
      COUNT(DISTINCT r.user_id) AS unique_customers_used,
      COUNT(r.id) AS total_redemptions,
      COALESCE(SUM(r.discount_paise), 0) AS total_discount_paise
    FROM offers o
    LEFT JOIN offer_redemptions r ON r.offer_id = o.id
    GROUP BY o.id
    ORDER BY o.created_at DESC
  `).all();
}
