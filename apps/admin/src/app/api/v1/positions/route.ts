import { and, eq } from 'drizzle-orm';
import { z } from 'zod';
import { db, schema } from '@/db';
import { error, json } from '@/lib/api';

const point = z.object({
  lat: z.number().min(5.5).max(10),      // Sri Lanka bounds
  lng: z.number().min(79).max(82.5),
  speed: z.number().min(0).max(60).nullish(),   // m/s
  heading: z.number().min(0).max(360).nullish(),
  recordedAt: z.string().datetime().optional(),
});
const body = z.union([point, z.array(point).min(1).max(100)]);

/** GPS positions from a tracker gateway. Header: X-Device-Key = the device's API key. */
export async function POST(req: Request) {
  const key = req.headers.get('x-device-key');
  if (!key) return error('Missing X-Device-Key.', 401);
  const device = await db.query.devices.findFirst({ where: eq(schema.devices.apiKey, key) });
  if (!device || !device.busId) return error('Unknown device or device not linked to a bus.', 401);

  const parsed = body.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return error('Invalid position data.');
  const points = Array.isArray(parsed.data) ? parsed.data : [parsed.data];

  const trip = await db.query.trips.findFirst({
    where: and(eq(schema.trips.busId, device.busId), eq(schema.trips.status, 'RUNNING')), columns: { id: true },
  });
  await db.insert(schema.positions).values(points.map((p) => ({
    busId: device.busId!, tripId: trip?.id ?? null, lat: p.lat, lng: p.lng,
    speed: p.speed ?? null, heading: p.heading ?? null,
    recordedAt: p.recordedAt ? new Date(p.recordedAt) : new Date(),
  })));
  await db.update(schema.devices).set({ lastSeenAt: new Date() }).where(eq(schema.devices.id, device.id));
  return json({ saved: points.length });
}
