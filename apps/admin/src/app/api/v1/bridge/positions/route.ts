import { timingSafeEqual } from 'crypto';
import { and, eq, sql } from 'drizzle-orm';
import { z } from 'zod';
import { db, schema } from '@/db';
import { error, json } from '@/lib/api';

// Positions from the live tracking server (server.js in the repo root): buses shared from the
// Smart Go app's bus mode, /bus.html or the simulator. Header: X-Bridge-Key = LIVE_BRIDGE_KEY.
//
// The app shares a bus by an id it types (often the route number, e.g. "138", or a
// registration number). That id is matched to a bus here:
//   1. a bus whose registration number is that id (spaces and dashes ignored), else
//   2. a bus named "APP-<id>", made the first time and put on the route with that number,
//      so admins can see it and later change it to the real bus.

const point = z.object({
  shareId: z.string().regex(/^[A-Za-z0-9_-]{1,20}$/),
  lat: z.number().min(5.5).max(10), // Sri Lanka bounds
  lng: z.number().min(79).max(82.5),
  speed: z.number().min(0).max(60).nullish(), // m/s
  heading: z.number().min(0).max(360).nullish(),
  recordedAt: z.string().datetime().optional(),
});
const body = z.array(point).min(1).max(200);

function keyOk(sent: string | null) {
  const expected = process.env.LIVE_BRIDGE_KEY ?? '';
  if (!sent || expected.length < 16) return false;
  const a = Buffer.from(sent);
  const b = Buffer.from(expected);
  return a.length === b.length && timingSafeEqual(a, b);
}

// shareId -> bus id, kept while the server runs.
const busIds = new Map<string, number>();

async function busFor(shareId: string): Promise<number> {
  const cached = busIds.get(shareId);
  if (cached) return cached;

  const plain = shareId.toUpperCase().replace(/[\s-]/g, '');
  const byReg = await db.select({ id: schema.buses.id }).from(schema.buses)
    .where(sql`upper(replace(replace(${schema.buses.regNo}, '-', ''), ' ', '')) = ${plain}`)
    .limit(1);
  if (byReg[0]) {
    busIds.set(shareId, byReg[0].id);
    return byReg[0].id;
  }

  const appReg = ('APP-' + shareId.toUpperCase()).slice(0, 20);
  const route = await db.select({ id: schema.routes.id }).from(schema.routes)
    .where(eq(schema.routes.number, shareId)).limit(1);
  const made = await db.insert(schema.buses)
    .values({ regNo: appReg, fleetNo: 'APP', operator: 'PRIVATE', routeId: route[0]?.id ?? null })
    .onConflictDoNothing({ target: schema.buses.regNo })
    .returning({ id: schema.buses.id });
  const id = made[0]?.id
    ?? (await db.select({ id: schema.buses.id }).from(schema.buses).where(eq(schema.buses.regNo, appReg)))[0].id;
  busIds.set(shareId, id);
  return id;
}

export async function POST(req: Request) {
  if ((process.env.LIVE_BRIDGE_KEY ?? '').length < 16) return error('The live server link is not set up.', 503);
  if (!keyOk(req.headers.get('x-bridge-key'))) return error('Wrong bridge key.', 401);

  const parsed = body.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return error('Invalid position data.');

  const rows = [];
  const trips = new Map<number, number | null>();
  for (const p of parsed.data) {
    const busId = await busFor(p.shareId);
    if (!trips.has(busId)) {
      const trip = await db.query.trips.findFirst({
        where: and(eq(schema.trips.busId, busId), eq(schema.trips.status, 'RUNNING')),
        columns: { id: true },
      });
      trips.set(busId, trip?.id ?? null);
    }
    rows.push({
      busId,
      tripId: trips.get(busId) ?? null,
      lat: p.lat,
      lng: p.lng,
      speed: p.speed ?? null,
      heading: p.heading ?? null,
      recordedAt: p.recordedAt ? new Date(p.recordedAt) : new Date(),
    });
  }
  try {
    await db.insert(schema.positions).values(rows);
  } catch {
    // A bus was deleted since it was remembered: forget the ids and let the server send again.
    busIds.clear();
    return error('Could not save; try again.', 500);
  }
  return json({ saved: rows.length });
}
