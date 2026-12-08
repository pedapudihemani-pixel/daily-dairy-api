/**
 * Pure IST (Asia/Kolkata, UTC+05:30) date and time utilities.
 * Independent of host OS or client device timezone.
 */

export const IST_OFFSET_MS = 5.5 * 60 * 60 * 1000;

/**
 * Convert any Date or epoch ms to an IST "wall-clock" UTC Date object
 * where getUTCFullYear(), getUTCMonth(), getUTCDate(), getUTCHours(), getUTCMinutes()
 * reflect IST wall-clock components.
 */
export function toIstWallClock(input = Date.now()) {
  const ms = input instanceof Date ? input.getTime() : Number(input);
  return new Date(ms + IST_OFFSET_MS);
}

/**
 * Format an instant (Date or ms) as YYYY-MM-DD in IST.
 */
export function formatIstDate(input = Date.now()) {
  const d = toIstWallClock(input);
  const y = d.getUTCFullYear();
  const m = String(d.getUTCMonth() + 1).padStart(2, '0');
  const day = String(d.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

/**
 * Format an instant as YYYY-MM-DD HH:mm:ss IST.
 */
export function formatIstDateTime(input = Date.now()) {
  const d = toIstWallClock(input);
  const date = formatIstDate(input);
  const hh = String(d.getUTCHours()).padStart(2, '0');
  const mm = String(d.getUTCMinutes()).padStart(2, '0');
  const ss = String(d.getUTCSeconds()).padStart(2, '0');
  return `${date} ${hh}:${mm}:${ss} IST`;
}

/**
 * Add days to a YYYY-MM-DD date string safely (pure calendar math).
 */
export function addDays(dateStr, days) {
  const [y, m, d] = dateStr.split('-').map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d + days));
  const yy = dt.getUTCFullYear();
  const mm = String(dt.getUTCMonth() + 1).padStart(2, '0');
  const dd = String(dt.getUTCDate()).padStart(2, '0');
  return `${yy}-${mm}-${dd}`;
}

/**
 * Difference in calendar days: dateA - dateB.
 */
export function diffDays(dateA, dateB) {
  const [ya, ma, da] = dateA.split('-').map(Number);
  const [yb, mb, db] = dateB.split('-').map(Number);
  const msA = Date.UTC(ya, ma - 1, da);
  const msB = Date.UTC(yb, mb - 1, db);
  return Math.round((msA - msB) / 86400000);
}

/**
 * Day of week for YYYY-MM-DD: 1 = Monday .. 7 = Sunday (ISO weekday).
 */
export function isoWeekday(dateStr) {
  const [y, m, d] = dateStr.split('-').map(Number);
  const dow = new Date(Date.UTC(y, m - 1, d)).getUTCDay();
  return dow === 0 ? 7 : dow;
}

/**
 * Parse "HH:MM" into minutes since midnight (0..1439).
 */
export function parseTimeToMinutes(hhmm) {
  const match = /^(\d{1,2}):(\d{2})$/.exec(String(hhmm || '').trim());
  if (!match) throw new Error(`Invalid HH:MM time: ${hhmm}`);
  const h = Number(match[1]);
  const m = Number(match[2]);
  if (h < 0 || h > 23 || m < 0 || m > 59) {
    throw new Error(`Out-of-range HH:MM time: ${hhmm}`);
  }
  return h * 60 + m;
}

/**
 * Current minutes since midnight in IST for a given instant.
 */
export function istMinutesOfDay(input = Date.now()) {
  const d = toIstWallClock(input);
  return d.getUTCHours() * 60 + d.getUTCMinutes();
}

/**
 * Build an epoch ms timestamp for a specific IST date ("YYYY-MM-DD") and "HH:MM".
 */
export function istDateTimeToMs(dateStr, hhmm) {
  const [y, m, d] = dateStr.split('-').map(Number);
  const mins = parseTimeToMinutes(hhmm);
  const h = Math.floor(mins / 60);
  const min = mins % 60;
  return Date.UTC(y, m - 1, d, h, min, 0, 0) - IST_OFFSET_MS;
}

/**
 * Determine if the nightly order cutoff has passed on IST today,
 * and return the earliest editable delivery date.
 *
 * Before cutoff (e.g. < 20:00 IST): earliestEditableDate = tomorrow.
 * At/after cutoff (>= 20:00 IST): earliestEditableDate = day after tomorrow.
 */
export function getCutoffInfo(nowMs = Date.now(), cutoffTime = '20:00') {
  const today = formatIstDate(nowMs);
  const tomorrow = addDays(today, 1);
  const dayAfterTomorrow = addDays(today, 2);
  const currentMins = istMinutesOfDay(nowMs);
  const cutoffMins = parseTimeToMinutes(cutoffTime);
  const afterCutoff = currentMins >= cutoffMins;
  const earliestEditableDate = afterCutoff ? dayAfterTomorrow : tomorrow;

  return {
    istNow: formatIstDateTime(nowMs),
    today,
    tomorrow,
    dayAfterTomorrow,
    cutoffTime,
    afterCutoff,
    earliestEditableDate,
    minutesUntilCutoff: afterCutoff ? 0 : cutoffMins - currentMins,
    message: afterCutoff
      ? `Past ${cutoffTime} IST cutoff — changes apply from ${dayAfterTomorrow} (day after tomorrow).`
      : `Before ${cutoffTime} IST cutoff — changes apply from ${tomorrow} (tomorrow).`,
  };
}

/**
 * Determine if the morning rider lockout is active on IST today.
 */
export function getLockoutInfo(nowMs = Date.now(), lockoutTime = '07:00') {
  const today = formatIstDate(nowMs);
  const currentMins = istMinutesOfDay(nowMs);
  const lockoutMins = parseTimeToMinutes(lockoutTime);
  const isLockedOut = currentMins >= lockoutMins;

  return {
    istNow: formatIstDateTime(nowMs),
    today,
    lockoutTime,
    isLockedOut,
    minutesRemaining: isLockedOut ? 0 : lockoutMins - currentMins,
    lockoutEpochMs: istDateTimeToMs(today, lockoutTime),
  };
}
