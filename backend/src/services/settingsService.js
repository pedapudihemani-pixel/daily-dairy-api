import { formatIstDateTime, parseTimeToMinutes } from '../utils/ist.js';
import { HttpError } from '../utils/http.js';

export function getSettings(db) {
  const rows = db.prepare('SELECT key, value FROM settings').all();
  const map = Object.fromEntries(rows.map((r) => [r.key, r.value]));
  return {
    cutoffTime: map.cutoff_time || '20:00',
    lockoutTime: map.lockout_time || '07:00',
    lowBalanceDays: Number(map.low_balance_days || 2),
    offlineGraceMinutes: Number(map.offline_grace_minutes || 30),
  };
}

export function updateSettings(db, updates, nowMs = Date.now()) {
  const nowStr = formatIstDateTime(nowMs);
  const upsert = db.prepare(
    'INSERT OR REPLACE INTO settings (key, value, updated_at) VALUES (?, ?, ?)',
  );

  if (updates.cutoffTime !== undefined) {
    try {
      parseTimeToMinutes(updates.cutoffTime);
    } catch {
      throw new HttpError(400, 'INVALID_CUTOFF_TIME', 'cutoffTime must be in HH:MM 24h format (e.g. 20:00)');
    }
    upsert.run('cutoff_time', updates.cutoffTime, nowStr);
  }

  if (updates.lockoutTime !== undefined) {
    try {
      parseTimeToMinutes(updates.lockoutTime);
    } catch {
      throw new HttpError(400, 'INVALID_LOCKOUT_TIME', 'lockoutTime must be in HH:MM 24h format (e.g. 07:00)');
    }
    upsert.run('lockout_time', updates.lockoutTime, nowStr);
  }

  if (updates.lowBalanceDays !== undefined) {
    const val = Number(updates.lowBalanceDays);
    if (!Number.isInteger(val) || val < 1 || val > 14) {
      throw new HttpError(400, 'INVALID_LOW_BALANCE_DAYS', 'lowBalanceDays must be an integer between 1 and 14');
    }
    upsert.run('low_balance_days', String(val), nowStr);
  }

  if (updates.offlineGraceMinutes !== undefined) {
    const val = Number(updates.offlineGraceMinutes);
    if (!Number.isInteger(val) || val < 0 || val > 120) {
      throw new HttpError(400, 'INVALID_GRACE_MINUTES', 'offlineGraceMinutes must be between 0 and 120');
    }
    upsert.run('offline_grace_minutes', String(val), nowStr);
  }

  return getSettings(db);
}
