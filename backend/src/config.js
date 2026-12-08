import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, '..');

export const config = {
  port: Number(process.env.PORT || 4000),
  dbPath: process.env.DB_PATH || path.join(rootDir, 'data', 'daily_dairy.sqlite'),
  authSecret: process.env.AUTH_SECRET || 'daily-dairy-dev-secret-change-in-prod',
  mockOtp: process.env.MOCK_OTP || '123456',
  razorpayKeyId: process.env.RAZORPAY_KEY_ID || 'rzp_test_DailyDairyDemo01',
  razorpayKeySecret: process.env.RAZORPAY_KEY_SECRET || 'rzp_test_secret_DailyDairyDemoSecret01',
  razorpayWebhookSecret: process.env.RAZORPAY_WEBHOOK_SECRET || 'rzp_test_webhook_secret_01',
};
