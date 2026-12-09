import { asc, eq } from 'drizzle-orm';
import { db, schema } from '@/db';
import { json } from '@/lib/api';

/** Active routes for the passenger app. No login needed. */
export async function GET() {
  const rows = await db.select({
    id: schema.routes.id, number: schema.routes.number, name: schema.routes.name,
    origin: schema.routes.origin, destination: schema.routes.destination,
    distanceKm: schema.routes.distanceKm, isExpressway: schema.routes.isExpressway,
  }).from(schema.routes).where(eq(schema.routes.isActive, true)).orderBy(asc(schema.routes.number));
  return json({ routes: rows });
}
