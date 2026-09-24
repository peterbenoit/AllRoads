import { randomUUID } from 'node:crypto';
import { createTrip } from '@/lib/store';
import { authorizedPublisher, hashToken, randomToken } from '@/lib/security';
import { validateTrip } from '@/lib/validation';
import { errorResponse, json } from '@/lib/responses';

export const runtime = 'nodejs';

export async function POST(request) {
  if (!authorizedPublisher(request)) return errorResponse('Unauthorized.', 401);
  if (Number(request.headers.get('content-length')) > 4000000) return errorResponse('Trip is too large.', 413);
  let payload;
  try { payload = await request.json(); } catch { return errorResponse('Invalid JSON.', 400); }
  const invalid = validateTrip(payload);
  if (invalid) return errorResponse(invalid, 400);
  const id = randomUUID();
  const slug = randomToken();
  const secret = randomToken();
  await createTrip({ id, slug, secretHash: hashToken(secret), status: 'draft', payload });
  return json({ id, slug, secret, url: new URL(`/t/${slug}`, request.url).toString() }, 201);
}
