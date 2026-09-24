import { hashToken, safeEqual } from '@/lib/security';
import { savePhoto, tripById } from '@/lib/store';
import { errorResponse, json } from '@/lib/responses';

export const runtime = 'nodejs';

export async function PUT(request, { params }) {
  const { id, photoId } = await params;
  const trip = await tripById(id);
  const secret = request.headers.get('x-trip-secret');
  if (!trip || trip.status !== 'draft' || !secret || !safeEqual(hashToken(secret), trip.secretHash)) return errorResponse('Trip unavailable.', 404);
  if (!trip.payload.photos.some((photo) => photo.id === photoId)) return errorResponse('Photo not in trip.', 400);
  if (request.headers.get('content-type') !== 'image/jpeg') return errorResponse('JPEG required.', 415);
  if (Number(request.headers.get('content-length')) > 3000000) return errorResponse('Photo is too large.', 413);
  const bytes = Buffer.from(await request.arrayBuffer());
  if (bytes.length > 3000000 || bytes.length < 4 || bytes[0] !== 0xff || bytes[1] !== 0xd8 || bytes.at(-2) !== 0xff || bytes.at(-1) !== 0xd9) return errorResponse('Invalid JPEG.', 400);
  await savePhoto(id, photoId, bytes);
  return json({ uploaded: true });
}
