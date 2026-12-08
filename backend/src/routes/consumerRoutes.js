import { formatIstDate, formatIstDateTime, getCutoffInfo } from '../utils/ist.js';
import { generateId, HttpError } from '../utils/http.js';
import { getSettings } from '../services/settingsService.js';
import { getWalletOverview } from '../services/walletService.js';
import { listOffersForConsumer } from '../services/offerService.js';
import { getStreakSummary } from '../services/streakService.js';
import {
  createAddon,
  createSubscription,
  pauseSubscription,
  skipNextDelivery,
  updateSubscriptionQuantity,
} from '../services/demandService.js';
import { sanitizeUser } from './authRoutes.js';

function requireConsumer(user) {
  if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Please sign in first.');
  if (user.role !== 'consumer' && user.role !== 'admin') {
    throw new HttpError(403, 'FORBIDDEN', 'Consumer access required.');
  }
}

export function registerConsumerRoutes(router) {
  // Public/Consumer active product catalogue
  router.get('/api/products', ({ db }) => {
    const products = db.prepare(
      'SELECT * FROM products WHERE is_active = 1 ORDER BY category ASC, price_paise ASC',
    ).all();
    return { products };
  });

  // Consumer home dashboard (one round-trip for snappy mobile UX)
  router.get('/api/consumer/home', ({ db, user, nowMs }) => {
    requireConsumer(user);
    const freshUser = db.prepare('SELECT * FROM users WHERE id = ?').get(user.sub);
    const settings = getSettings(db);
    const cutoff = getCutoffInfo(nowMs, settings.cutoffTime);

    const subscriptions = db.prepare(`
      SELECT s.*, p.name AS product_name, p.unit AS product_unit, p.price_paise, p.image_emoji
      FROM subscriptions s
      JOIN products p ON p.id = s.product_id
      WHERE s.user_id = ? AND s.is_active = 1
      ORDER BY s.created_at ASC
    `).all(user.sub).map((s) => ({
      ...s,
      weekdays: JSON.parse(s.weekdays_json || '[]'),
    }));

    const upcomingOverrides = db.prepare(`
      SELECT * FROM subscription_overrides
      WHERE user_id = ? AND delivery_date >= ?
      ORDER BY delivery_date ASC
    `).all(user.sub, cutoff.today);

    const upcomingAddons = db.prepare(`
      SELECT a.*, p.name AS product_name, p.unit AS product_unit, p.price_paise, p.image_emoji
      FROM addons a
      JOIN products p ON p.id = a.product_id
      WHERE a.user_id = ? AND a.delivery_date >= ? AND a.status = 'scheduled'
      ORDER BY a.delivery_date ASC
    `).all(user.sub, cutoff.today);

    const wallet = getWalletOverview(db, user.sub);
    const streak = getStreakSummary(db, user.sub);
    const offers = listOffersForConsumer(db, user.sub, nowMs);

    return {
      user: sanitizeUser(freshUser),
      cutoff,
      subscriptions,
      upcomingOverrides,
      upcomingAddons,
      wallet: {
        balancePaise: wallet.balancePaise,
        avgDailyCostPaise: wallet.avgDailyCostPaise,
        daysCovered: wallet.daysCovered,
        lowBalanceWarning: wallet.lowBalanceWarning,
        warningMessage: wallet.warningMessage,
      },
      streak,
      offers,
    };
  });

  // Create subscription
  router.post('/api/consumer/subscriptions', ({ db, user, body, nowMs }) => {
    requireConsumer(user);
    return createSubscription(db, {
      userId: user.sub,
      productId: body.productId,
      quantity: Number(body.quantity),
      frequency: body.frequency,
      weekdays: body.weekdays || [],
      startDate: body.startDate || null,
      nowMs,
    });
  });

  // Skip tomorrow (or day-after-tomorrow if past cutoff)
  router.post('/api/consumer/subscriptions/skip', ({ db, user, body, nowMs }) => {
    requireConsumer(user);
    return skipNextDelivery(db, {
      userId: user.sub,
      subscriptionId: body.subscriptionId || null,
      targetDate: body.targetDate || null,
      nowMs,
    });
  });

  // Pause subscription for vacation date range
  router.post('/api/consumer/subscriptions/:id/pause', ({ db, user, params, body, nowMs }) => {
    requireConsumer(user);
    return pauseSubscription(db, {
      userId: user.sub,
      subscriptionId: params.id,
      pauseStart: body.pauseStart,
      pauseEnd: body.pauseEnd,
      nowMs,
    });
  });

  // Change subscription quantity
  router.patch('/api/consumer/subscriptions/:id/quantity', ({ db, user, params, body, nowMs }) => {
    requireConsumer(user);
    return updateSubscriptionQuantity(db, {
      userId: user.sub,
      subscriptionId: params.id,
      quantity: Number(body.quantity),
      nowMs,
    });
  });

  // One-time add-on for tomorrow
  router.post('/api/consumer/addons', ({ db, user, body, nowMs }) => {
    requireConsumer(user);
    return createAddon(db, {
      userId: user.sub,
      productId: body.productId,
      quantity: Number(body.quantity || 1),
      targetDate: body.targetDate || null,
      nowMs,
    });
  });

  // Update delivery instructions (e.g. ring bell, leave at door, hang bag on gate)
  router.put('/api/consumer/delivery-instructions', ({ db, user, body }) => {
    requireConsumer(user);
    const instructions = String(body.deliveryInstructions || '').trim();
    if (!instructions) {
      throw new HttpError(400, 'INVALID_INSTRUCTIONS', 'Delivery instructions cannot be empty.');
    }
    db.prepare('UPDATE users SET delivery_instructions = ? WHERE id = ?').run(instructions, user.sub);
    return { ok: true, deliveryInstructions: instructions };
  });

  // Wallet balance & ledger
  router.get('/api/consumer/wallet', ({ db, user, nowMs }) => {
    requireConsumer(user);
    const overview = getWalletOverview(db, user.sub);
    const offers = listOffersForConsumer(db, user.sub, nowMs).filter(
      (o) => o.type === 'recharge_bonus' || o.type === 'prepaid_free_days',
    );
    return { ...overview, rechargeOffers: offers };
  });

  // Delivery calendar (month or last 30 days)
  router.get('/api/consumer/calendar', ({ db, user, query, nowMs }) => {
    requireConsumer(user);
    const today = formatIstDate(nowMs);
    const monthPrefix = query.month || today.slice(0, 7); // YYYY-MM

    const deliveries = db.prepare(`
      SELECT id, delivery_date, status, not_delivered_reason, total_paise, discount_paise, charged_paise, items_json, proof_timestamp_ist
      FROM deliveries
      WHERE user_id = ? AND delivery_date LIKE ?
      ORDER BY delivery_date DESC
    `).all(user.sub, `${monthPrefix}%`).map((d) => ({
      ...d,
      items: JSON.parse(d.items_json || '[]'),
    }));

    const skippedOverrides = db.prepare(`
      SELECT DISTINCT delivery_date FROM subscription_overrides
      WHERE user_id = ? AND action = 'skip' AND delivery_date LIKE ?
    `).all(user.sub, `${monthPrefix}%`).map((r) => r.delivery_date);

    return {
      month: monthPrefix,
      today,
      deliveries,
      skippedDates: skippedOverrides,
    };
  });

  // Raise a complaint (spoilt, leaked, missed)
  router.post('/api/consumer/complaints', ({ db, user, body, nowMs }) => {
    requireConsumer(user);
    const { deliveryId = null, category, description, photoBase64 = null } = body;
    if (!['spoilt', 'leaked', 'missed'].includes(category)) {
      throw new HttpError(400, 'INVALID_CATEGORY', 'Category must be spoilt, leaked, or missed.');
    }
    if (!description || !String(description).trim()) {
      throw new HttpError(400, 'DESCRIPTION_REQUIRED', 'Please describe the issue.');
    }
    const id = generateId('cmp');
    db.prepare(`
      INSERT INTO complaints (id, user_id, delivery_id, category, description, photo_base64, status, refund_paise, created_at)
      VALUES (?, ?, ?, ?, ?, ?, 'open', 0, ?)
    `).run(id, user.sub, deliveryId, category, String(description).trim(), photoBase64, formatIstDateTime(nowMs));

    return { complaint: db.prepare('SELECT * FROM complaints WHERE id = ?').get(id) };
  });

  router.get('/api/consumer/complaints', ({ db, user }) => {
    requireConsumer(user);
    const complaints = db.prepare(
      'SELECT * FROM complaints WHERE user_id = ? ORDER BY created_at DESC',
    ).all(user.sub);
    return { complaints };
  });
}
