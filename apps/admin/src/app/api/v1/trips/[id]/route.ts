import { and, eq, or } from 'drizzle-orm';
import { db, schema } from '@/db';
import { bearerSession, error, json } from '@/lib/api';

/** End a running trip: { "action": "end" } or { "action": "cancel" }. */
export async function PATCH(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const session = await bearerSession(req, ['DRIVER', 'CONDUCTOR']);
  if (!session) return error('Not allowed.', 401);
  const id = Number((await params).id);
  const { action } = (await req.json().catch(() => ({}))) as { action?: string };
  if (action !== 'end' && action !== 'cancel') return error('action must be "end" or "cancel".');

  const [trip] = await db.update(schema.trips)
    .set({ status: action === 'end' ? 'COMPLETED' : 'CANCELLED', endedAt: new Date() })
    .where(and(eq(schema.trips.id, id), eq(schema.trips.status, 'RUNNING'),
      or(eq(schema.trips.driverId, session.sub), eq(schema.trips.conductorId, session.sub))))
    .returning();
  if (!trip) return error('Running trip not found for this account.', 404);
  return json({ trip });
}
