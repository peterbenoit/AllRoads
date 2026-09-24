import { clearPayload, deletePhotos, photoIds, setStatus, tripById } from '@/lib/store';
import { hashToken, safeEqual } from '@/lib/security';
import { errorResponse, json } from '@/lib/responses';

export const runtime = 'nodejs';

async function authorized(request, id) {
  const trip = await tripById(id);
  const secret = request.headers.get('x-trip-secret');
  return trip && secret && safeEqual(hashToken(secret), trip.secretHash) ? trip : null;
}

export async function PATCH(request, { params }) {
  const { id } = await params;
  const trip = await authorized(request, id);
  if (!trip || trip.status !== 'draft') return errorResponse('Trip unavailable.', 404);
  const expected = new Set(trip.payload.photos.map((photo) => photo.id));
  const uploaded = await photoIds(id);
  if (expected.size !== uploaded.length || uploaded.some((photoId) => !expected.has(photoId))) return errorResponse('Upload every selected photo first.', 409);
  await setStatus(id, 'published');
  return json({ url: new URL(`/t/${trip.slug}`, request.url).toString() });
}

export async function DELETE(request, { params }) {
  const { id } = await params;
  const trip = await authorized(request, id);
  if (!trip) return errorResponse('Trip unavailable.', 404);
  await setStatus(id, 'revoked');
  await deletePhotos(id);
  await clearPayload(id);
  return json({ revoked: true });
}
