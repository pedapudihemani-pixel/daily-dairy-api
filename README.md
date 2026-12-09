# Daily Dairy — Morning Milk Subscription Platform

A full-stack **Flutter (Android / iOS / Web)** + **Node.js 24 & SQLite** application built for a daily morning dairy delivery business (5:00–7:00 AM IST) serving **Consumers**, **Riders**, and **Operations Admins** from a single shared backend.

---

## Test Logins (Mock OTP: `123456`)

Use **Razorpay Test Mode** Indian domestic test card (`4012 0010 3714 1112`) or Test UPI (`success@razorpay`) for wallet recharges.

| Role | Account state | Login (phone or email) | Password or OTP |
| :--- | :--- | :--- | :--- |
| **Consumer** | Active subscription, ₹850 wallet balance, 6-day running streak, 7 days of history | `9876543210` | `123456` |
| **Consumer** | New account with no subscription (eligible for `FIRST7` ₹1 milk offer) | `9876543211` | `123456` |
| **Rider** | Ravi Kumar — Indiranagar/Koramangala route assigned for today | `9000000001` | `123456` |
| **Admin** | Full operations access (Status, Demand, Products, Ops, Offers & Settings) | `9999999999` | `123456` |

*(Additional seeded Rider: `9000000002` Suresh Gowda — HSR/Jayanagar route, OTP `123456`.)*

---

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────┐
│               Flutter App (Consumer + Rider + Admin)                 │
│  lib/core/     -> ApiClient (clock-offset sync), OfflineQueueStorage │
│  lib/widgets/  -> Reusable UI kit (AppCard, StatusBadge, MetricTile, │
│                   InfoBanner, QuantityStepper, PrimaryButton)        │
│  lib/features/ -> Consumer (Light), Rider (Dark 5AM UI), Admin (Web) │
└───────────────────────────────┬──────────────────────────────────────┘
                                │ HTTPS / REST JSON
┌───────────────────────────────▼──────────────────────────────────────┐
│          Shared Backend (Node.js 24 + Built-in SQLite WAL)           │
│  backend/src/utils/ist.js     -> Pure IST (UTC+5:30) cutoff/lockout  │
│  backend/src/services/        -> Single-source-of-truth Demand,      │
│                                  Idempotent Wallet & Razorpay HMAC,  │
│                                  Server-side Offers, Streaks, Sync   │
└──────────────────────────────────────────────────────────────────────┘
```

### Key Technical Guarantees
1. **One Source of Truth**: `demandService.computePlannedStopsForDate()` dynamically combines active subscriptions, per-date overrides (`skip` / `quantity`), and one-time add-ons. When a consumer skips tomorrow before 8:00 PM IST, the stop immediately drops off the rider's tomorrow route **and** decreases the admin's procurement demand sheet.
2. **Strict IST Enforcement**: All dates, the configurable 8:00 PM cutoff, and the configurable 7:00 AM rider lockout are computed on the server in `Asia/Kolkata (UTC+05:30)`, independent of host or device timezone.
3. **Safe Wallet & Idempotency**: Every wallet debit, credit, offer bonus, and milestone reward runs inside a SQLite `BEGIN IMMEDIATE` transaction with a `UNIQUE idempotency_key`. Double-tapping Delivered, replaying an offline sync batch, or receiving duplicate Razorpay callbacks/webhooks can never charge or credit twice.
4. **Razorpay Test Mode Security**: Orders are created on the backend (`POST /api/payments/razorpay/order`), and signatures are verified via HMAC-SHA256 on the server (`/verify` and `/webhook`). `RAZORPAY_KEY_SECRET` never leaves the backend.
5. **Offline-First Rider Sync**: Rider actions taken without connectivity are cached in `SharedPreferences` (`OfflineQueueStorage`) with unique `idempotencyKey`s and synced via `POST /api/rider/sync`.
6. **Vacation Pause & Streak Rule**: Planned vacation pauses **freeze** (preserve) the consumer's delivery streak instead of resetting it. Only an unplanned payment failure resets the streak. This incentivizes customers to communicate travel plans before cutoff, directly reducing milk spoilage.

---

## Setup & Running Locally

### 1. Start the Shared Backend (Zero external npm install required — Node 24 built-ins!)
```bash
cd backend
cp .env.example .env
npm start
# API runs on http://localhost:4000 and auto-seeds 8 products, 20 customers, 2 riders, 1 admin & 7 days history
```

### 2. Run Backend Unit Tests (Cutoff, Lockout, Wallet Idempotency, Offers)
```bash
cd backend
npm test
```

### 3. Run the Flutter App (Android / Web / Desktop)
```bash
flutter pub get
flutter test
# Run on Android emulator (auto-points to http://10.0.2.2:4000) or Web (http://localhost:4000)
flutter run -d chrome
# Or build release Android APK pointing to your hosted backend:
flutter build apk --release --dart-define=API_BASE_URL=https://your-hosted-api.onrender.com
```

### 4. Hosting the Backend + Web Admin Panel (Render / Railway / Docker)
`backend/render.yaml` and `backend/Dockerfile` are included. Deploying `backend/` to Render Free Tier automatically serves:
- **REST API**: `https://<your-service>.onrender.com/api/*`
- **Dedicated Web Admin Panel URL**: `https://<your-service>.onrender.com/admin` (also available locally at `http://localhost:4000/admin`)

