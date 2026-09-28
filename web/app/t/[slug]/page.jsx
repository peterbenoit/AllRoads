import { notFound } from 'next/navigation';
import { tripBySlug } from '@/lib/store';

export const dynamic = 'force-dynamic';

function RouteIllustration({ trip }) {
  const segments = trip.payload.segments.filter((segment) => segment.length > 1);
  const all = segments.flat();
  if (!all.length) return <div className="empty-route">Route unavailable</div>;
  const lats = all.map((point) => point.latitude);
  const lngs = all.map((point) => point.longitude);
  const minLat = Math.min(...lats), maxLat = Math.max(...lats), minLng = Math.min(...lngs), maxLng = Math.max(...lngs);
  const span = Math.max(maxLat - minLat, maxLng - minLng, 0.005);
  const project = (point) => [50 + ((point.longitude - (minLng + maxLng) / 2) / span) * 85, 50 - ((point.latitude - (minLat + maxLat) / 2) / span) * 85];
  const paths = segments.map((segment) => segment.map((point, index) => `${index ? 'L' : 'M'}${project(point).join(',')}`).join(' '));
  const start = project(all[0]), end = project(all.at(-1));
  return <svg className="route-art" viewBox="0 0 100 100" role="img" aria-label="Schematic route showing the shape of the drive and photo locations. This is not a street map."><defs><pattern id="grid" width="10" height="10" patternUnits="userSpaceOnUse"><path d="M 10 0 L 0 0 0 10" fill="none" stroke="#b6c0af" strokeWidth=".16"/></pattern></defs><rect width="100" height="100" fill="#dce4d7"/><rect width="100" height="100" fill="url(#grid)"/><g fill="none" strokeLinecap="round" strokeLinejoin="round">{paths.map((path, index) => <g key={index}><path d={path} stroke="#f9fbf3" strokeWidth="2.4"/><path d={path} stroke="#1c5543" strokeWidth="1.25"/></g>)}</g>{trip.payload.photos.filter((photo) => photo.latitude != null && photo.longitude != null).map((photo) => { const point = project(photo); return <circle key={photo.id} cx={point[0]} cy={point[1]} r="1.6" fill="#dc9b65" stroke="#fff" strokeWidth=".5"/>; })}<circle cx={start[0]} cy={start[1]} r="1.9" fill="#f9fbf3" stroke="#1c5543" strokeWidth=".7"/><circle cx={end[0]} cy={end[1]} r="2.5" fill="#db854d" stroke="#fff" strokeWidth=".8"/></svg>;
}

export default async function TripPage({ params }) {
  const { slug } = await params;
  const trip = await tripBySlug(slug);
  if (!trip || trip.status !== 'published') notFound();
  const data = trip.payload;
  const date = new Date(data.startedAt);
  const distance = (data.distanceMeters / 1609.344).toLocaleString('en-US', { maximumFractionDigits: 1 });
  const hours = Math.floor(data.activeDuration / 3600);
  const minutes = Math.round((data.activeDuration % 3600) / 60);
  return <main className="trip-page"><header className="topbar"><div className="brand"><span className="brand-mark">W</span> Went This Way</div><span className="topbar-note">A drive shared with you</span></header><article><section className="hero"><p className="eyebrow">DRIVE JOURNAL <span>✦</span> {date.toLocaleDateString('en-US', { month: 'long', day: 'numeric', year: 'numeric' }).toUpperCase()}</p><h1>{data.title || 'A drive worth remembering'}</h1><div className="stats"><div><strong>{distance}</strong><span>miles driven</span></div><div><strong>{hours ? `${hours}h ` : ''}{minutes}m</strong><span>behind the wheel</span></div><div><strong>{data.photos.length}</strong><span>{data.photos.length === 1 ? 'photo' : 'photos'} captured</span></div></div></section><section className="map-panel"><RouteIllustration trip={trip}/><span className="map-label">THE ROUTE · SCHEMATIC VIEW</span></section>{data.notes && <section className="story"><p className="eyebrow">THE STORY</p><p>{data.notes}</p></section>}{data.photos.length > 0 && <section className="photos"><div className="section-heading"><p className="eyebrow">MOMENTS ALONG THE WAY</p><h2>From the road</h2></div><div className="photo-grid">{data.photos.map((photo, index) => <figure key={photo.id}><img src={`/media/${slug}/${photo.id}`} alt={photo.title || `Drive photo ${index + 1}`}/>{(photo.title || photo.caption) && <figcaption><strong>{photo.title}</strong>{photo.caption && <span>{photo.caption}</span>}</figcaption>}</figure>)}</div></section>}</article><footer>Shared from Went This Way · A private driving journal · Made by <a href="https://peterbenoit.com">Peter Benoit</a></footer></main>;
}
