import { asc, count, eq } from 'drizzle-orm';
import { ArrowRight, MapPin } from 'lucide-react';
import { db, schema } from '@/db';
import { requireAdmin } from '@/lib/auth';
import { Badge, Card, Empty, PageHeader } from '@/components/ui';
import { RouteFormModal, type DepotGroup } from './route-form';

export const dynamic = 'force-dynamic';
const { routes, routeDepots, depots, districts, buses, routeStops } = schema;

export default async function RoutesPage() {
  await requireAdmin();
  const [routeList, links, depotList, busCounts, stopCounts] = await Promise.all([
    db.select().from(routes).orderBy(asc(routes.number)),
    db.select({ routeId: routeDepots.routeId, depotId: depots.id, depot: depots.name, district: districts.name })
      .from(routeDepots).innerJoin(depots, eq(routeDepots.depotId, depots.id)).innerJoin(districts, eq(depots.districtId, districts.id)),
    db.select({ id: depots.id, name: depots.name, operator: depots.operator, district: districts.name })
      .from(depots).innerJoin(districts, eq(depots.districtId, districts.id)).orderBy(asc(districts.name), asc(depots.name)),
    db.select({ routeId: buses.routeId, n: count() }).from(buses).groupBy(buses.routeId),
    db.select({ routeId: routeStops.routeId, n: count() }).from(routeStops).groupBy(routeStops.routeId),
  ]);

  const groups: DepotGroup[] = [];
  for (const d of depotList) {
    let g = groups.find((x) => x.district === d.district);
    if (!g) groups.push(g = { district: d.district, depots: [] });
    g.depots.push({ id: d.id, name: d.name, operator: d.operator });
  }
  const busBy = new Map(busCounts.map((b) => [b.routeId, b.n]));
  const stopBy = new Map(stopCounts.map((s) => [s.routeId, s.n]));

  return (
    <>
      <PageHeader title="Routes" subtitle="Routes and the depots (and districts) that run them" action={<RouteFormModal depotGroups={groups} />} />
      {routeList.length === 0 ? <Empty>No routes yet. Add the first one.</Empty> : (
        <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-3">
          {routeList.map((r) => {
            const rd = links.filter((l) => l.routeId === r.id);
            const districtsServed = [...new Set(rd.map((l) => l.district))];
            return (
              <Card key={r.id} className="flex flex-col gap-4">
                <div className="flex items-start justify-between gap-3">
                  <span className="flex h-14 min-w-14 items-center justify-center rounded-2xl bg-brand px-3 text-xl font-extrabold text-brand-ink">{r.number}</span>
                  <div className="flex flex-wrap justify-end gap-1.5">
                    {r.isExpressway && <Badge tone="violet">Expressway</Badge>}
                    <Badge tone={r.isActive ? 'green' : 'gray'}>{r.isActive ? 'Active' : 'Inactive'}</Badge>
                  </div>
                </div>
                <div>
                  <p className="flex items-center gap-2 text-lg font-bold">{r.origin} <ArrowRight size={16} className="text-muted" /> {r.destination}</p>
                  <p className="text-sm text-muted">{r.distanceKm ? `${r.distanceKm} km` : 'Distance not set'} · {busBy.get(r.id) ?? 0} buses · {stopBy.get(r.id) ?? 0} stops</p>
                </div>
                <div className="flex flex-wrap gap-1.5">
                  {rd.length === 0 && <span className="text-sm text-muted">No depot allocated</span>}
                  {rd.map((l) => <span key={l.depotId} className="rounded-xl bg-soft px-2.5 py-1 text-xs font-semibold">{l.depot}</span>)}
                </div>
                <div className="mt-auto flex items-center justify-between gap-2 border-t border-line pt-3">
                  <span className="flex items-center gap-1.5 truncate text-xs text-muted"><MapPin size={14} />{districtsServed.join(', ') || '—'}</span>
                  <RouteFormModal route={{ ...r, depotIds: rd.map((l) => l.depotId) }} depotGroups={groups} />
                </div>
              </Card>
            );
          })}
        </div>
      )}
    </>
  );
}
