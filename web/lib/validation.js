const text = (value, limit) => typeof value === 'string' && value.length <= limit;
const coordinate = (value, max) => typeof value === 'number' && Number.isFinite(value) && Math.abs(value) <= max;

export function validateTrip(value) {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return 'Invalid trip.';
  if (!text(value.title, 160) || !text(value.notes, 10000)) return 'Title or notes are too long.';
  if (!Number.isFinite(Date.parse(value.startedAt)) || !Number.isFinite(Date.parse(value.endedAt))) return 'Invalid date.';
  if (Date.parse(value.endedAt) < Date.parse(value.startedAt)) return 'Trip ends before it starts.';
  if (!Number.isFinite(value.distanceMeters) || value.distanceMeters < 0 || value.distanceMeters > 50000000) return 'Invalid distance.';
  if (!Number.isFinite(value.activeDuration) || value.activeDuration < 0 || value.activeDuration > 31536000) return 'Invalid duration.';
  if (!Array.isArray(value.segments) || value.segments.length > 100 || !Array.isArray(value.photos) || value.photos.length > 40) return 'Too many segments or photos.';
  let pointCount = 0;
  for (const segment of value.segments) {
    if (!Array.isArray(segment) || segment.length > 30000) return 'Invalid route segment.';
    pointCount += segment.length;
    for (const point of segment) {
      if (!coordinate(point.latitude, 90) || !coordinate(point.longitude, 180)) return 'Invalid route point.';
    }
  }
  if (pointCount > 30000) return 'Route is too large.';
  const ids = new Set();
  for (const photo of value.photos) {
    if (!photo || !/^[0-9a-fA-F-]{36}$/.test(photo.id) || ids.has(photo.id)) return 'Invalid photo ID.';
    ids.add(photo.id);
    if (!text(photo.title, 160) || !text(photo.caption, 2000) || !Number.isFinite(Date.parse(photo.capturedAt))) return 'Invalid photo details.';
    if (photo.latitude != null && !coordinate(photo.latitude, 90)) return 'Invalid photo latitude.';
    if (photo.longitude != null && !coordinate(photo.longitude, 180)) return 'Invalid photo longitude.';
  }
  return null;
}
