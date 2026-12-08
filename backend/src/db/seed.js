import { addDays, formatIstDate, formatIstDateTime } from '../utils/ist.js';
import { runInTransaction } from './database.js';

/**
 * Idempotently seed the database with:
 * - Default settings (20:00 IST cutoff, 07:00 IST lockout)
 * - 8 dairy products
 * - 1 Admin, 2 Riders, 20 Consumers (including 2 reviewer demo consumers)
 * - 3 Offers (First 7 Days @ ₹1, ₹100 Bonus on ₹2,000 Recharge, 2 Free Days on 30-Day Prepaid)
 * - 7 days of delivery history + wallet ledger
 * - Today's active routes for both riders
 */
export function seedDatabase(db, nowMs = Date.now()) {
  const existingUsers = db.prepare('SELECT COUNT(*) as cnt FROM users').get();
  if (existingUsers.cnt > 0) {
    return { seeded: false, reason: 'already_seeded' };
  }

  const today = formatIstDate(nowMs);
  const nowStr = formatIstDateTime(nowMs);

  return runInTransaction(db, () => {
    // 1. Settings
    const insertSetting = db.prepare(
      'INSERT OR REPLACE INTO settings (key, value, updated_at) VALUES (?, ?, ?)',
    );
    insertSetting.run('cutoff_time', '20:00', nowStr);
    insertSetting.run('lockout_time', '07:00', nowStr);
    insertSetting.run('low_balance_days', '2', nowStr);
    insertSetting.run('offline_grace_minutes', '30', nowStr);

    // 2. Products (8 items)
    const products = [
      ['prod_cow_milk', 'Farm Fresh Cow Milk', '500 ml', 6000, 'Milk', '🥛', 'A2-rich fresh cow milk delivered chilled within 4 hours of milking.'],
      ['prod_buffalo_milk', 'Creamy Buffalo Milk', '500 ml', 7000, 'Milk', '🍼', 'Thick, high-fat buffalo milk ideal for curd, tea, and sweets.'],
      ['prod_a2_gir', 'A2 Gir Cow Milk (Glass Bottle)', '1 L', 13000, 'Milk', '🫙', 'Pure Gir cow milk in reusable returnable glass bottles.'],
      ['prod_curd', 'Homestyle Set Curd', '400 g', 4500, 'Curd', '🥣', 'Thick, naturally set probiotic curd with zero preservatives.'],
      ['prod_paneer', 'Fresh Malai Paneer', '200 g', 9500, 'Paneer', '🧀', 'Soft cottage cheese made fresh every night from whole milk.'],
      ['prod_ghee', 'Bilona Cow Ghee', '500 ml', 65000, 'Ghee', '🍯', 'Traditional hand-churned A2 Bilona ghee in glass jar.'],
      ['prod_butter', 'Cultured White Butter', '200 g', 14000, 'Butter', '🧈', 'Unsalted fresh makkhan churned from cultured cream.'],
      ['prod_buttermilk', 'Spiced Chaas (Buttermilk)', '250 ml', 2500, 'Beverages', '🥤', 'Refreshing jeera-curry leaf buttermilk.'],
    ];

    const insertProduct = db.prepare(`
      INSERT INTO products (id, name, unit, price_paise, category, image_emoji, description, is_active, created_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?)
    `);
    for (const p of products) {
      insertProduct.run(...p, nowStr);
    }

    // 3. Users: 1 Admin, 2 Riders, 20 Consumers
    const insertUser = db.prepare(`
      INSERT INTO users (
        id, phone, name, role, address, lat, lng, delivery_instructions,
        rider_id, wallet_balance_paise, streak_days, longest_streak, empty_bottles_due, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `);

    // Admin
    insertUser.run(
      'usr_admin_1', '9999999999', 'Ananya Rao (Ops Admin)', 'admin',
      'Daily Dairy Central Hub, Indiranagar, Bengaluru', 12.9784, 77.6408, '',
      null, 0, 0, 0, 0, nowStr,
    );

    // Riders
    insertUser.run(
      'usr_rider_1', '9000000001', 'Ravi Kumar', 'rider',
      'Indiranagar & Koramangala Hub, Bengaluru', 12.9784, 77.6408, '',
      null, 0, 0, 0, 0, nowStr,
    );
    insertUser.run(
      'usr_rider_2', '9000000002', 'Suresh Gowda', 'rider',
      'HSR Layout & Jayanagar Hub, Bengaluru', 12.9121, 77.6446, '',
      null, 0, 0, 0, 0, nowStr,
    );

    const customerData = [
      // Demo Consumer 1: Active subscription, healthy balance, 6-day streak, 7 days history
      ['usr_cust_01', '9876543210', 'Priya Sharma', '14, 12th Main, HAL 2nd Stage, Indiranagar, Bengaluru', 12.9718, 77.6412, 'Hang the insulated bag on the front gate', 'usr_rider_1', 85000, 6, 12, 3, 'prod_cow_milk', 2, 'daily'],
      // Demo Consumer 2: Brand new account with NO subscription (for testing new sign-up + FIRST7 offer)
      ['usr_cust_02', '9876543211', 'Arjun Mehta', '402, Palm Meadows Apt, Koramangala 4th Block, Bengaluru', 12.9352, 77.6245, 'Leave at door, do not ring bell', 'usr_rider_1', 0, 0, 0, 0, null, 0, null],
      // 18 more realistic Bengaluru customers (8 on Rider 1, 10 on Rider 2)
      ['usr_cust_03', '9876543212', 'Kavitha Nair', '22, 6th Cross, Indiranagar, Bengaluru', 12.9760, 77.6380, 'Leave in milk box near stairs', 'usr_rider_1', 9000, 5, 14, 2, 'prod_a2_gir', 1, 'daily'],
      ['usr_cust_04', '9876543213', 'Rohan Kulkarni', '88, 100ft Road, Indiranagar, Bengaluru', 12.9735, 77.6405, 'Ring bell once and leave at door', 'usr_rider_1', 124000, 9, 9, 1, 'prod_cow_milk', 1, 'daily'],
      ['usr_cust_05', '9876543214', 'Deepa Menon', '105, Shanthi Niketan, Koramangala 6th Block, Bengaluru', 12.9380, 77.6200, 'Hand over to security guard', 'usr_rider_1', 42000, 4, 10, 0, 'prod_buffalo_milk', 2, 'daily'],
      ['usr_cust_06', '9876543215', 'Vikram Hegde', '310, Sobha Classic, Koramangala 3rd Block, Bengaluru', 12.9310, 77.6280, 'Hang bag on gate latch', 'usr_rider_1', 18000, 7, 7, 2, 'prod_cow_milk', 2, 'daily'],
      ['usr_cust_07', '9876543216', 'Meera Iyer', '9, Defence Colony, Indiranagar, Bengaluru', 12.9795, 77.6440, 'Leave on verandah bench', 'usr_rider_1', 64000, 3, 18, 1, 'prod_a2_gir', 1, 'daily'],
      ['usr_cust_08', '9876543217', 'Siddharth Jain', '54, 1st Cross, Domlur Layout, Bengaluru', 12.9610, 77.6387, 'Leave at door, dog inside', 'usr_rider_1', 5000, 2, 6, 0, 'prod_cow_milk', 1, 'daily'],
      ['usr_cust_09', '9876543218', 'Lakshmi Narayanan', '77, 8th Main, Koramangala 1st Block, Bengaluru', 12.9279, 77.6309, 'Put inside blue crate', 'usr_rider_1', 91000, 11, 21, 4, 'prod_buffalo_milk', 1, 'daily'],
      ['usr_cust_10', '9876543219', 'Nikhil Verma', '19, Ejipura Main Rd, Koramangala, Bengaluru', 12.9420, 77.6220, 'Leave at door', 'usr_rider_1', 35000, 5, 5, 0, 'prod_cow_milk', 2, 'alternate'],
      // Rider 2 customers (HSR Layout & Jayanagar)
      ['usr_cust_11', '9876543220', 'Sneha Reddy', '204, Sector 2, HSR Layout, Bengaluru', 12.9116, 77.6474, 'Hang bag on main gate', 'usr_rider_2', 78000, 8, 15, 2, 'prod_cow_milk', 2, 'daily'],
      ['usr_cust_12', '9876543221', 'Amit Deshmukh', '15, 27th Main, HSR Layout Sector 1, Bengaluru', 12.9140, 77.6510, 'Leave near shoe rack', 'usr_rider_2', 11000, 4, 8, 1, 'prod_a2_gir', 1, 'daily'],
      ['usr_cust_13', '9876543222', 'Pooja Bhat', '63, 4th T Block, Jayanagar, Bengaluru', 12.9250, 77.5938, 'Ring bell softly', 'usr_rider_2', 56000, 6, 6, 0, 'prod_buffalo_milk', 1, 'daily'],
      ['usr_cust_14', '9876543223', 'Karthik Raj', '112, 9th Block, Jayanagar, Bengaluru', 12.9200, 77.5910, 'Leave at door', 'usr_rider_2', 140000, 14, 30, 3, 'prod_cow_milk', 2, 'daily'],
      ['usr_cust_15', '9876543224', 'Divya Krishnan', '8, Sector 3, HSR Layout, Bengaluru', 12.9082, 77.6410, 'Drop in steel milk box', 'usr_rider_2', 29000, 3, 9, 1, 'prod_cow_milk', 1, 'daily'],
      ['usr_cust_16', '9876543225', 'Rajesh Shetty', '45, 3rd Block, Jayanagar, Bengaluru', 12.9310, 77.5850, 'Hand to watchman', 'usr_rider_2', 82000, 7, 11, 2, 'prod_a2_gir', 1, 'daily'],
      ['usr_cust_17', '9876543226', 'Anjali Joshi', '301, Purva Vantage, HSR Layout, Bengaluru', 12.9165, 77.6380, 'Leave on hook outside flat 301', 'usr_rider_2', 6500, 1, 5, 0, 'prod_cow_milk', 1, 'daily'],
      ['usr_cust_18', '9876543227', 'Prashanth Murthy', '90, 5th Block, Jayanagar, Bengaluru', 12.9215, 77.5810, 'Leave at gate', 'usr_rider_2', 49000, 5, 12, 1, 'prod_buffalo_milk', 2, 'daily'],
      ['usr_cust_19', '9876543228', 'Neha Kapoor', '17, Sector 6, HSR Layout, Bengaluru', 12.9180, 77.6330, 'Do not ring bell, baby sleeping', 'usr_rider_2', 93000, 10, 10, 2, 'prod_cow_milk', 2, 'daily'],
      ['usr_cust_20', '9876543229', 'Sandeep Patil', '29, 7th Block, Jayanagar, Bengaluru', 12.9270, 77.5790, 'Leave at door', 'usr_rider_2', 41000, 4, 7, 0, 'prod_cow_milk', 1, 'weekdays'],
    ];

    const insertSub = db.prepare(`
      INSERT INTO subscriptions (
        id, user_id, product_id, quantity, frequency, weekdays_json,
        start_date, pause_start, pause_end, is_active, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, NULL, NULL, 1, ?, ?)
    `);

    const productPriceMap = Object.fromEntries(products.map((p) => [p[0], { name: p[1], unit: p[2], pricePaise: p[3] }]));
    const startHistoryDate = addDays(today, -14);

    for (const c of customerData) {
      const [id, phone, name, address, lat, lng, instr, riderId, bal, streak, longest, bottles, prodId, qty, freq] = c;
      insertUser.run(id, phone, name, 'consumer', address, lat, lng, instr, riderId, bal, streak, longest, bottles, nowStr);

      if (prodId) {
        const weekdaysJson = freq === 'weekdays' ? JSON.stringify([1, 2, 3, 4, 5]) : '[]';
        insertSub.run(`sub_${id}_1`, id, prodId, qty, freq, weekdaysJson, startHistoryDate, nowStr, nowStr);
      }
    }

    // Add a second subscription (Curd) for Demo Consumer 1 so her cart is rich
    insertSub.run('sub_usr_cust_01_2', 'usr_cust_01', 'prod_curd', 1, 'daily', '[]', startHistoryDate, nowStr, nowStr);

    // 4. Offers (3 server-side offers)
    const insertOffer = db.prepare(`
      INSERT INTO offers (
        id, code, title, description, type, value_paise, min_recharge_paise,
        duration_days, eligibility, start_date, end_date, usage_limit_per_user, is_active, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?)
    `);

    const offerStart = addDays(today, -30);
    const offerEnd = addDays(today, 90);

    insertOffer.run(
      'off_first7', 'FIRST7', 'First 7 Days Milk at ₹1',
      'New subscribers get their first 7 daily deliveries of 500 ml milk at just ₹1/day.',
      'first_n_days_at_price', 100, 0, 7, 'new_subscriber', offerStart, offerEnd, 7, nowStr,
    );
    insertOffer.run(
      'off_bonus100', 'BONUS100', '₹100 Bonus on ₹2,000 Recharge',
      'Recharge your prepaid wallet with ₹2,000 or more and receive ₹100 instant bonus credit.',
      'recharge_bonus', 10000, 200000, 0, 'all', offerStart, offerEnd, 2, nowStr,
    );
    insertOffer.run(
      'off_free2days', 'FREE2DAYS', '2 Free Days on 30-Day Prepaid',
      'Recharge ₹1,500+ towards a 30-day milk plan and get ₹120 credit (2 free days of Cow Milk).',
      'prepaid_free_days', 12000, 150000, 2, 'all', offerStart, offerEnd, 1, nowStr,
    );

    // 5. 7 days of delivery history (today - 7 .. today - 1) + wallet transactions
    const insertDelivery = db.prepare(`
      INSERT INTO deliveries (
        id, user_id, rider_id, delivery_date, stop_order, status, not_delivered_reason,
        total_paise, discount_paise, charged_paise, items_json, proof_type,
        proof_lat, proof_lng, proof_timestamp_ist, marked_at, synced_at, idempotency_key, bottles_collected
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `);

    const insertTx = db.prepare(`
      INSERT INTO wallet_transactions (
        id, user_id, type, amount_paise, balance_after_paise, description, reference_id, idempotency_key, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    `);

    // Seed initial wallet recharge for active consumers
    for (const c of customerData) {
      const [id, , , , , , , , bal, , , , prodId] = c;
      if (!prodId) continue;
      insertTx.run(
        `tx_init_${id}`, id, 'credit', 200000, bal + 70000,
        'Wallet recharge via Razorpay UPI (Seed)', `pay_seed_${id}`, `seed_credit_${id}`, addDays(today, -10) + ' 09:30:00 IST',
      );
      if (id === 'usr_cust_01') {
        insertTx.run(
          `tx_bonus_${id}`, id, 'offer_bonus', 10000, bal + 80000,
          'Offer BONUS100: ₹100 Bonus on ₹2,000 Recharge', 'off_bonus100', `seed_bonus_${id}`, addDays(today, -10) + ' 09:30:01 IST',
        );
        db.prepare(`
          INSERT INTO offer_redemptions (id, offer_id, user_id, discount_paise, reference_id, idempotency_key, created_at)
          VALUES (?, ?, ?, ?, ?, ?, ?)
        `).run('red_seed_1', 'off_bonus100', id, 10000, 'pay_seed_usr_cust_01', 'seed_red_1', addDays(today, -10) + ' 09:30:01 IST');
      }
    }

    // 7 days of historical deliveries
    for (let dayOffset = -7; dayOffset <= -1; dayOffset++) {
      const dateStr = addDays(today, dayOffset);
      let r1Stop = 1;
      let r2Stop = 1;

      for (const c of customerData) {
        const [id, , , , lat, lng, , riderId, bal, , , , prodId, qty] = c;
        if (!prodId) continue;

        const stopOrder = riderId === 'usr_rider_1' ? r1Stop++ : r2Stop++;
        const prod = productPriceMap[prodId];
        const items = [{ productId: prodId, name: prod.name, unit: prod.unit, quantity: qty, pricePaise: prod.pricePaise }];
        if (id === 'usr_cust_01') {
          items.push({ productId: 'prod_curd', name: 'Homestyle Set Curd', unit: '400 g', quantity: 1, pricePaise: 4500 });
        }
        const totalPaise = items.reduce((s, it) => s + it.pricePaise * it.quantity, 0);

        // Make history realistic: 1 skipped day for Priya 7 days ago (so her current streak is 6 days!)
        let status = 'delivered';
        let reason = null;
        if (id === 'usr_cust_01' && dayOffset === -7) {
          status = 'skipped';
        } else if (id === 'usr_cust_05' && dayOffset === -3) {
          status = 'not_delivered';
          reason = 'Gate locked';
        } else if (id === 'usr_cust_12' && dayOffset === -2) {
          status = 'skipped';
        }

        const chargedPaise = status === 'delivered' ? totalPaise : 0;
        const delId = `del_${dateStr}_${id}`;
        const ts = `${dateStr} 06:${String(10 + (stopOrder * 3) % 45).padStart(2, '0')}:00 IST`;

        insertDelivery.run(
          delId, id, riderId, dateStr, stopOrder, status, reason,
          totalPaise, 0, chargedPaise, JSON.stringify(items),
          status === 'delivered' ? 'gps' : null,
          status === 'delivered' ? lat : null,
          status === 'delivered' ? lng : null,
          status === 'delivered' ? ts : null,
          status !== 'pending' ? ts : null,
          status !== 'pending' ? ts : null,
          `seed_del_${delId}`,
          status === 'delivered' && prodId === 'prod_a2_gir' ? 1 : 0,
        );

        if (status === 'delivered') {
          insertTx.run(
            `tx_${delId}`, id, 'debit', -chargedPaise, bal,
            `Morning delivery (${dateStr}): ${items.map((i) => `${i.quantity}x ${i.name}`).join(', ')}`,
            delId, `seed_tx_${delId}`, ts,
          );
        }
      }
    }

    // 6. Seed Today's active route for both riders (mix of delivered & pending so dashboard looks alive)
    let todayR1 = 1;
    let todayR2 = 1;
    for (const c of customerData) {
      const [id, , , , lat, lng, , riderId, , , , , prodId, qty] = c;
      if (!prodId) continue;

      const stopOrder = riderId === 'usr_rider_1' ? todayR1++ : todayR2++;
      const prod = productPriceMap[prodId];
      const items = [{ productId: prodId, name: prod.name, unit: prod.unit, quantity: qty, pricePaise: prod.pricePaise }];
      if (id === 'usr_cust_01') {
        items.push({ productId: 'prod_curd', name: 'Homestyle Set Curd', unit: '400 g', quantity: 1, pricePaise: 4500 });
      }
      const totalPaise = items.reduce((s, it) => s + it.pricePaise * it.quantity, 0);

      // Leave first 2 stops already delivered on Rider 2, and keep Demo Consumer 1 & most stops pending for live testing!
      const isAlreadyDone = riderId === 'usr_rider_2' && stopOrder <= 2;
      const status = isAlreadyDone ? 'delivered' : 'pending';
      const delId = `del_${today}_${id}`;
      const ts = `${today} 05:${String(20 + stopOrder * 4).padStart(2, '0')}:00 IST`;

      insertDelivery.run(
        delId, id, riderId, today, stopOrder, status, null,
        totalPaise, 0, isAlreadyDone ? totalPaise : 0, JSON.stringify(items),
        isAlreadyDone ? 'gps' : null,
        isAlreadyDone ? lat : null,
        isAlreadyDone ? lng : null,
        isAlreadyDone ? ts : null,
        isAlreadyDone ? ts : null,
        isAlreadyDone ? ts : null,
        isAlreadyDone ? `seed_today_${delId}` : null,
        0,
      );
    }

    // 7. Seed one sample open complaint for Admin Queue
    db.prepare(`
      INSERT INTO complaints (id, user_id, delivery_id, category, description, status, refund_paise, created_at)
      VALUES (?, ?, ?, ?, ?, 'open', 0, ?)
    `).run(
      'cmp_seed_1', 'usr_cust_05', `del_${addDays(today, -1)}_usr_cust_05`,
      'leaked', 'One 500 ml Buffalo Milk pouch had a small pinhole leak in the morning bag.',
      `${addDays(today, -1)} 07:35:00 IST`,
    );

    return { seeded: true };
  });
}
