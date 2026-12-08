import { formatIstDateTime } from '../utils/ist.js';
import { generateId } from '../utils/http.js';

export const MILESTONES = [
  { days: 7, badgeName: '7-Day Early Bird', rewardType: 'wallet_credit', rewardValuePaise: 2500, description: '7-day streak reward: ₹25 wallet credit' },
  { days: 30, badgeName: '30-Day Dairy Regular', rewardType: 'wallet_credit', rewardValuePaise: 6000, description: '30-day streak reward: ₹60 credit (Free Curd + bonus)' },
  { days: 90, badgeName: '90-Day Gold Patron', rewardType: 'wallet_credit', rewardValuePaise: 20000, description: '90-day streak reward: ₹200 wallet credit' },
];

/**
 * Update a consumer's delivery streak after a successful paid delivery,
 * and award any newly reached milestone rewards exactly once.
 * Must be called inside a DB transaction.
 *
 * Vacation Pause Policy:
 * - Planned vacation pauses FREEZE (preserve) the streak rather than resetting it.
 * - Successful paid deliveries increment streak_days by 1.
 * - Unplanned payment failures or non-paused missed deliveries reset streak_days to 0.
 */
export function incrementStreakAndAwardMilestones(db, userId, nowMs = Date.now()) {
  const user = db.prepare('SELECT streak_days, longest_streak, wallet_balance_paise FROM users WHERE id = ?').get(userId);
  if (!user) return { streakDays: 0, awardedMilestones: [] };

  const nextStreak = user.streak_days + 1;
  const nextLongest = Math.max(user.longest_streak, nextStreak);
  const nowStr = formatIstDateTime(nowMs);

  db.prepare('UPDATE users SET streak_days = ?, longest_streak = ? WHERE id = ?')
    .run(nextStreak, nextLongest, userId);

  const awardedMilestones = [];
  let runningBalance = user.wallet_balance_paise;

  for (const m of MILESTONES) {
    if (nextStreak >= m.days) {
      const existing = db.prepare(
        'SELECT id FROM milestone_rewards WHERE user_id = ? AND milestone_days = ?',
      ).get(userId, m.days);

      if (!existing) {
        const rewardId = generateId('ms');
        db.prepare(`
          INSERT INTO milestone_rewards (id, user_id, milestone_days, badge_name, reward_type, reward_value_paise, awarded_at)
          VALUES (?, ?, ?, ?, ?, ?, ?)
        `).run(rewardId, userId, m.days, m.badgeName, m.rewardType, m.rewardValuePaise, nowStr);

        // Credit wallet atomically with idempotency key
        runningBalance += m.rewardValuePaise;
        db.prepare('UPDATE users SET wallet_balance_paise = ? WHERE id = ?').run(runningBalance, userId);
        db.prepare(`
          INSERT INTO wallet_transactions (
            id, user_id, type, amount_paise, balance_after_paise, description, reference_id, idempotency_key, created_at
          ) VALUES (?, ?, 'milestone_reward', ?, ?, ?, ?, ?, ?)
        `).run(
          generateId('tx'),
          userId,
          m.rewardValuePaise,
          runningBalance,
          `${m.badgeName} — ${m.description}`,
          rewardId,
          `milestone:${userId}:${m.days}`,
          nowStr,
        );

        awardedMilestones.push({ ...m, id: rewardId });
      }
    }
  }

  return { streakDays: nextStreak, longestStreak: nextLongest, awardedMilestones };
}

/**
 * Reset streak on unplanned failed payment (not called for planned vacation pauses).
 */
export function resetStreak(db, userId) {
  db.prepare('UPDATE users SET streak_days = 0 WHERE id = ?').run(userId);
}

/**
 * Get a consumer's streak summary + earned and upcoming milestones.
 */
export function getStreakSummary(db, userId) {
  const user = db.prepare('SELECT streak_days, longest_streak FROM users WHERE id = ?').get(userId);
  const earned = db.prepare(
    'SELECT * FROM milestone_rewards WHERE user_id = ? ORDER BY milestone_days ASC',
  ).all(userId);
  const earnedDays = new Set(earned.map((e) => e.milestone_days));

  const nextMilestone = MILESTONES.find((m) => !earnedDays.has(m.days)) || null;

  return {
    streakDays: user?.streak_days || 0,
    longestStreak: user?.longest_streak || 0,
    vacationRule: 'Vacation pauses freeze your streak safely without resetting it.',
    earnedMilestones: earned,
    nextMilestone: nextMilestone
      ? {
          ...nextMilestone,
          daysRemaining: Math.max(0, nextMilestone.days - (user?.streak_days || 0)),
        }
      : null,
  };
}
