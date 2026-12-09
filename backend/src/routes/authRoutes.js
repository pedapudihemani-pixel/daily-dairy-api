import { config } from '../config.js';
import { formatIstDateTime } from '../utils/ist.js';
import { generateId, HttpError, signToken } from '../utils/http.js';

export function registerAuthRoutes(router) {
  // Step 1: Request OTP (mock OTP = 123456)
  router.post('/api/auth/request-otp', ({ body }) => {
    const phone = String(body.phone || '').replace(/\D/g, '').slice(-10);
    if (phone.length !== 10) {
      throw new HttpError(400, 'INVALID_PHONE', 'Please enter a valid 10-digit Indian mobile number.');
    }
    return {
      ok: true,
      phone,
      mockOtpHint: config.mockOtp,
      message: `OTP sent to +91 ${phone} (Demo OTP: ${config.mockOtp})`,
    };
  });

  // Step 2: Verify OTP & sign in (auto-creates consumer if phone is new)
  router.post('/api/auth/verify-otp', ({ db, body }) => {
    const phone = String(body.phone || '').replace(/\D/g, '').slice(-10);
    const otp = String(body.otp || '').trim();
    if (phone.length !== 10) {
      throw new HttpError(400, 'INVALID_PHONE', 'Please enter a valid 10-digit mobile number.');
    }
    if (otp !== config.mockOtp) {
      throw new HttpError(401, 'INVALID_OTP', `Invalid OTP. Use demo OTP ${config.mockOtp}.`);
    }

    let user = db.prepare('SELECT * FROM users WHERE phone = ?').get(phone);
    if (!user) {
      const id = generateId('usr_cust');
      const nowStr = formatIstDateTime();
      const name = body.name?.trim() || `Customer ${phone.slice(-4)}`;
      db.prepare(`
        INSERT INTO users (
          id, phone, name, role, address, lat, lng, delivery_instructions,
          rider_id, wallet_balance_paise, streak_days, longest_streak, empty_bottles_due, created_at
        ) VALUES (?, ?, ?, 'consumer', 'Indiranagar, Bengaluru', 12.9716, 77.6412, 'Leave at door', 'usr_rider_1', 0, 0, 0, 0, ?)
      `).run(id, phone, name, nowStr);
      user = db.prepare('SELECT * FROM users WHERE id = ?').get(id);
    }

    const token = signToken({ sub: user.id, role: user.role, phone: user.phone });
    return {
      token,
      serverTimeMs: Date.now(),
      user: sanitizeUser(user),
    };
  });

  // Current profile
  router.get('/api/auth/me', ({ db, user }) => {
    if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Authentication required.');
    const fresh = db.prepare('SELECT * FROM users WHERE id = ?').get(user.sub);
    if (!fresh) throw new HttpError(404, 'USER_NOT_FOUND', 'User not found.');
    return { user: sanitizeUser(fresh), serverTimeMs: Date.now() };
  });

  // Register/update device FCM token for push notifications
  router.post('/api/auth/fcm-token', ({ db, user, body }) => {
    if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Authentication required.');
    const fcmToken = String(body.fcmToken || '').trim();
    if (!fcmToken) throw new HttpError(400, 'TOKEN_REQUIRED', 'fcmToken is required.');
    db.prepare('UPDATE users SET fcm_token = ? WHERE id = ?').run(fcmToken, user.sub);
    return { ok: true };
  });

  // List recent notifications for logged-in user
  router.get('/api/notifications', ({ db, user }) => {
    if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Authentication required.');
    const notifications = db.prepare(
      'SELECT * FROM notifications WHERE user_id = ? ORDER BY created_at DESC, rowid DESC LIMIT 30',
    ).all(user.sub);
    return { notifications };
  });
}

export function sanitizeUser(u) {
  return {
    id: u.id,
    phone: u.phone,
    name: u.name,
    role: u.role,
    address: u.address,
    lat: u.lat,
    lng: u.lng,
    deliveryInstructions: u.delivery_instructions,
    riderId: u.rider_id,
    walletBalancePaise: u.wallet_balance_paise,
    streakDays: u.streak_days,
    longestStreak: u.longest_streak,
    emptyBottlesDue: u.empty_bottles_due,
  };
}
