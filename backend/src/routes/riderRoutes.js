import { HttpError } from '../utils/http.js';
import {
  getRiderRoute,
  markDeliveryStop,
  syncOfflineRiderActions,
} from '../services/deliveryService.js';

function requireRider(user) {
  if (!user) throw new HttpError(401, 'UNAUTHORIZED', 'Please sign in first.');
  if (user.role !== 'rider' && user.role !== 'admin') {
    throw new HttpError(403, 'FORBIDDEN', 'Rider access required.');
  }
}

export function registerRiderRoutes(router) {
  // Get today's (or specified date's) ordered route + hub load summary
  router.get('/api/rider/route', ({ db, user, query, nowMs }) => {
    requireRider(user);
    const riderId = user.role === 'admin' && query.riderId ? query.riderId : user.sub;
    return getRiderRoute(db, {
      riderId,
      targetDate: query.date || null,
      nowMs,
    });
  });

  // Mark a single stop Delivered or Not Delivered (online)
  router.post('/api/rider/deliveries/:id/mark', ({ db, user, params, body, nowMs }) => {
    requireRider(user);
    const riderId = user.role === 'admin' ? null : user.sub;
    return markDeliveryStop(db, {
      deliveryId: params.id,
      riderId,
      status: body.status,
      notDeliveredReason: body.notDeliveredReason || null,
      proofType: body.proofType || 'gps',
      proofLat: body.proofLat ?? null,
      proofLng: body.proofLng ?? null,
      proofPhotoBase64: body.proofPhotoBase64 || null,
      bottlesCollected: Number(body.bottlesCollected || 0),
      cashCollectedPaise: Number(body.cashCollectedPaise || 0),
      idempotencyKey: body.idempotencyKey || null,
      isOfflineSync: Boolean(body.isOfflineSync),
      clientTimestampMs: body.clientTimestampMs ?? null,
      clientClockOffsetMs: Number(body.clientClockOffsetMs || 0),
      nowMs,
    });
  });

  // Batch sync offline-queued rider actions without duplicates
  router.post('/api/rider/sync', ({ db, user, body, nowMs }) => {
    requireRider(user);
    const riderId = user.role === 'admin' ? null : user.sub;
    const actions = Array.isArray(body.actions) ? body.actions : [];
    return syncOfflineRiderActions(db, { riderId, actions, nowMs });
  });

  // Reorder stops on rider's route
  router.put('/api/rider/route/reorder', ({ db, user, body }) => {
    requireRider(user);
    const orderedIds = Array.isArray(body.deliveryIds) ? body.deliveryIds : [];
    const stmt = db.prepare('UPDATE deliveries SET stop_order = ? WHERE id = ? AND rider_id = ?');
    orderedIds.forEach((id, idx) => {
      stmt.run(idx + 1, id, user.sub);
    });
    return { ok: true, count: orderedIds.length };
  });
}
