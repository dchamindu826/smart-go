import { and, asc, eq, ilike, type SQL } from 'drizzle-orm';
import { Search, Snowflake, Trash2 } from 'lucide-react';
import { db, schema } from '@/db';
import { depotScope, requireAdmin } from '@/lib/auth';
import { CLASS_LABEL, CLASS_TONE, OPERATOR_LABEL, OPERATOR_TONE, STATUS_LABEL, STATUS_TONE } from '@/lib/labels';
import { timeAgo } from '@/lib/queries';
import { Badge, Button, Empty, PageHeader, Table, Td } from '@/components/ui';
import { BusFormModal } from './bus-form';
import { deleteBus } from './actions';

export const dynamic = 'force-dynamic';
const { buses, depots, routes, devices, districts } = schema;

type Search = { q?: string; operator?: string; cls?: string; status?: string; depot?: string };

export default async function BusesPage({ searchParams }: { searchParams: Promise<Search> }) {
  const session = await requireAdmin();
  const scope = depotScope(session);
  const sp = await searchParams;

  const where: SQL[] = [];
  if (scope) where.push(eq(buses.depotId, scope));
  if (sp.q) where.push(ilike(buses.regNo, `%${sp.q}%`));
  if (sp.operator === 'CTB' || sp.operator === 'PRIVATE') where.push(eq(buses.operator, sp.operator));
  if (sp.cls === 'NORMAL' || sp.cls === 'SEMI_LUXURY' || sp.cls === 'AC') where.push(eq(buses.serviceClass, sp.cls));
  if (sp.status === 'ACTIVE' || sp.status === 'MAINTENANCE' || sp.status === 'INACTIVE') where.push(eq(buses.status, sp.status));
  if (!scope && Number(sp.depot)) where.push(eq(buses.depotId, Number(sp.depot)));

  const [rows, depotList, routeList] = await Promise.all([
    db.select({
      bus: buses, depot: depots.name, district: districts.name, routeNumber: routes.number, routeName: routes.name,
      imei: devices.imei, lastSeen: devices.lastSeenAt,
    }).from(buses)
      .leftJoin(depots, eq(buses.depotId, depots.id))
      .leftJoin(districts, eq(depots.districtId, districts.id))
      .leftJoin(routes, eq(buses.routeId, routes.id))
      .leftJoin(devices, eq(devices.busId, buses.id))
      .where(where.length ? and(...where) : undefined)
      .orderBy(asc(buses.regNo)),
    db.select({ id: depots.id, name: depots.name }).from(depots).orderBy(asc(depots.name)),
    db.select({ id: routes.id, number: routes.number, name: routes.name }).from(routes).orderBy(asc(routes.number)),
  ]);

  const depotOptions = depotList.map((d) => ({ id: d.id, label: d.name }));
  const routeOptions = routeList.map((r) => ({ id: r.id, label: `${r.number} · ${r.name}` }));

  return (
    <>
      <PageHeader
        title="Buses"
        subtitle={`${rows.length} buses · CTB and private, normal and AC`}
        action={<BusFormModal depots={depotOptions} routes={routeOptions} lockDepot={!!scope} />}
      />

      <form className="card mb-4 grid gap-3 p-3 sm:grid-cols-2 lg:grid-cols-[2fr_1fr_1fr_1fr_1fr_auto]" role="search">
        <label className="relative">
          <span className="sr-only">Search registration number</span>
          <Search size={16} className="absolute left-3.5 top-1/2 -translate-y-1/2 text-muted" />
          <input name="q" defaultValue={sp.q} placeholder="Search reg. number" className="field pl-10" />
        </label>
        <select name="operator" defaultValue={sp.operator ?? ''} className="field" aria-label="Operator">
          <option value="">All operators</option><option value="CTB">CTB</option><option value="PRIVATE">Private</option>
        </select>
        <select name="cls" defaultValue={sp.cls ?? ''} className="field" aria-label="Service class">
          <option value="">All classes</option><option value="NORMAL">Normal</option><option value="SEMI_LUXURY">Semi-luxury</option><option value="AC">AC</option>
        </select>
        <select name="status" defaultValue={sp.status ?? ''} className="field" aria-label="Status">
          <option value="">All statuses</option><option value="ACTIVE">Active</option><option value="MAINTENANCE">Maintenance</option><option value="INACTIVE">Inactive</option>
        </select>
        {!scope ? (
          <select name="depot" defaultValue={sp.depot ?? ''} className="field" aria-label="Depot">
            <option value="">All depots</option>
            {depotList.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}
          </select>
        ) : <span className="hidden lg:block" />}
        <Button type="submit" variant="secondary">Filter</Button>
      </form>

      {rows.length === 0 ? <Empty>No buses match these filters.</Empty> : (
        <Table head={['Bus', 'Type', 'Route', 'Depot', 'Tracker', 'Status', '']}>
          {rows.map(({ bus, depot, district, routeNumber, routeName, imei, lastSeen }) => (
            <tr key={bus.id} className="hover:bg-soft/60">
              <Td>
                <span className="block font-bold">{bus.regNo}</span>
                <span className="whitespace-nowrap text-xs text-muted">{bus.fleetNo ?? '—'} · {bus.seats} seats</span>
              </Td>
              <Td>
                <div className="flex flex-wrap gap-1.5">
                  <Badge tone={OPERATOR_TONE[bus.operator]}>{OPERATOR_LABEL[bus.operator]}</Badge>
                  <Badge tone={CLASS_TONE[bus.serviceClass]}>{bus.serviceClass === 'AC' && <Snowflake size={12} />}{CLASS_LABEL[bus.serviceClass]}</Badge>
                </div>
              </Td>
              <Td>{routeNumber ? <><strong>{routeNumber}</strong> <span className="text-muted">{routeName}</span></> : <span className="text-muted">Not assigned</span>}</Td>
              <Td>{depot ? <><span className="block">{depot}</span><span className="text-xs text-muted">{district}</span></> : <span className="text-muted">—</span>}</Td>
              <Td>{imei ? <><span className="block font-mono text-xs">{imei}</span><span className="text-xs text-muted">{lastSeen ? 'Seen ' + timeAgo(lastSeen) : 'Never seen'}</span></> : <span className="text-muted">No device</span>}</Td>
              <Td><Badge tone={STATUS_TONE[bus.status]}>{STATUS_LABEL[bus.status]}</Badge></Td>
              <Td className="text-right">
                <div className="flex justify-end gap-1">
                  <BusFormModal bus={bus} depots={depotOptions} routes={routeOptions} lockDepot={!!scope} />
                  <form action={deleteBus}>
                    <input type="hidden" name="id" value={bus.id} />
                    <Button variant="ghost" aria-label={`Remove ${bus.regNo}`} title="Remove (set inactive if it has trips)"><Trash2 size={16} /></Button>
                  </form>
                </div>
              </Td>
            </tr>
          ))}
        </Table>
      )}
    </>
  );
}
