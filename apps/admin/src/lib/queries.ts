import 'server-only';
import { sql } from 'drizzle-orm';
import { db } from '@/db';

export type LivePosition = {
  busId: number;
  regNo: string;
  operator: 'CTB' | 'PRIVATE';
  serviceClass: 'NORMAL' | 'SEMI_LUXURY' | 'AC';
  routeNumber: string | null;
  routeName: string | null;
  lat: number;
  lng: number;
  speed: number | null;
  heading: number | null;
  recordedAt: string;
};

/** Latest known position of every bus (optionally one depot or one route number). */
export async function latestPositions(opts: { depotId?: number | null; routeNumber?: string | null } = {}) {
  const depotFilter = opts.depotId ? sql`AND b.depot_id = ${opts.depotId}` : sql``;
  const routeFilter = opts.routeNumber ? sql`AND r.number = ${opts.routeNumber}` : sql``;
  const result = await db.execute(sql`
    SELECT DISTINCT ON (p.bus_id)
      p.bus_id AS "busId", b.reg_no AS "regNo", b.operator, b.service_class AS "serviceClass",
      r.number AS "routeNumber", r.name AS "routeName",
      p.lat, p.lng, p.speed, p.heading, p.recorded_at AS "recordedAt"
    FROM positions p
    JOIN buses b ON b.id = p.bus_id
    LEFT JOIN routes r ON r.id = b.route_id
    WHERE p.recorded_at > now() - interval '7 days' ${depotFilter} ${routeFilter}
    ORDER BY p.bus_id, p.recorded_at DESC
  `);
  return (result.rows as LivePosition[]).map((row) => ({
    ...row,
    recordedAt: new Date(row.recordedAt).toISOString(),
  }));
}

export function timeAgo(date: Date | string) {
  const sec = Math.max(0, Math.round((Date.now() - new Date(date).getTime()) / 1000));
  if (sec < 60) return sec + ' s ago';
  const min = Math.round(sec / 60);
  if (min < 60) return min + ' min ago';
  const h = Math.round(min / 60);
  if (h < 48) return h + ' h ago';
  return Math.round(h / 24) + ' d ago';
}
