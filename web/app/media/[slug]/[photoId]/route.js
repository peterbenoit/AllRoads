import { photoIds, readPhoto, tripBySlug } from '@/lib/store';

export const runtime = 'nodejs';

export async function GET(_request, { params }) {
  const { slug, photoId } = await params;
  const trip = await tripBySlug(slug);
  if (!trip || trip.status !== 'published' || !trip.payload.photos.some((photo) => photo.id === photoId)) return new Response(null, { status: 404 });
  if (!(await photoIds(trip.id)).includes(photoId)) return new Response(null, { status: 404 });
  const bytes = await readPhoto(trip.id, photoId);
  if (!bytes) return new Response(null, { status: 404 });
  return new Response(bytes, { headers: { 'Content-Type': 'image/jpeg', 'Cache-Control': 'private, no-store', 'X-Content-Type-Options': 'nosniff' } });
}
