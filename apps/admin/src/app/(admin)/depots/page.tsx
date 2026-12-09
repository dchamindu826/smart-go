import { asc, count, eq } from 'drizzle-orm';
import { Building2, Phone } from 'lucide-react';
import { db, schema } from '@/db';
import { requireAdmin } from '@/lib/auth';
import { Badge, Card, PageHeader } from '@/components/ui';
import { DepotFormModal } from './depot-form';

export const dynamic = 'force-dynamic';
const { depots, districts, buses, users, routeDepots } = schema;

export default async function DepotsPage() {
  const session = await requireAdmin();
  const canEdit = session.role === 'SYSTEM_ADMIN';

  const [districtList, depotList, busCounts, staffCounts, routeCounts] = await Promise.all([
    db.select().from(districts).orderBy(asc(districts.province), asc(districts.name)),
    db.select().from(depots).orderBy(asc(depots.name)),
    db.select({ depotId: buses.depotId, n: count() }).from(buses).groupBy(buses.depotId),
    db.select({ depotId: users.depotId, n: count() }).from(users).groupBy(users.depotId),
    db.select({ depotId: routeDepots.depotId, n: count() }).from(routeDepots).groupBy(routeDepots.depotId),
  ]);
  const busBy = new Map(busCounts.map((b) => [b.depotId, b.n]));
  const staffBy = new Map(staffCounts.map((s) => [s.depotId, s.n]));
  const routeBy = new Map(routeCounts.map((r) => [r.depotId, r.n]));
  const withDepots = districtList.filter((d) => depotList.some((dp) => dp.districtId === d.id));
  const without = districtList.filter((d) => !depotList.some((dp) => dp.districtId === d.id));

  return (
    <>
      <PageHeader
        title="Depots & districts"
        subtitle={`${depotList.length} depots across ${withDepots.length} of ${districtList.length} districts`}
        action={canEdit ? <DepotFormModal districts={districtList} /> : undefined}
      />

      <div className="grid gap-4 xl:grid-cols-2">
        {withDepots.map((district) => (
          <Card key={district.id}>
            <div className="mb-4 flex items-baseline justify-between gap-2">
              <h2 className="text-lg font-bold">{district.name}</h2>
              <span className="text-sm text-muted">{district.province} Province</span>
            </div>
            <ul className="grid gap-3 sm:grid-cols-2">
              {depotList.filter((d) => d.districtId === district.id).map((d) => (
                <li key={d.id} className="flex flex-col gap-3 rounded-2xl bg-soft p-4">
                  <div className="flex items-start justify-between gap-2">
                    <span className="flex items-center gap-2.5">
                      <span className={`tone-${d.operator === 'CTB' ? 'red' : 'blue'} flex h-9 w-9 shrink-0 items-center justify-center rounded-xl`}><Building2 size={17} /></span>
                      <span>
                        <span className="block font-bold leading-tight">{d.name}</span>
                        <span className="font-mono text-xs text-muted">{d.code}</span>
                      </span>
                    </span>
                    {canEdit && <DepotFormModal depot={d} districts={districtList} />}
                  </div>
                  <div className="grid grid-cols-3 gap-2 text-center">
                    {[['Buses', busBy.get(d.id)], ['Routes', routeBy.get(d.id)], ['Staff', staffBy.get(d.id)]].map(([label, n]) => (
                      <span key={label as string} className="rounded-xl bg-card py-2">
                        <span className="block text-lg font-extrabold">{n ?? 0}</span>
                        <span className="text-xs text-muted">{label}</span>
                      </span>
                    ))}
                  </div>
                  <div className="flex items-center justify-between text-xs text-muted">
                    <Badge tone={d.operator === 'CTB' ? 'red' : 'blue'}>{d.operator === 'CTB' ? 'CTB' : 'Private'}</Badge>
                    {d.phone && <span className="flex items-center gap-1"><Phone size={12} />{d.phone}</span>}
                  </div>
                </li>
              ))}
            </ul>
          </Card>
        ))}
      </div>

      {without.length > 0 && (
        <Card className="mt-4">
          <h2 className="font-bold">Districts with no depot yet</h2>
          <div className="mt-3 flex flex-wrap gap-2">
            {without.map((d) => <span key={d.id} className="rounded-xl bg-soft px-3 py-1.5 text-sm">{d.name}</span>)}
          </div>
        </Card>
      )}
    </>
  );
}
