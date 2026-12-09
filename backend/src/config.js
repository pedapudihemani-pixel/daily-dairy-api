import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, '..');

// Automatically load backend/.env when running the server (skipped during isolated unit tests)
const envPath = path.join(rootDir, '.env');
if (!process.env.NODE_TEST_CONTEXT && fs.existsSync(envPath) && typeof process.loadEnvFile === 'function') {
  process.loadEnvFile(envPath);
}

const rawDbPath = process.env.DB_PATH || path.join(rootDir, 'data', 'daily_dairy.sqlite');

export const config = {
  port: Number(process.env.PORT || 4000),
  dbPath: rawDbPath === ':memory:' || path.isAbsolute(rawDbPath)
    ? rawDbPath
    : path.resolve(rootDir, rawDbPath),
  authSecret: process.env.AUTH_SECRET || 'daily-dairy-dev-secret-change-in-prod',
  mockOtp: process.env.MOCK_OTP || '123456',
  razorpayKeyId: process.env.RAZORPAY_KEY_ID || 'rzp_test_DailyDairyDemo01',
  razorpayKeySecret: process.env.RAZORPAY_KEY_SECRET || 'rzp_test_secret_DailyDairyDemoSecret01',
  razorpayWebhookSecret: process.env.RAZORPAY_WEBHOOK_SECRET || 'rzp_test_webhook_secret_01',
};
