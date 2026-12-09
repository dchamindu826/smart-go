'use server';

import { revalidatePath } from 'next/cache';
import { eq } from 'drizzle-orm';
import { z } from 'zod';
import { db, schema } from '@/db';
import { requireAdmin } from '@/lib/auth';
import { firstIssue, formObject, type FormState } from '@/lib/form';

const routeSchema = z.object({
  number: z.string({ error: 'Route number is required.' }).min(1).max(20),
  origin: z.string({ error: 'Origin is required.' }).min(2).max(80),
  destination: z.string({ error: 'Destination is required.' }).min(2).max(80),
  distanceKm: z.coerce.number().positive().max(1000).optional(),
});

export async function saveRoute(_prev: FormState, form: FormData): Promise<FormState> {
  await requireAdmin();
  const parsed = routeSchema.safeParse(formObject(form));
  if (!parsed.success) return { error: firstIssue(parsed.error) };
  const { number, origin, destination, distanceKm } = parsed.data;
  const isExpressway = form.get('isExpressway') === 'on';
  const isActive = form.get('isActive') !== 'off';
  const depotIds = form.getAll('depotIds').map(Number).filter((n) => n > 0);
  const id = Number(form.get('id')) || null;
  const values = {
    number, origin, destination, isExpressway, isActive,
    name: `${origin} – ${destination}${isExpressway ? ' (Expressway)' : ''}`,
    distanceKm: distanceKm ?? null,
  };

  try {
    await db.transaction(async (tx) => {
      let routeId = id;
      if (routeId) await tx.update(schema.routes).set(values).where(eq(schema.routes.id, routeId));
      else [{ id: routeId }] = await tx.insert(schema.routes).values(values).returning({ id: schema.routes.id });
      // Depot allocation is replaced as a whole.
      await tx.delete(schema.routeDepots).where(eq(schema.routeDepots.routeId, routeId!));
      if (depotIds.length) await tx.insert(schema.routeDepots).values(depotIds.map((depotId) => ({ routeId: routeId!, depotId })));
    });
  } catch (e) {
    if (String(e).includes('routes_number_name_idx')) return { error: 'This route already exists.' };
    throw e;
  }
  revalidatePath('/routes');
  return { ok: true, at: Date.now() };
}
