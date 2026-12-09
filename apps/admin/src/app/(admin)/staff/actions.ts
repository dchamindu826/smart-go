'use server';

import { revalidatePath } from 'next/cache';
import { and, eq, inArray } from 'drizzle-orm';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { db, schema } from '@/db';
import { depotScope, requireAdmin } from '@/lib/auth';
import { firstIssue, formObject, type FormState } from '@/lib/form';
import type { Role } from '@/db/schema';

const staffSchema = z.object({
  name: z.string({ error: 'Name is required.' }).min(2).max(120),
  phone: z.string({ error: 'Phone number is required.' }).regex(/^0\d{9}$/, 'Phone number must be 10 digits, starting with 0.'),
  email: z.email('Email is not valid.').optional(),
  role: z.enum(['SYSTEM_ADMIN', 'ADMIN', 'DRIVER', 'CONDUCTOR']),
  depotId: z.coerce.number().int().positive().optional(),
  employeeNo: z.string().max(30).optional(),
  password: z.string().min(8, 'Password must be at least 8 characters.').optional(),
});

/** Roles each web role may create or edit. */
function allowedRoles(role: Role): Role[] {
  return role === 'SYSTEM_ADMIN' ? ['SYSTEM_ADMIN', 'ADMIN', 'DRIVER', 'CONDUCTOR'] : ['DRIVER', 'CONDUCTOR'];
}

export async function saveStaff(_prev: FormState, form: FormData): Promise<FormState> {
  const session = await requireAdmin();
  const parsed = staffSchema.safeParse(formObject(form));
  if (!parsed.success) return { error: firstIssue(parsed.error) };
  const data = parsed.data;
  const roles = allowedRoles(session.role);
  if (!roles.includes(data.role)) return { error: 'You cannot create this kind of account.' };

  const scope = depotScope(session);
  if (scope) data.depotId = scope;
  if (data.role !== 'SYSTEM_ADMIN' && data.role !== 'ADMIN' && !data.depotId) return { error: 'Drivers and conductors need a depot.' };

  const id = Number(form.get('id')) || null;
  const isActive = form.get('isActive') !== 'off';
  if (!id && !data.password) return { error: 'Set a password for the new account.' };

  const values = {
    name: data.name, phone: data.phone, email: data.email ?? null, role: data.role,
    depotId: data.depotId ?? null, employeeNo: data.employeeNo ?? null, isActive,
    ...(data.password ? { passwordHash: await bcrypt.hash(data.password, 10) } : {}),
  };

  try {
    if (id) {
      if (id === session.sub && !isActive) return { error: 'You cannot deactivate your own account.' };
      const conds = [eq(schema.users.id, id), inArray(schema.users.role, roles)];
      if (scope) conds.push(eq(schema.users.depotId, scope));
      await db.update(schema.users).set(values).where(and(...conds));
    } else {
      await db.insert(schema.users).values({ ...values, passwordHash: values.passwordHash! });
    }
  } catch (e) {
    const msg = String(e);
    if (msg.includes('users_phone_unique')) return { error: 'This phone number is already registered.' };
    if (msg.includes('users_email_unique')) return { error: 'This email is already registered.' };
    throw e;
  }
  revalidatePath('/staff');
  return { ok: true, at: Date.now() };
}
