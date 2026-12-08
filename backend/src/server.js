import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath, URL } from 'node:url';
import { HttpError, readJsonBody, sendJson, verifyToken } from './utils/http.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PUBLIC_DIR = path.resolve(__dirname, '..', 'public');

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
};

function tryServeStaticWeb(pathname, res) {
  if (!fs.existsSync(PUBLIC_DIR)) return false;
  const cleanPath = pathname === '/' ? '/index.html' : pathname;
  const safePath = path.normalize(cleanPath).replace(/^(\.\.[/\\])+/, '');
  let filePath = path.join(PUBLIC_DIR, safePath);
  if (!filePath.startsWith(PUBLIC_DIR)) return false;

  if (fs.existsSync(filePath) && fs.statSync(filePath).isDirectory()) {
    const dirIndex = path.join(filePath, 'index.html');
    if (fs.existsSync(dirIndex)) {
      filePath = dirIndex;
    }
  }

  if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
    // Fallback to admin panel if no root index.html exists
    const rootIndex = path.join(PUBLIC_DIR, 'index.html');
    const adminIndex = path.join(PUBLIC_DIR, 'admin', 'index.html');
    filePath = fs.existsSync(rootIndex) ? rootIndex : adminIndex;
    if (!fs.existsSync(filePath)) return false;
  }

  const ext = path.extname(filePath).toLowerCase();
  res.writeHead(200, { 'Content-Type': MIME_TYPES[ext] || 'application/octet-stream' });
  fs.createReadStream(filePath).pipe(res);
  return true;
}
import { registerAuthRoutes } from './routes/authRoutes.js';
import { registerConsumerRoutes } from './routes/consumerRoutes.js';
import { registerRiderRoutes } from './routes/riderRoutes.js';
import { registerAdminRoutes } from './routes/adminRoutes.js';
import { registerPaymentRoutes } from './routes/paymentRoutes.js';

function createRouter() {
  const routes = [];

  function add(method, pattern, handler) {
    const paramNames = [];
    const regexStr = pattern
      .split('/')
      .map((seg) => {
        if (seg.startsWith(':')) {
          paramNames.push(seg.slice(1));
          return '([^/]+)';
        }
        return seg.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      })
      .join('/');
    routes.push({
      method,
      regex: new RegExp(`^${regexStr}$`),
      paramNames,
      handler,
    });
  }

  return {
    get: (p, h) => add('GET', p, h),
    post: (p, h) => add('POST', p, h),
    put: (p, h) => add('PUT', p, h),
    patch: (p, h) => add('PATCH', p, h),
    delete: (p, h) => add('DELETE', p, h),
    match(method, pathname) {
      for (const r of routes) {
        if (r.method !== method) continue;
        const m = r.regex.exec(pathname);
        if (!m) continue;
        const params = {};
        r.paramNames.forEach((name, i) => {
          params[name] = decodeURIComponent(m[i + 1]);
        });
        return { handler: r.handler, params };
      }
      return null;
    },
  };
}

export function createAppServer(db, { getNowMs = () => Date.now() } = {}) {
  const router = createRouter();

  router.get('/health', () => ({
    status: 'ok',
    service: 'daily-dairy-backend',
    serverTimeMs: getNowMs(),
  }));

  registerAuthRoutes(router);
  registerConsumerRoutes(router);
  registerRiderRoutes(router);
  registerAdminRoutes(router);
  registerPaymentRoutes(router);

  return http.createServer(async (req, res) => {
    try {
      if (req.method === 'OPTIONS') {
        res.writeHead(204, {
          'Access-Control-Allow-Origin': '*',
          'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Razorpay-Signature',
          'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
        });
        res.end();
        return;
      }

      const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
      const matched = router.match(req.method, url.pathname);
      if (!matched) {
        if (req.method === 'GET' && !url.pathname.startsWith('/api/')) {
          if (tryServeStaticWeb(url.pathname, res)) return;
        }
        sendJson(res, 404, { error: { code: 'NOT_FOUND', message: `Route ${req.method} ${url.pathname} not found.` } });
        return;
      }

      const authHeader = req.headers.authorization || '';
      const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : null;
      const user = token ? verifyToken(token) : null;

      const query = Object.fromEntries(url.searchParams.entries());
      const { body, rawBody } = ['POST', 'PUT', 'PATCH'].includes(req.method)
        ? await readJsonBody(req)
        : { body: {}, rawBody: '' };

      const result = await matched.handler({
        db,
        req,
        res,
        user,
        params: matched.params,
        query,
        body,
        rawBody,
        nowMs: getNowMs(),
      });

      if (!res.writableEnded) {
        sendJson(res, 200, result);
      }
    } catch (err) {
      if (err instanceof HttpError) {
        sendJson(res, err.status, {
          error: { code: err.code, message: err.message, details: err.details },
        });
        return;
      }
      console.error('[server error]', err);
      sendJson(res, 500, {
        error: { code: 'INTERNAL_ERROR', message: err.message || 'Internal server error' },
      });
    }
  });
}
