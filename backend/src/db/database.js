import fs from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';

export function createDatabase(dbPath = ':memory:') {
  if (dbPath !== ':memory:') {
    fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  }

  const db = new DatabaseSync(dbPath);
  db.exec('PRAGMA journal_mode = WAL;');
  db.exec('PRAGMA foreign_keys = ON;');

  db.exec(`
    CREATE TABLE IF NOT EXISTS settings (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL,
      updated_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS users (
      id TEXT PRIMARY KEY,
      phone TEXT UNIQUE NOT NULL,
      name TEXT NOT NULL,
      role TEXT NOT NULL CHECK(role IN ('consumer', 'rider', 'admin')),
      address TEXT DEFAULT '',
      lat REAL DEFAULT 12.9716,
      lng REAL DEFAULT 77.5946,
      delivery_instructions TEXT DEFAULT 'Leave at door',
      rider_id TEXT REFERENCES users(id),
      wallet_balance_paise INTEGER NOT NULL DEFAULT 0,
      streak_days INTEGER NOT NULL DEFAULT 0,
      longest_streak INTEGER NOT NULL DEFAULT 0,
      empty_bottles_due INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS products (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      unit TEXT NOT NULL,
      price_paise INTEGER NOT NULL,
      category TEXT NOT NULL DEFAULT 'Milk',
      image_emoji TEXT NOT NULL DEFAULT '🥛',
      image_url TEXT DEFAULT '',
      description TEXT DEFAULT '',
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS subscriptions (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id),
      product_id TEXT NOT NULL REFERENCES products(id),
      quantity INTEGER NOT NULL CHECK(quantity > 0),
      frequency TEXT NOT NULL CHECK(frequency IN ('daily', 'alternate', 'weekdays')),
      weekdays_json TEXT DEFAULT '[]',
      start_date TEXT NOT NULL,
      pause_start TEXT,
      pause_end TEXT,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS subscription_overrides (
      id TEXT PRIMARY KEY,
      subscription_id TEXT NOT NULL REFERENCES subscriptions(id),
      user_id TEXT NOT NULL REFERENCES users(id),
      delivery_date TEXT NOT NULL,
      action TEXT NOT NULL CHECK(action IN ('skip', 'quantity')),
      quantity INTEGER,
      created_at TEXT NOT NULL,
      UNIQUE(subscription_id, delivery_date)
    );

    CREATE TABLE IF NOT EXISTS addons (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id),
      product_id TEXT NOT NULL REFERENCES products(id),
      quantity INTEGER NOT NULL CHECK(quantity > 0),
      delivery_date TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'scheduled' CHECK(status IN ('scheduled', 'delivered', 'cancelled')),
      created_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS deliveries (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id),
      rider_id TEXT REFERENCES users(id),
      delivery_date TEXT NOT NULL,
      stop_order INTEGER NOT NULL DEFAULT 1,
      status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending', 'delivered', 'skipped', 'not_delivered')),
      not_delivered_reason TEXT,
      total_paise INTEGER NOT NULL DEFAULT 0,
      discount_paise INTEGER NOT NULL DEFAULT 0,
      charged_paise INTEGER NOT NULL DEFAULT 0,
      items_json TEXT NOT NULL DEFAULT '[]',
      proof_type TEXT,
      proof_lat REAL,
      proof_lng REAL,
      proof_photo_base64 TEXT,
      proof_timestamp_ist TEXT,
      marked_at TEXT,
      synced_at TEXT,
      idempotency_key TEXT UNIQUE,
      bottles_collected INTEGER NOT NULL DEFAULT 0,
      cash_collected_paise INTEGER NOT NULL DEFAULT 0,
      UNIQUE(user_id, delivery_date)
    );

    CREATE TABLE IF NOT EXISTS wallet_transactions (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id),
      type TEXT NOT NULL CHECK(type IN ('credit', 'debit', 'offer_bonus', 'milestone_reward', 'admin_credit', 'admin_debit', 'refund')),
      amount_paise INTEGER NOT NULL,
      balance_after_paise INTEGER NOT NULL,
      description TEXT NOT NULL,
      reference_id TEXT,
      idempotency_key TEXT UNIQUE,
      created_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS payment_orders (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id),
      razorpay_order_id TEXT UNIQUE NOT NULL,
      razorpay_payment_id TEXT,
      amount_paise INTEGER NOT NULL,
      offer_id TEXT,
      bonus_paise INTEGER NOT NULL DEFAULT 0,
      status TEXT NOT NULL DEFAULT 'created' CHECK(status IN ('created', 'paid', 'failed')),
      created_at TEXT NOT NULL,
      paid_at TEXT
    );

    CREATE TABLE IF NOT EXISTS offers (
      id TEXT PRIMARY KEY,
      code TEXT UNIQUE NOT NULL,
      title TEXT NOT NULL,
      description TEXT NOT NULL,
      type TEXT NOT NULL CHECK(type IN ('first_n_days_at_price', 'recharge_bonus', 'prepaid_free_days')),
      value_paise INTEGER NOT NULL,
      min_recharge_paise INTEGER NOT NULL DEFAULT 0,
      duration_days INTEGER NOT NULL DEFAULT 0,
      eligibility TEXT NOT NULL DEFAULT 'all' CHECK(eligibility IN ('all', 'new_subscriber')),
      start_date TEXT NOT NULL,
      end_date TEXT NOT NULL,
      usage_limit_per_user INTEGER NOT NULL DEFAULT 1,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS offer_redemptions (
      id TEXT PRIMARY KEY,
      offer_id TEXT NOT NULL REFERENCES offers(id),
      user_id TEXT NOT NULL REFERENCES users(id),
      discount_paise INTEGER NOT NULL,
      reference_id TEXT,
      idempotency_key TEXT UNIQUE,
      created_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS milestone_rewards (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id),
      milestone_days INTEGER NOT NULL,
      badge_name TEXT NOT NULL,
      reward_type TEXT NOT NULL CHECK(reward_type IN ('wallet_credit', 'free_addon')),
      reward_value_paise INTEGER NOT NULL,
      awarded_at TEXT NOT NULL,
      UNIQUE(user_id, milestone_days)
    );

    CREATE TABLE IF NOT EXISTS complaints (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id),
      delivery_id TEXT REFERENCES deliveries(id),
      category TEXT NOT NULL CHECK(category IN ('spoilt', 'leaked', 'missed')),
      description TEXT NOT NULL,
      photo_base64 TEXT,
      status TEXT NOT NULL DEFAULT 'open' CHECK(status IN ('open', 'resolved')),
      refund_paise INTEGER NOT NULL DEFAULT 0,
      resolution_note TEXT,
      created_at TEXT NOT NULL,
      resolved_at TEXT
    );

    CREATE TABLE IF NOT EXISTS notifications (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id),
      title TEXT NOT NULL,
      body TEXT NOT NULL,
      type TEXT NOT NULL DEFAULT 'general',
      is_read INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    );
  `);

  // Safe migrations for existing SQLite databases
  try {
    db.exec("ALTER TABLE products ADD COLUMN image_url TEXT DEFAULT '';");
  } catch {
    // Column already exists
  }
  try {
    db.exec("ALTER TABLE users ADD COLUMN fcm_token TEXT DEFAULT '';");
  } catch {
    // Column already exists
  }

  return db;
}

/**
 * Run a synchronous function inside a SQLite IMMEDIATE transaction.
 */
export function runInTransaction(db, fn) {
  db.exec('BEGIN IMMEDIATE');
  try {
    const result = fn();
    db.exec('COMMIT');
    return result;
  } catch (err) {
    try {
      db.exec('ROLLBACK');
    } catch {
      // ignore rollback error if already aborted
    }
    throw err;
  }
}
