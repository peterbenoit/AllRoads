import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';

const base = process.env.TEST_BASE_URL ?? 'http://127.0.0.1:3211';
const key = process.env.TEST_PUBLISH_KEY ?? 'testing-publish-key-0123456789abcdef';
const imagePath = process.env.TEST_JPEG ?? '/private/tmp/allroads-test.jpg';
const photoId = randomUUID();
const payload = {
  title: 'Blue Ridge afternoon', notes: 'A quiet road through the hills.',
  startedAt: '2026-09-24T13:00:00Z', endedAt: '2026-09-24T14:20:00Z',
  distanceMeters: 42600, activeDuration: 4200,
  segments: [[{ latitude: 37.5, longitude: -79.2 }, { latitude: 37.6, longitude: -79.1 }]],
  photos: [{ id: photoId, title: 'The overlook', caption: 'Clear sky', capturedAt: '2026-09-24T13:40:00Z', latitude: 37.55, longitude: -79.15 }],
};

const unauthorized = await fetch(`${base}/api/trips`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(payload) });
assert.equal(unauthorized.status, 401);

const created = await fetch(`${base}/api/trips`, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${key}` }, body: JSON.stringify(payload) });
assert.equal(created.status, 201, created.status === 201 ? undefined : await created.text());
const { id, url, secret } = await created.json();
assert.equal((await fetch(url)).status, 404, 'Draft must be invisible.');

const photo = await readFile(imagePath);
const uploaded = await fetch(`${base}/api/trips/${id}/photos/${photoId}`, { method: 'PUT', headers: { 'Content-Type': 'image/jpeg', 'x-trip-secret': secret }, body: photo });
assert.equal(uploaded.status, 200, uploaded.status === 200 ? undefined : await uploaded.text());
const final = await fetch(`${base}/api/trips/${id}`, { method: 'PATCH', headers: { 'x-trip-secret': secret } });
assert.equal(final.status, 200, final.status === 200 ? undefined : await final.text());

const page = await fetch(url);
assert.equal(page.status, 200);
const html = await page.text();
assert.match(html, /Blue Ridge afternoon/);
assert.match(html, /A quiet road through the hills/);
const slug = new URL(url).pathname.split('/').at(-1);
const media = await fetch(`${base}/media/${slug}/${photoId}`);
assert.equal(media.status, 200);
assert.equal(media.headers.get('content-type'), 'image/jpeg');
assert.ok((await media.arrayBuffer()).byteLength > 1000);

const wrongSecret = await fetch(`${base}/api/trips/${id}`, { method: 'DELETE', headers: { 'x-trip-secret': 'wrong' } });
assert.equal(wrongSecret.status, 404);
const revoked = await fetch(`${base}/api/trips/${id}`, { method: 'DELETE', headers: { 'x-trip-secret': secret } });
assert.equal(revoked.status, 200, revoked.status === 200 ? undefined : await revoked.text());
assert.equal((await fetch(url)).status, 404, 'Revoked trip must be invisible.');
assert.equal((await fetch(`${base}/media/${slug}/${photoId}`)).status, 404, 'Revoked image must be inaccessible.');
console.log('publish → hidden draft → photo → visible page → revoke: passed');
