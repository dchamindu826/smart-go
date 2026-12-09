'use server';

import { revalidatePath } from 'next/cache';
import { eq } from 'drizzle-orm';
import { z } from 'zod';
import { db, schema } from '@/db';
import { requireSystemAdmin } from '@/lib/auth';
import { firstIssue, formObject, type FormState } from '@/lib/form';

const depotSchema = z.object({
  name: z.string({ error: 'Depot name is required.' }).min(2).max(120),
  code: z.string({ error: 'Depot code is required.' }).min(2).max(20).transform((s) => s.toUpperCase()),
  districtId: z.coerce.number({ error: 'Choose a district.' }).int().positive(),
  operator: z.enum(['CTB', 'PRIVATE']),
  phone: z.string().max(20).optional(),
  address: z.string().max(300).optional(),
  lat: z.coerce.number().min(5.5).max(10).optional(),
  lng: z.coerce.number().min(79).max(82.5).optional(),
});

export async function saveDepot(_prev: FormState, form: FormData): Promise<FormState> {
  await requireSystemAdmin();
  const parsed = depotSchema.safeParse(formObject(form));
  if (!parsed.success) return { error: firstIssue(parsed.error) };
  const d = parsed.data;
  const values = { ...d, phone: d.phone ?? null, address: d.address ?? null, lat: d.lat ?? null, lng: d.lng ?? null };
  const id = Number(form.get('id')) || null;
  try {
    if (id) await db.update(schema.depots).set(values).where(eq(schema.depots.id, id));
    else await db.insert(schema.depots).values(values);
  } catch (e) {
    if (String(e).includes('depots_code_unique')) return { error: 'This depot code is already used.' };
    throw e;
  }
  revalidatePath('/depots');
  return { ok: true, at: Date.now() };
}
