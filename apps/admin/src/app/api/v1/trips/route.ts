import { and, eq } from 'drizzle-orm';
import { z } from 'zod';
import { db, schema } from '@/db';
import { bearerSession, error, json } from '@/lib/api';

const body = z.object({
  regNo: z.string().min(3).max(20),
  routeId: z.number().int().positive().optional(),
  direction: z.enum(['OUTBOUND', 'INBOUND']).default('OUTBOUND'),
});

/** Driver or conductor starts a trip, or joins the bus's running trip. */
export async function POST(req: Request) {
  const session = await bearerSession(req, ['DRIVER', 'CONDUCTOR']);
  if (!session) return error('Only drivers and conductors can start trips.', 401);
  const parsed = body.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return error('regNo is required.');

  const bus = await db.query.buses.findFirst({ where: eq(schema.buses.regNo, parsed.data.regNo.toUpperCase()) });
  if (!bus) return error('Bus not found.', 404);
  if (bus.status !== 'ACTIVE') return error('This bus is not active.', 409);
  const routeId = parsed.data.routeId ?? bus.routeId;
  if (!routeId) return error('This bus has no route. Send routeId.', 409);

  const crewField = session.role === 'DRIVER' ? { driverId: session.sub } : { conductorId: session.sub };
  const running = await db.query.trips.findFirst({ where: and(eq(schema.trips.busId, bus.id), eq(schema.trips.status, 'RUNNING')) });
  if (running) {
    const [trip] = await db.update(schema.trips).set(crewField).where(eq(schema.trips.id, running.id)).returning();
    return json({ trip, joined: true });
  }
  const [trip] = await db.insert(schema.trips).values({ busId: bus.id, routeId, direction: parsed.data.direction, ...crewField }).returning();
  return json({ trip, joined: false }, 201);
}
