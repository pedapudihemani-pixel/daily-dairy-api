import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { formatIstDateTime } from '../utils/ist.js';
import { generateId } from '../utils/http.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const defaultCredPath = path.resolve(__dirname, '..', '..', 'firebase-service-account.json');

let cachedCreds = null;
let cachedAccessToken = null;
let tokenExpiresAtMs = 0;

function loadServiceAccount() {
  if (cachedCreds) return cachedCreds;
  try {
    if (process.env.FIREBASE_SERVICE_ACCOUNT_JSON) {
      cachedCreds = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_JSON);
      return cachedCreds;
    }
    if (fs.existsSync(defaultCredPath)) {
      cachedCreds = JSON.parse(fs.readFileSync(defaultCredPath, 'utf8'));
      return cachedCreds;
    }
  } catch (err) {
    console.warn('[push] Failed to load Firebase service account:', err.message);
  }
  return null;
}

async function getGoogleAccessToken(creds) {
  if (cachedAccessToken && Date.now() < tokenExpiresAtMs - 60_000) {
    return cachedAccessToken;
  }

  const nowSec = Math.floor(Date.now() / 1000);
  const header = Buffer.from(JSON.stringify({ alg: 'RS256', typ: 'JWT' })).toString('base64url');
  const claim = Buffer.from(
    JSON.stringify({
      iss: creds.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: creds.token_uri || 'https://oauth2.googleapis.com/token',
      iat: nowSec,
      exp: nowSec + 3600,
    }),
  ).toString('base64url');

  const signer = crypto.createSign('RSA-SHA256');
  signer.update(`${header}.${claim}`);
  const signature = signer.sign(creds.private_key, 'base64url');
  const assertion = `${header}.${claim}.${signature}`;

  const resp = await fetch(creds.token_uri || 'https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });

  if (!resp.ok) {
    const txt = await resp.text();
    throw new Error(`OAuth token exchange failed (${resp.status}): ${txt}`);
  }

  const data = await resp.json();
  cachedAccessToken = data.access_token;
  tokenExpiresAtMs = Date.now() + (data.expires_in || 3600) * 1000;
  return cachedAccessToken;
}

/**
 * Persist notification in SQLite and fire an async FCM HTTP v1 push if the user has a registered device token.
 * Safe to call inside or right after DB mutations; never throws into core business flows.
 */
export function notifyUser(db, { userId, title, body, type = 'general', data = {}, nowMs = Date.now() }) {
  try {
    const id = generateId('ntf');
    db.prepare(`
      INSERT INTO notifications (id, user_id, title, body, type, is_read, created_at)
      VALUES (?, ?, ?, ?, ?, 0, ?)
    `).run(id, userId, title, body, type, formatIstDateTime(nowMs));

    const user = db.prepare('SELECT fcm_token FROM users WHERE id = ?').get(userId);
    const fcmToken = user?.fcm_token?.trim();
    if (!fcmToken) return { saved: true, pushed: false };

    // Fire-and-forget FCM HTTP v1 delivery
    sendFcmV1({ token: fcmToken, title, body, data: { type, ...data } }).catch((err) => {
      console.warn(`[push] FCM send failed for ${userId}:`, err.message);
    });

    return { saved: true, pushed: true };
  } catch (err) {
    console.warn('[push] notifyUser error:', err.message);
    return { saved: false, pushed: false };
  }
}

export async function sendFcmV1({ token, title, body, data = {} }) {
  const creds = loadServiceAccount();
  if (!creds) return { ok: false, reason: 'no_credentials' };

  const accessToken = await getGoogleAccessToken(creds);
  const url = `https://fcm.googleapis.com/v1/projects/${creds.project_id}/messages:send`;

  const stringData = Object.fromEntries(
    Object.entries(data).map(([k, v]) => [k, String(v ?? '')]),
  );

  const resp = await fetch(url, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${accessToken}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      message: {
        token,
        notification: { title, body },
        data: stringData,
        android: {
          priority: 'high',
          notification: {
            channel_id: 'daily_dairy_updates',
            color: '#0F3D2E',
          },
        },
      },
    }),
  });

  if (!resp.ok) {
    const txt = await resp.text();
    throw new Error(`FCM v1 error (${resp.status}): ${txt}`);
  }

  return { ok: true, response: await resp.json() };
}
