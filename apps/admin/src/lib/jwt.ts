import { SignJWT, jwtVerify } from 'jose';
import type { Role } from '@/db/schema';

// Edge-safe token helpers (used by middleware, pages and the API).
export type SessionUser = {
  sub: number;
  name: string;
  role: Role;
  depotId: number | null;
};

export const SESSION_COOKIE = 'lt_session';

function secret() {
  const value = process.env.AUTH_SECRET;
  if (!value || value.length < 16) throw new Error('AUTH_SECRET is missing or too short');
  return new TextEncoder().encode(value);
}

export async function signToken(user: SessionUser, expiresIn = '7d') {
  return new SignJWT({ name: user.name, role: user.role, depotId: user.depotId })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(String(user.sub))
    .setIssuedAt()
    .setExpirationTime(expiresIn)
    .sign(secret());
}

export async function verifyToken(token: string | undefined | null): Promise<SessionUser | null> {
  if (!token) return null;
  try {
    const { payload } = await jwtVerify(token, secret());
    return {
      sub: Number(payload.sub),
      name: String(payload.name),
      role: payload.role as Role,
      depotId: (payload.depotId as number | null) ?? null,
    };
  } catch {
    return null;
  }
}

export const WEB_ROLES: Role[] = ['SYSTEM_ADMIN', 'ADMIN'];