Set `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, and `RAZORPAY_WEBHOOK_SECRET` in your host's environment variables.

---

## Answers to Business Questions

### 1. A customer taps "skip tomorrow" at 8:05 PM, 5 minutes after cutoff. What should the app do, and why?
The app must **not** skip tomorrow—procurement orders to farmers and midnight bottling/packing quantities are already locked at 8:00 PM IST. Instead, the server automatically applies the skip to the **day after tomorrow**, and the app displays an explicit, calm banner explaining: *"It is past the 8:00 PM IST cutoff—tomorrow's delivery is already packed. Your skip has been applied to [day after tomorrow]."* Allowing silent overrides after cutoff causes stranded perishable inventory and erodes unit economics, while silently failing frustrates customers. Clear communication builds trust and trains customers to update before 8:00 PM.

### 2. A rider marks a stop Not delivered. What should happen to the customer's wallet, the unsold milk, and the customer's notifications?
- **Wallet**: **Zero deduction** (`charged_paise = 0`). Never charge for an undelivered order, and preserve the customer's trust.
- **Unsold milk**: Logged as **hub return inventory** tied to the rider's shift reconciliation. Cold-chain intact pouches returned before 7:30 AM can be redirected to same-day institutional/café buyers, staff sales, or converted into paneer/curd/ghee rather than discarded.
- **Notifications**: Immediately send a push/WhatsApp/SMS notification with the exact reason (e.g., *"Gate locked at 6:12 AM"*), confirmation that **₹0 was charged**, and a one-tap link to update delivery instructions (e.g., *"Leave with watchman"*) so tomorrow succeeds.

### 3. A rider marks a stop Delivered while offline at 6:55 AM, and the phone syncs at 7:20 AM, after the lockout. How does your system decide whether to accept it, without trusting the phone's clock blindly?
We combine four server-side signals instead of trusting the raw phone clock:
1. **Session Clock Offset**: At shift login and every API response, the server sends `X-Server-Time-Ms`; the app records `clockOffset = serverTime - deviceTime`. If a rider rolls back the phone clock by an hour, the offset exposes the tamper.
2. **Bounded Offline Grace Window**: Offline deliveries captured before 7:00 AM (after offset correction) are accepted only if synced within a configurable grace window (default **30 minutes**, up to 7:30 AM IST).
3. **Proof of Delivery**: Must include GPS coordinates (near the customer's lat/lng) or a photo captured at the stop.
4. **Idempotency**: Each offline action carries a unique `idempotencyKey` so retries never double-charge. Actions failing these checks are rejected (`LOCKOUT_ACTIVE`) and flagged for ops review.

### 4. Beyond adding up subscriptions, how would you estimate tomorrow's demand more accurately?
Pure subscription sums miss volatile demand shifts. I would layer a lightweight forecasting adjustment on top of locked subscriptions:
- **Day-of-week & Weather seasonality**: Weekends see higher paneer/curd add-ons; hot summers spike buttermilk/curd while heavy Bengaluru rains suppress one-time add-ons.
- **New sign-up velocity**: Track active onboarding funnel (users who signed up today and are likely to start tomorrow before 8:00 PM) and keep a small dynamic buffer (2–4%) on core SKUs (500 ml Cow Milk).
- **Vacations & Long Weekends**: Flag Bengaluru school holidays and long weekends (e.g., Ugadi, Diwali, Independence Day)—historical skip rates jump 15–25% during outstation travel weekends, while festivals spike ghee, paneer, and full-cream milk demand.

### 5. Milk spoils within hours. Which feature in your app does most to reduce wastage?
The **8:00 PM IST nightly cutoff paired with one-tap "Skip Tomorrow" / Vacation Pause (with streak freeze)** reduces wastage most. Because skipping before 8:00 PM immediately updates the Admin Procurement & Packing Sheet—and because freezing the delivery streak removes the psychological penalty of pausing for travel—customers proactively tell us when they don't need milk *before* we procure and bottle it. Every proactive skip prevents an uncollected pouch sitting in the morning sun or returning unsold to the hub.

### 6. Which single metric would you put at the top of the admin home screen, and why?
**On-Time Delivery Completion Rate (%) before the 7:00 AM IST Lockout** (shown alongside Pending Stops). In a morning milk subscription business, 7:00 AM is a hard trust contract—families need milk for morning tea, coffee, and school tiffins. Revenue and retention are lagging indicators of this single operational promise. Watching live completion % across routes lets the ops admin spot a stalled rider at 6:15 AM and dispatch a backup runner *before* the 7:00 AM lockout hits.

### 7. Which offer or game mechanic in your app will do most to keep customers subscribed, and how do you stop people abusing it?
The **Prepaid Recharge Bonus (`BONUS100` on ₹2,000+ recharge) combined with Delivery Streak Milestones (7/30/90 days)** drives the highest retention. Larger prepaid balances eliminate low-balance payment failures (the #1 silent churn driver), while streaks create a habit loop.
**Anti-abuse controls**:
- All eligibility, usage limits, and reward calculations run **exclusively on the server** (`offer_redemptions` + unique `(user_id, milestone_days)` constraints).
- For acquisition offers (`FIRST7` ₹1 milk), enforce **one redemption per verified phone number + normalized delivery address + device fingerprint**, and cap trial quantity to 1 unit/day so multi-account farming at the same flat is blocked.

### 8. What did you cut, and what would you build next with one more week?
**Intentionally cut for a rock-solid core**:
- Real SMS OTP gateway (replaced with documented mock OTP `123456`).
- Real push notifications (FCM) and native camera/GPS hardware plugins (replaced with clean GPS/photo proof payloads so the app runs seamlessly across Android, Web, and emulators).
- Referral codes, Silver/Gold loyalty tiers, and recharge scratch cards.

**With one more week, I would build**:
1. **FCM / WhatsApp delivery notifications** triggered on rider mark-delivered and low-balance warnings.
2. **Real camera + Geolocator geofencing** on the Rider app (flagging proofs >150 m from the customer pin).
3. **Automated 7:00 AM cron job & hub return reconciliation** for unsold pouches and empty glass bottle tracking.
4. **Live Razorpay Web Checkout SDK** integration for native UPI intent apps alongside the verified backend webhook.

---

## AI Tools Disclosure
AI coding assistance (Antigravity) was used to scaffold the boilerplate REST routes, SQLite schema, Flutter widget templates, and unit tests. All business rules (IST cutoff/lockout math, single-source-of-truth demand engine, idempotent wallet transactions, offline sync clock-offset checks, and Razorpay HMAC verification) were reviewed, verified with automated tests, and structured for live modification.
