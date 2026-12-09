'use server';

import { revalidatePath } from 'next/cache';
import { and, eq } from 'drizzle-orm';
import { z } from 'zod';
import { db, schema } from '@/db';
import { depotScope, requireAdmin } from '@/lib/auth';
import { firstIssue, formObject, type FormState } from '@/lib/form';

const busSchema = z.object({
  regNo: z.string({ error: 'Registration number is required.' }).min(3).max(20).transform((s) => s.toUpperCase()),
  fleetNo: z.string().max(20).optional(),
  operator: z.enum(['CTB', 'PRIVATE']),
  serviceClass: z.enum(['NORMAL', 'SEMI_LUXURY', 'AC']),
  seats: z.coerce.number().int().min(10).max(90),
  status: z.enum(['ACTIVE', 'MAINTENANCE', 'INACTIVE']),
  depotId: z.coerce.number().int().positive().optional(),
  routeId: z.coerce.number().int().positive().optional(),
  ownerName: z.string().max(120).optional(),
  permitNo: z.string().max(40).optional(),
});

export async function saveBus(_prev: FormState, form: FormData): Promise<FormState> {
  const session = await requireAdmin();
  const parsed = busSchema.safeParse(formObject(form));
  if (!parsed.success) return { error: firstIssue(parsed.error) };
  const data = parsed.data;

  // Depot admins can only add or move buses into their own depot.
  const scope = depotScope(session);
  if (scope) data.depotId = scope;

  const id = Number(form.get('id')) || null;
  try {
    const values = { ...data, depotId: data.depotId ?? null, routeId: data.routeId ?? null,
      ownerName: data.ownerName ?? null, permitNo: data.permitNo ?? null, fleetNo: data.fleetNo ?? null };
    if (id) {
      const where = scope ? and(eq(schema.buses.id, id), eq(schema.buses.depotId, scope)) : eq(schema.buses.id, id);
      await db.update(schema.buses).set(values).where(where);
    } else {
      await db.insert(schema.buses).values(values);
    }
  } catch (e) {
    if (String(e).includes('buses_reg_no_unique')) return { error: 'A bus with this registration number already exists.' };
    throw e;
  }
  revalidatePath('/buses');
  revalidatePath('/dashboard');
  return { ok: true, at: Date.now() };
}

export async function deleteBus(form: FormData) {
  const session = await requireAdmin();
  const id = Number(form.get('id'));
  if (!id) return;
  const scope = depotScope(session);
  const where = scope ? and(eq(schema.buses.id, id), eq(schema.buses.depotId, scope)) : eq(schema.buses.id, id);
  // Keep history: a bus with trips is set inactive instead of deleted.
  const hasTrips = await db.query.trips.findFirst({ where: eq(schema.trips.busId, id), columns: { id: true } });
  if (hasTrips) await db.update(schema.buses).set({ status: 'INACTIVE' }).where(where);
  else await db.delete(schema.buses).where(where);
  revalidatePath('/buses');
  revalidatePath('/dashboard');
}
