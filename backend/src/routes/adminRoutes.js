import { formatIstDate, formatIstDateTime } from '../utils/ist.js';
import { generateId, HttpError } from '../utils/http.js';
import { getSettings, updateSettings } from '../services/settingsService.js';
import { adminAdjustWallet, applyWalletMutation } from '../services/walletService.js';
import { getAdminDemandSheet } from '../services/demandService.js';
import { enforceMorningLockout } from '../services/deliveryService.js';
import { listOffersWithStats } from '../services/offerService.js';
import { notifyUser } from '../services/pushService.js';
import { runInTransaction } from '../db/database.js';

function requireAdmin(user) {
  if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Please sign in first.');
  if (user.role !== 'admin') {
    throw new HttpError(403, 'FORBIDDEN', 'Admin access required.');
  }
}

export function registerAdminRoutes(router) {
  // Dashboard: Today's live delivery status per route + revenue & not-delivered rate
  router.get('/api/admin/dashboard', ({ db, user, nowMs }) => {
    requireAdmin(user);
    const today = formatIstDate(nowMs);
    const lockoutResult = enforceMorningLockout(db, nowMs);
    const settings = getSettings(db);

    const riders = db.prepare("SELECT id, name, phone, address FROM users WHERE role = 'rider' ORDER BY name ASC").all();
    const routeStats = riders.map((r) => {
      const counts = db.prepare(`
        SELECT
          COUNT(*) AS total,
          SUM(CASE WHEN status = 'delivered' THEN 1 ELSE 0 END) AS delivered,
          SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END) AS pending,
          SUM(CASE WHEN status = 'not_delivered' THEN 1 ELSE 0 END) AS not_delivered,
          COALESCE(SUM(charged_paise), 0) AS revenue_paise
        FROM deliveries
        WHERE rider_id = ? AND delivery_date = ? AND status != 'skipped'
      `).get(r.id, today);

      return {
        riderId: r.id,
        riderName: r.name,
        riderPhone: r.phone,
        hub: r.address,
        total: counts.total || 0,
        delivered: counts.delivered || 0,
        pending: counts.pending || 0,
        notDelivered: counts.not_delivered || 0,
        revenuePaise: counts.revenue_paise || 0,
      };
    });

    const totals = routeStats.reduce(
      (acc, r) => ({
        total: acc.total + r.total,
        delivered: acc.delivered + r.delivered,
        pending: acc.pending + r.pending,
        notDelivered: acc.notDelivered + r.notDelivered,
        revenuePaise: acc.revenuePaise + r.revenuePaise,
      }),
      { total: 0, delivered: 0, pending: 0, notDelivered: 0, revenuePaise: 0 },
    );

    const completionRate = totals.total > 0 ? Number(((totals.delivered / totals.total) * 100).toFixed(1)) : 0;
    const notDeliveredRate = totals.total > 0 ? Number(((totals.notDelivered / totals.total) * 100).toFixed(1)) : 0;
    const openComplaints = db.prepare("SELECT COUNT(*) as cnt FROM complaints WHERE status = 'open'").get().cnt;

    return {
      today,
      settings,
      lockout: lockoutResult.lockout,
      totals: {
        ...totals,
        completionRate,
        notDeliveredRate,
        openComplaints,
      },
      routes: routeStats,
    };
  });

  // Tomorrow's (or any date's) Demand Sheet (procurement & packing)
  router.get('/api/admin/demand', ({ db, user, query, nowMs }) => {
    requireAdmin(user);
    return getAdminDemandSheet(db, { targetDate: query.date || null, nowMs });
  });

  // Products CRUD
  router.get('/api/admin/products', ({ db, user }) => {
    requireAdmin(user);
    return { products: db.prepare('SELECT * FROM products ORDER BY is_active DESC, name ASC').all() };
  });

  router.post('/api/admin/products', ({ db, user, body, nowMs }) => {
    requireAdmin(user);
    const {
      name,
      unit,
      pricePaise,
      category = 'Milk',
      imageEmoji = '🥛',
      imageUrl = '',
      description = '',
    } = body;
    if (!name || !unit || !Number.isInteger(Number(pricePaise)) || Number(pricePaise) <= 0) {
      throw new HttpError(400, 'INVALID_PRODUCT', 'name, unit, and positive integer pricePaise are required.');
    }
    const id = generateId('prod');
    db.prepare(`
      INSERT INTO products (id, name, unit, price_paise, category, image_emoji, image_url, description, is_active, created_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1, ?)
    `).run(
      id,
      String(name).trim(),
      String(unit).trim(),
      Number(pricePaise),
      category,
      imageEmoji,
      String(imageUrl || '').trim(),
      description,
      formatIstDateTime(nowMs),
    );
    return { product: db.prepare('SELECT * FROM products WHERE id = ?').get(id) };
  });

  router.patch('/api/admin/products/:id', ({ db, user, params, body }) => {
    requireAdmin(user);
    const existing = db.prepare('SELECT * FROM products WHERE id = ?').get(params.id);
    if (!existing) throw new HttpError(404, 'PRODUCT_NOT_FOUND', 'Product not found.');

    const name = body.name !== undefined ? String(body.name).trim() : existing.name;
    const unit = body.unit !== undefined ? String(body.unit).trim() : existing.unit;
    const pricePaise = body.pricePaise !== undefined ? Number(body.pricePaise) : existing.price_paise;
    const isActive = body.isActive !== undefined ? (body.isActive ? 1 : 0) : existing.is_active;
    const description = body.description !== undefined ? String(body.description) : existing.description;
    const imageUrl = body.imageUrl !== undefined ? String(body.imageUrl).trim() : (existing.image_url || '');

    db.prepare(`
      UPDATE products SET name = ?, unit = ?, price_paise = ?, is_active = ?, description = ?, image_url = ?
      WHERE id = ?
    `).run(name, unit, pricePaise, isActive, description, imageUrl, params.id);
    return { product: db.prepare('SELECT * FROM products WHERE id = ?').get(params.id) };
  });

  // Customers list with subscriptions & wallet balance
  router.get('/api/admin/customers', ({ db, user }) => {
    requireAdmin(user);
    const customers = db.prepare(`
      SELECT u.*, r.name AS rider_name
      FROM users u
      LEFT JOIN users r ON r.id = u.rider_id
      WHERE u.role = 'consumer'
      ORDER BY u.name ASC
    `).all();

    const subs = db.prepare(`
      SELECT s.*, p.name AS product_name, p.unit AS product_unit, p.price_paise
      FROM subscriptions s
      JOIN products p ON p.id = s.product_id
      WHERE s.is_active = 1
    `).all();

    const subsByUser = new Map();
    for (const s of subs) {
      if (!subsByUser.has(s.user_id)) subsByUser.set(s.user_id, []);
      subsByUser.get(s.user_id).push(s);
    }

    return {
      customers: customers.map((c) => ({
        id: c.id,
        name: c.name,
        phone: c.phone,
        address: c.address,
        riderId: c.rider_id,
        riderName: c.rider_name,
        walletBalancePaise: c.wallet_balance_paise,
        streakDays: c.streak_days,
        emptyBottlesDue: c.empty_bottles_due,
        subscriptions: subsByUser.get(c.id) || [],
      })),
    };
  });

  // Manual wallet credit / debit with required reason
  router.post('/api/admin/customers/:id/wallet-adjust', ({ db, user, params, body, nowMs }) => {
    requireAdmin(user);
    const tx = adminAdjustWallet(db, {
      userId: params.id,
      amountPaise: Number(body.amountPaise),
      reason: body.reason,
      adminId: user.sub,
      nowMs,
    });
    const amtRupees = (Math.abs(Number(body.amountPaise)) / 100).toFixed(0);
    notifyUser(db, {
      userId: params.id,
      title: Number(body.amountPaise) > 0 ? 'Wallet Credited' : 'Wallet Debited',
      body: `₹${amtRupees} ${Number(body.amountPaise) > 0 ? 'added' : 'deducted'} — ${body.reason}`,
      type: 'wallet_adjust',
      nowMs,
    });
    return { transaction: tx };
  });

  // Riders list, add rider, assign customer to rider
  router.get('/api/admin/riders', ({ db, user }) => {
    requireAdmin(user);
    const riders = db.prepare(`
      SELECT r.id, r.name, r.phone, r.address,
             COUNT(c.id) AS assigned_customers
      FROM users r
      LEFT JOIN users c ON c.rider_id = r.id AND c.role = 'consumer'
      WHERE r.role = 'rider'
      GROUP BY r.id
      ORDER BY r.name ASC
    `).all();
    return { riders };
  });

  router.post('/api/admin/riders', ({ db, user, body, nowMs }) => {
    requireAdmin(user);
    const phone = String(body.phone || '').replace(/\D/g, '').slice(-10);
    const name = String(body.name || '').trim();
    const address = String(body.hub || body.address || 'Bengaluru Hub').trim();
    if (phone.length !== 10 || !name) {
      throw new HttpError(400, 'INVALID_RIDER', 'Valid 10-digit phone and name are required.');
    }
    const existing = db.prepare('SELECT id FROM users WHERE phone = ?').get(phone);
    if (existing) throw new HttpError(409, 'PHONE_EXISTS', 'A user with this phone already exists.');

    const id = generateId('usr_rider');
    db.prepare(`
      INSERT INTO users (id, phone, name, role, address, created_at)
      VALUES (?, ?, ?, 'rider', ?, ?)
    `).run(id, phone, name, address, formatIstDateTime(nowMs));
    return { rider: db.prepare('SELECT id, phone, name, address FROM users WHERE id = ?').get(id) };
  });

  router.put('/api/admin/customers/:id/assign-rider', ({ db, user, params, body }) => {
    requireAdmin(user);
    const { riderId } = body;
    const rider = db.prepare("SELECT id FROM users WHERE id = ? AND role = 'rider'").get(riderId);
    if (!rider) throw new HttpError(404, 'RIDER_NOT_FOUND', 'Rider not found.');

    db.prepare("UPDATE users SET rider_id = ? WHERE id = ? AND role = 'consumer'").run(riderId, params.id);
    // Also reassign pending deliveries
    db.prepare("UPDATE deliveries SET rider_id = ? WHERE user_id = ? AND status = 'pending'").run(riderId, params.id);
    return { ok: true, customerId: params.id, riderId };
  });

  // Offers CRUD + usage stats
  router.get('/api/admin/offers', ({ db, user }) => {
    requireAdmin(user);
    return { offers: listOffersWithStats(db) };
  });

  router.post('/api/admin/offers', ({ db, user, body, nowMs }) => {
    requireAdmin(user);
    const {
      code,
      title,
      description = '',
      type,
      valuePaise,
      minRechargePaise = 0,
      durationDays = 0,
      eligibility = 'all',
      startDate,
      endDate,
      usageLimitPerUser = 1,
    } = body;

    if (!code || !title || !['first_n_days_at_price', 'recharge_bonus', 'prepaid_free_days'].includes(type)) {
      throw new HttpError(400, 'INVALID_OFFER', 'Valid code, title, and offer type are required.');
    }
    if (!startDate || !endDate || endDate < startDate) {
      throw new HttpError(400, 'INVALID_DATES', 'Valid startDate and endDate are required.');
    }

    const id = generateId('off');
    db.prepare(`
      INSERT INTO offers (
        id, code, title, description, type, value_paise, min_recharge_paise,
        duration_days, eligibility, start_date, end_date, usage_limit_per_user, is_active, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?)
    `).run(
      id,
      String(code).trim().toUpperCase(),
      String(title).trim(),
      String(description).trim(),
      type,
      Number(valuePaise),
      Number(minRechargePaise),
      Number(durationDays),
      eligibility,
      startDate,
      endDate,
      Number(usageLimitPerUser),
      formatIstDateTime(nowMs),
    );
    return { offer: db.prepare('SELECT * FROM offers WHERE id = ?').get(id) };
  });

  router.patch('/api/admin/offers/:id', ({ db, user, params, body }) => {
    requireAdmin(user);
    const existing = db.prepare('SELECT * FROM offers WHERE id = ?').get(params.id);
    if (!existing) throw new HttpError(404, 'OFFER_NOT_FOUND', 'Offer not found.');

    db.prepare(`
      UPDATE offers
      SET title = ?, description = ?, value_paise = ?, min_recharge_paise = ?,
          eligibility = ?, start_date = ?, end_date = ?, usage_limit_per_user = ?, is_active = ?
      WHERE id = ?
    `).run(
      body.title ?? existing.title,
      body.description ?? existing.description,
      body.valuePaise !== undefined ? Number(body.valuePaise) : existing.value_paise,
      body.minRechargePaise !== undefined ? Number(body.minRechargePaise) : existing.min_recharge_paise,
      body.eligibility ?? existing.eligibility,
      body.startDate ?? existing.start_date,
      body.endDate ?? existing.end_date,
      body.usageLimitPerUser !== undefined ? Number(body.usageLimitPerUser) : existing.usage_limit_per_user,
      body.isActive !== undefined ? (body.isActive ? 1 : 0) : existing.is_active,
      params.id,
    );
    return { offer: db.prepare('SELECT * FROM offers WHERE id = ?').get(params.id) };
  });

  // Complaints queue with resolve & refund-to-wallet
  router.get('/api/admin/complaints', ({ db, user }) => {
    requireAdmin(user);
    const complaints = db.prepare(`
      SELECT c.*, u.name AS customer_name, u.phone AS customer_phone
      FROM complaints c
      JOIN users u ON u.id = c.user_id
      ORDER BY CASE WHEN c.status = 'open' THEN 0 ELSE 1 END, c.created_at DESC
    `).all();
    return { complaints };
  });

  router.post('/api/admin/complaints/:id/resolve', ({ db, user, params, body, nowMs }) => {
    requireAdmin(user);
    const refundPaise = Number(body.refundPaise || 0);
    const resolutionNote = String(body.resolutionNote || 'Resolved by operations team').trim();

    return runInTransaction(db, () => {
      const cmp = db.prepare('SELECT * FROM complaints WHERE id = ?').get(params.id);
      if (!cmp) throw new HttpError(404, 'COMPLAINT_NOT_FOUND', 'Complaint not found.');
      if (cmp.status === 'resolved') return { complaint: cmp, alreadyResolved: true };

      const nowStr = formatIstDateTime(nowMs);
      db.prepare(`
        UPDATE complaints
        SET status = 'resolved', refund_paise = ?, resolution_note = ?, resolved_at = ?
        WHERE id = ?
      `).run(refundPaise, resolutionNote, nowStr, cmp.id);

      if (refundPaise > 0) {
        applyWalletMutation(db, {
          userId: cmp.user_id,
          type: 'refund',
          amountPaise: refundPaise,
          description: `Complaint refund (${cmp.category}): ${resolutionNote}`,
          referenceId: cmp.id,
          idempotencyKey: `complaint_refund:${cmp.id}`,
          nowMs,
        });
      }

      notifyUser(db, {
        userId: cmp.user_id,
        title: 'Complaint Resolved',
        body: refundPaise > 0
          ? `₹${(refundPaise / 100).toFixed(0)} refunded to your wallet. ${resolutionNote}`
          : resolutionNote,
        type: 'complaint_resolved',
        data: { complaintId: cmp.id },
        nowMs,
      });

      return { complaint: db.prepare('SELECT * FROM complaints WHERE id = ?').get(cmp.id) };
    });
  });

  // Settings (configurable 8:00 PM cutoff & 7:00 AM lockout)
  router.get('/api/admin/settings', ({ db, user }) => {
    requireAdmin(user);
    return { settings: getSettings(db) };
  });

  router.put('/api/admin/settings', ({ db, user, body, nowMs }) => {
    requireAdmin(user);
    const settings = updateSettings(db, body, nowMs);
    return { settings };
  });
}
