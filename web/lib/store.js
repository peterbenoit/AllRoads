import { promises as fs } from 'node:fs';
import path from 'node:path';
import { neon } from '@neondatabase/serverless';
import { del, get, put } from '@vercel/blob';

const local = () => process.env.STORAGE_BACKEND === 'local';
const root = path.join(process.cwd(), '.local-data');
const sql = () => {
  const databaseUrl = process.env.DATABASE_URL || process.env.ALL_ROADS_DATABASE_URL;
  if (!databaseUrl) throw new Error('DATABASE_URL or ALL_ROADS_DATABASE_URL is required.');
  return neon(databaseUrl);
};

async function readLocal(id) {
  try { return JSON.parse(await fs.readFile(path.join(root, `${id}.json`), 'utf8')); }
  catch (error) { if (error.code === 'ENOENT') return null; throw error; }
}

async function writeLocal(row) {
  await fs.mkdir(root, { recursive: true });
  await fs.writeFile(path.join(root, `${row.id}.json`), JSON.stringify(row));
}

export async function createTrip(row) {
  if (local()) return writeLocal({ ...row, photos: {} });
  const db = sql();
  await db`INSERT INTO shared_trips (id, slug, secret_hash, status, payload)
    VALUES (${row.id}, ${row.slug}, ${row.secretHash}, 'draft', ${JSON.stringify(row.payload)}::jsonb)`;
}

export async function tripById(id) {
  if (local()) return readLocal(id);
  const db = sql();
  const rows = await db`SELECT id, slug, secret_hash, status, payload FROM shared_trips WHERE id = ${id}`;
  return rows[0] ? { id: rows[0].id, slug: rows[0].slug, secretHash: rows[0].secret_hash, status: rows[0].status, payload: rows[0].payload } : null;
}

export async function tripBySlug(slug) {
  if (local()) {
    try {
      for (const name of await fs.readdir(root)) {
        if (!name.endsWith('.json')) continue;
        const row = await readLocal(name.slice(0, -5));
        if (row?.slug === slug) return row;
      }
    } catch (error) { if (error.code !== 'ENOENT') throw error; }
    return null;
  }
  const db = sql();
  const rows = await db`SELECT id, slug, secret_hash, status, payload FROM shared_trips WHERE slug = ${slug}`;
  return rows[0] ? { id: rows[0].id, slug: rows[0].slug, secretHash: rows[0].secret_hash, status: rows[0].status, payload: rows[0].payload } : null;
}

export async function savePhoto(tripId, photoId, bytes) {
  if (local()) {
    const row = await readLocal(tripId);
    if (!row) throw new Error('Trip missing.');
    await fs.mkdir(path.join(root, 'photos'), { recursive: true });
    await fs.writeFile(path.join(root, 'photos', `${tripId}-${photoId}.jpg`), bytes);
    row.photos[photoId] = `${tripId}-${photoId}.jpg`;
    return writeLocal(row);
  }
  const blob = await put(`trips/${tripId}/${photoId}.jpg`, bytes, { access: 'private', contentType: 'image/jpeg', addRandomSuffix: false, allowOverwrite: true });
  const db = sql();
  await db`INSERT INTO shared_photos (trip_id, id, storage_url) VALUES (${tripId}, ${photoId}, ${blob.url})
    ON CONFLICT (trip_id, id) DO UPDATE SET storage_url = EXCLUDED.storage_url`;
}

export async function photoIds(tripId) {
  if (local()) return Object.keys((await readLocal(tripId))?.photos ?? {});
  const db = sql();
  const rows = await db`SELECT id FROM shared_photos WHERE trip_id = ${tripId}`;
  return rows.map((row) => row.id);
}

export async function readPhoto(tripId, photoId) {
  if (local()) {
    try { return await fs.readFile(path.join(root, 'photos', `${tripId}-${photoId}.jpg`)); }
    catch (error) { if (error.code === 'ENOENT') return null; throw error; }
  }
  const db = sql();
  const rows = await db`SELECT storage_url FROM shared_photos WHERE trip_id = ${tripId} AND id = ${photoId}`;
  if (!rows[0]) return null;
  const blob = await get(rows[0].storage_url, { access: 'private' });
  if (!blob || blob.statusCode !== 200) return null;
  return blob.stream;
}

export async function setStatus(id, status) {
  if (local()) {
    const row = await readLocal(id);
    if (!row) return;
    row.status = status;
    return writeLocal(row);
  }
  const db = sql();
  await db`UPDATE shared_trips SET status = ${status} WHERE id = ${id}`;
}

export async function deletePhotos(id) {
  if (local()) {
    const row = await readLocal(id);
    for (const name of Object.values(row?.photos ?? {})) {
      await fs.rm(path.join(root, 'photos', name), { force: true });
    }
    if (row) { row.photos = {}; await writeLocal(row); }
    return;
  }
  const db = sql();
  const rows = await db`SELECT storage_url FROM shared_photos WHERE trip_id = ${id}`;
  if (rows.length) await del(rows.map((row) => row.storage_url));
  await db`DELETE FROM shared_photos WHERE trip_id = ${id}`;
}

export async function clearPayload(id) {
  if (local()) {
    const row = await readLocal(id);
    if (row) { row.payload = {}; await writeLocal(row); }
    return;
  }
  const db = sql();
  await db`UPDATE shared_trips SET payload = '{}'::jsonb WHERE id = ${id}`;
}
