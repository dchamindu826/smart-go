import { NextResponse } from 'next/server';
import { verifyToken, type SessionUser } from './jwt';
import type { Role } from '@/db/schema';

export function json(data: unknown, status = 200) {
  return NextResponse.json(data, { status });
}

export function error(message: string, status = 400) {
  return NextResponse.json({ error: message }, { status });
}

/** Reads the Bearer token sent by the Flutter apps. */
export async function bearerSession(req: Request, roles?: Role[]): Promise<SessionUser | null> {
  const header = req.headers.get('authorization') ?? '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  const session = await verifyToken(token);
  if (!session) return null;
  if (roles && !roles.includes(session.role)) return null;
  return session;
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

/** Anonymous passenger device id from the X-Device-Id header. */
export function deviceId(req: Request): string | null {
  const id = req.headers.get('x-device-id');
  return id && UUID_RE.test(id) ? id.toLowerCase() : null;
}
