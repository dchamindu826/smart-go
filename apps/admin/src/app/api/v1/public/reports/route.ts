import { and, eq, gt } from 'drizzle-orm';
import { z } from 'zod';
import { db, schema } from '@/db';
import { bearerSession, deviceId, error, json } from '@/lib/api';

const crowd = z.object({ kind: z.literal('crowd'), regNo: z.string().min(3).max(20), level: z.enum(['SEATS', 'STANDING', 'FULL']) });
const fb = z.object({
  kind: z.literal('feedback'),
  type: z.enum(['RATING', 'COMPLAINT', 'INCIDENT', 'STOP_MISSED', 'OTHER']),
  regNo: z.string().min(3).max(20).optional(),
  routeNumber: z.string().max(20).optional(),
  rating: z.number().int().min(1).max(5).optional(),
  message: z.string().max(1000).optional(),
});
const body = z.discriminatedUnion('kind', [crowd, fb]);

const CROWD_COOLDOWN_MS = 2 * 60 * 1000;

/** Crowd level or feedback. Passengers send X-Device-Id; conductors may send their Bearer token. */
export async function POST(req: Request) {
  const staff = await bearerSession(req, ['CONDUCTOR', 'DRIVER']);
  const device = deviceId(req);
  if (!staff && !device) return error('Send X-Device-Id (a UUID) or sign in.', 401);

  const parsed = body.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return error('Invalid report.');
  const data = parsed.data;

  const bus = data.regNo ? await db.query.buses.findFirst({ where: eq(schema.buses.regNo, data.regNo.toUpperCase()) }) : null;
  if (data.regNo && !bus) return error('Bus not found.', 404);

  if (data.kind === 'crowd') {
    // One crowd report per device per bus every 2 minutes.
    if (device && !staff) {
      const recent = await db.query.crowdReports.findFirst({
        where: and(eq(schema.crowdReports.busId, bus!.id), eq(schema.crowdReports.deviceId, device),
          gt(schema.crowdReports.createdAt, new Date(Date.now() - CROWD_COOLDOWN_MS))),
        columns: { id: true },
      });
      if (recent) return error('Thanks – you already reported this bus a moment ago.', 429);
    }
    const trip = await db.query.trips.findFirst({
      where: and(eq(schema.trips.busId, bus!.id), eq(schema.trips.status, 'RUNNING')), columns: { id: true },
    });
    await db.insert(schema.crowdReports).values({
      busId: bus!.id, tripId: trip?.id ?? null, level: data.level,
      source: staff ? 'CONDUCTOR' : 'PASSENGER', deviceId: staff ? null : device, userId: staff?.sub ?? null,
    });
    return json({ ok: true }, 201);
  }

  const route = data.routeNumber
    ? await db.query.routes.findFirst({ where: eq(schema.routes.number, data.routeNumber), columns: { id: true } })
    : null;
  await db.insert(schema.feedback).values({
    type: data.type, busId: bus?.id ?? null, routeId: route?.id ?? bus?.routeId ?? null,
    rating: data.rating ?? null, message: data.message ?? null, deviceId: device,
  });
  return json({ ok: true }, 201);
}
