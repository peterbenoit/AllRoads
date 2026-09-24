import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';

export const randomToken = () => randomBytes(32).toString('base64url');
export const hashToken = (token) => createHash('sha256').update(token).digest('hex');

export function safeEqual(left, right) {
  if (typeof left !== 'string' || typeof right !== 'string') return false;
  const a = Buffer.from(left);
  const b = Buffer.from(right);
  return a.length === b.length && timingSafeEqual(a, b);
}

export function authorizedPublisher(request) {
  const configured = process.env.PUBLISH_KEY;
  if (!configured || configured.length < 32) return false;
  return safeEqual(request.headers.get('authorization'), `Bearer ${configured}`);
}
