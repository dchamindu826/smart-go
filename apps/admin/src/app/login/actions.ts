'use server';

import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { eq } from 'drizzle-orm';
import bcrypt from 'bcryptjs';
import { db, schema } from '@/db';
import { SESSION_COOKIE, signToken, WEB_ROLES } from '@/lib/jwt';

export type LoginState = { error?: string };

export async function login(_prev: LoginState, form: FormData): Promise<LoginState> {
  const phone = String(form.get('phone') ?? '').trim();
  const password = String(form.get('password') ?? '');
  if (!phone || !password) return { error: 'Enter your phone number and password.' };

  const user = await db.query.users.findFirst({ where: eq(schema.users.phone, phone) });
  const ok = user && user.isActive && (await bcrypt.compare(password, user.passwordHash));
  if (!user || !ok) return { error: 'Phone number or password is wrong.' };

  const token = await signToken({ sub: user.id, name: user.name, role: user.role, depotId: user.depotId });
  const store = await cookies();
  store.set(SESSION_COOKIE, token, {
    httpOnly: true, sameSite: 'lax', secure: process.env.NODE_ENV === 'production', path: '/', maxAge: 60 * 60 * 24 * 7,
  });
  await db.update(schema.users).set({ lastLoginAt: new Date() }).where(eq(schema.users.id, user.id));

  redirect(WEB_ROLES.includes(user.role) ? '/dashboard' : '/app-only');
}

export async function logout() {
  const store = await cookies();
  store.delete(SESSION_COOKIE);
  redirect('/login');
}
