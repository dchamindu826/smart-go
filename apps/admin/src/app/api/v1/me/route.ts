import { and, eq, or } from 'drizzle-orm';
import { db, schema } from '@/db';
import { bearerSession, error, json } from '@/lib/api';

export async function GET(req: Request) {
  const session = await bearerSession(req);
  if (!session) return error('Not signed in.', 401);
  const user = await db.query.users.findFirst({
    where: eq(schema.users.id, session.sub),
    columns: { passwordHash: false },
    with: { depot: { columns: { id: true, name: true, code: true } } },
  });
  if (!user || !user.isActive) return error('Account disabled.', 403);
  const currentTrip = await db.query.trips.findFirst({
    where: and(eq(schema.trips.status, 'RUNNING'), or(eq(schema.trips.driverId, user.id), eq(schema.trips.conductorId, user.id))),
  });
  return json({ user, currentTrip: currentTrip ?? null });
}
