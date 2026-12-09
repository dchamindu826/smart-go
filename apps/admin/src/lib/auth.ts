import 'server-only';
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { SESSION_COOKIE, verifyToken, WEB_ROLES, type SessionUser } from './jwt';

export async function getSession(): Promise<SessionUser | null> {
  const store = await cookies();
  return verifyToken(store.get(SESSION_COOKIE)?.value);
}

/** Any web user (system admin or admin). Drivers and conductors are sent to the app page. */
export async function requireAdmin(): Promise<SessionUser> {
  const session = await getSession();
  if (!session) redirect('/login');
  if (!WEB_ROLES.includes(session.role)) redirect('/app-only');
  return session;
}

export async function requireSystemAdmin(): Promise<SessionUser> {
  const session = await requireAdmin();
  if (session.role !== 'SYSTEM_ADMIN') redirect('/dashboard');
  return session;
}

/** Admins linked to a depot only see that depot. Returns null when they can see everything. */
export function depotScope(session: SessionUser): number | null {
  return session.role === 'ADMIN' ? session.depotId : null;
}
