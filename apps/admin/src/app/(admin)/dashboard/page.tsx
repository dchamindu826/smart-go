import Link from 'next/link';
import { and, count, desc, eq, sql } from 'drizzle-orm';
import { Activity, ArrowUpRight, Building2, MessageSquareWarning, Radio, Route as RouteIcon, Users } from 'lucide-react';
import { db, schema } from '@/db';
import { depotScope, requireAdmin } from '@/lib/auth';
import { latestPositions, timeAgo } from '@/lib/queries';
import { Badge, Card } from '@/components/ui';
import { LiveMapClient } from '@/components/live-map-client';

export const dynamic = 'force-dynamic';

const { buses, trips, routes, depots, districts, users, crowdReports, feedback } = schema;

const CROWD = { SEATS: { label: 'Seats available', tone: 'green' }, STANDING: { label: 'Standing room', tone: 'amber' }, FULL: { label: 'Full', tone: 'red' } } as const;

function greeting() {
  const h = Number(new Intl.DateTimeFormat('en-GB', { hour: 'numeric', hour12: false, timeZone: 'Asia/Colombo' }).format(new Date()));
  return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
}

export default async function Dashboard() {
  const session = await requireAdmin();
  const depotId = depotScope(session);
  const busWhere = depotId ? eq(buses.depotId, depotId) : undefined;

  const [fleet, mix, onRoad, routeTop, depotByDistrict, staff, crowd, openFeedback, positions] = await Promise.all([
    db.select({ status: buses.status, n: count() }).from(buses).where(busWhere).groupBy(buses.status),
    db.select({ operator: buses.operator, serviceClass: buses.serviceClass, n: count() }).from(buses).where(busWhere)
      .groupBy(buses.operator, buses.serviceClass),
    db.select({ n: count() }).from(trips).innerJoin(buses, eq(trips.busId, buses.id))
      .where(and(eq(trips.status, 'RUNNING'), busWhere)),
    db.select({ number: routes.number, name: routes.name, n: count(buses.id) }).from(routes)
      .leftJoin(buses, and(eq(buses.routeId, routes.id), busWhere)).groupBy(routes.id).orderBy(desc(count(buses.id))).limit(5),
    db.select({ district: districts.name, n: count(depots.id) }).from(depots)
      .innerJoin(districts, eq(depots.districtId, districts.id)).groupBy(districts.name).orderBy(desc(count(depots.id))).limit(5),
    db.select({ role: users.role, n: count() }).from(users)
      .where(depotId ? eq(users.depotId, depotId) : undefined).groupBy(users.role),
    db.select({ id: crowdReports.id, level: crowdReports.level, source: crowdReports.source, at: crowdReports.createdAt, regNo: buses.regNo, route: routes.number })
      .from(crowdReports).innerJoin(buses, eq(crowdReports.busId, buses.id)).leftJoin(routes, eq(buses.routeId, routes.id))
      .where(busWhere).orderBy(desc(crowdReports.createdAt)).limit(5),
    db.select({ n: count() }).from(feedback).where(sql`${feedback.status} <> 'RESOLVED'`),
    latestPositions({ depotId }),
  ]);

  const byStatus = Object.fromEntries(fleet.map((f) => [f.status, f.n]));
  const total = fleet.reduce((a, f) => a + f.n, 0);
  const mixRows = [
    { label: 'CTB · Normal', n: mix.filter((m) => m.operator === 'CTB' && m.serviceClass !== 'AC').reduce((a, m) => a + m.n, 0), color: 'bg-[var(--red-fg)]' },
    { label: 'CTB · AC', n: mix.filter((m) => m.operator === 'CTB' && m.serviceClass === 'AC').reduce((a, m) => a + m.n, 0), color: 'bg-[var(--cyan-fg)]' },
    { label: 'Private · Normal', n: mix.filter((m) => m.operator === 'PRIVATE' && m.serviceClass !== 'AC').reduce((a, m) => a + m.n, 0), color: 'bg-[var(--blue-fg)]' },
    { label: 'Private · AC', n: mix.filter((m) => m.operator === 'PRIVATE' && m.serviceClass === 'AC').reduce((a, m) => a + m.n, 0), color: 'bg-[var(--violet-fg)]' },
  ];
  const staffBy = Object.fromEntries(staff.map((s) => [s.role, s.n]));
  const maxRoute = Math.max(1, ...routeTop.map((r) => r.n));

  return (
    <div className="grid grid-cols-1 gap-4 md:grid-cols-6 xl:grid-cols-12">
      {/* Hero */}
      <section className="relative overflow-hidden rounded-[1.75rem] bg-[#2453e6] p-6 text-white md:col-span-6 xl:col-span-6">
        <p className="text-sm font-semibold opacity-90">{greeting()}, {session.name.split(' ')[0]}</p>
        <div className="mt-6 flex items-end gap-3">
          <span className="text-6xl font-extrabold leading-none tracking-tight">{total}</span>
          <span className="pb-1 text-lg font-semibold opacity-90">buses in the fleet</span>
        </div>
        <div className="mt-6 flex flex-wrap gap-2 text-sm font-semibold">
          <span className="rounded-full bg-white/15 px-3 py-1">{byStatus.ACTIVE ?? 0} active</span>
          <span className="rounded-full bg-white/15 px-3 py-1">{byStatus.MAINTENANCE ?? 0} in maintenance</span>
          <span className="rounded-full bg-white/15 px-3 py-1">{byStatus.INACTIVE ?? 0} inactive</span>
        </div>
        <svg viewBox="0 0 200 120" className="pointer-events-none absolute -right-6 -top-4 w-56 opacity-25" aria-hidden="true">
          <path d="M0 110 C 60 60, 100 100, 140 50 S 190 10, 200 0" fill="none" stroke="#fff" strokeWidth="10" strokeLinecap="round" />
        </svg>
      </section>

      <Card className="flex flex-col justify-between md:col-span-3 xl:col-span-3">
        <div className="flex items-center justify-between">
          <p className="font-semibold text-muted">On the road now</p>
          <span className="tone-green flex h-9 w-9 items-center justify-center rounded-xl"><Activity size={18} /></span>
        </div>
        <p className="mt-4 text-5xl font-extrabold tracking-tight">{onRoad[0]?.n ?? 0}</p>
        <p className="text-sm text-muted">running trips · {positions.length} tracked</p>
      </Card>

      <Card className="flex flex-col justify-between md:col-span-3 xl:col-span-3">
        <div className="flex items-center justify-between">
          <p className="font-semibold text-muted">Open feedback</p>
          <span className="tone-amber flex h-9 w-9 items-center justify-center rounded-xl"><MessageSquareWarning size={18} /></span>
        </div>
        <p className="mt-4 text-5xl font-extrabold tracking-tight">{openFeedback[0]?.n ?? 0}</p>
        <Link href="/feedback" className="inline-flex items-center gap-1 text-sm font-semibold text-brand">Review reports <ArrowUpRight size={14} /></Link>
      </Card>

      {/* Live map */}
      <Card className="flex min-h-[420px] flex-col gap-3 p-3 md:col-span-6 xl:col-span-7 xl:row-span-2">
        <div className="flex items-center justify-between px-2 pt-1">
          <h2 className="flex items-center gap-2 font-bold"><Radio size={18} className="text-brand" /> Live fleet</h2>
          <Link href="/live" className="inline-flex items-center gap-1 text-sm font-semibold text-brand">Full map <ArrowUpRight size={14} /></Link>
        </div>
        <div className="min-h-[340px] flex-1"><LiveMapClient initial={positions} refreshMs={10000} /></div>
      </Card>

      {/* Fleet mix */}
      <Card className="md:col-span-3 xl:col-span-5">
        <h2 className="font-bold">Fleet mix</h2>
        <div className="mt-4 flex h-3 overflow-hidden rounded-full bg-soft" role="img" aria-label="Fleet mix by operator and class">
          {mixRows.map((m) => <div key={m.label} className={m.color} style={{ width: `${(m.n / Math.max(total, 1)) * 100}%` }} />)}
        </div>
        <ul className="mt-4 grid grid-cols-2 gap-3">
          {mixRows.map((m) => (
            <li key={m.label} className="rounded-2xl bg-soft p-3">
              <span className="flex items-center gap-2 text-xs font-semibold text-muted"><span className={`h-2.5 w-2.5 rounded-full ${m.color}`} />{m.label}</span>
              <span className="mt-1 block text-2xl font-extrabold">{m.n}</span>
            </li>
          ))}
        </ul>
      </Card>

      {/* Crowd reports */}
      <Card className="md:col-span-3 xl:col-span-5">
        <h2 className="font-bold">Latest crowd reports</h2>
        <ul className="mt-3 divide-y divide-line">
          {crowd.length === 0 && <li className="py-3 text-sm text-muted">No reports yet.</li>}
          {crowd.map((c) => (
            <li key={c.id} className="flex items-center justify-between gap-3 py-2.5">
              <span className="min-w-0">
                <span className="block truncate text-sm font-semibold">{c.route ? c.route + ' · ' : ''}{c.regNo}</span>
                <span className="text-xs text-muted">{c.source === 'CONDUCTOR' ? 'Conductor' : 'Passenger'} · {timeAgo(c.at)}</span>
              </span>
              <Badge tone={CROWD[c.level].tone}>{CROWD[c.level].label}</Badge>
            </li>
          ))}
        </ul>
      </Card>

      {/* Routes */}
      <Card className="md:col-span-2 xl:col-span-4">
        <h2 className="flex items-center gap-2 font-bold"><RouteIcon size={18} className="text-brand" /> Busiest routes</h2>
        <ul className="mt-4 flex flex-col gap-3">
          {routeTop.map((r) => (
            <li key={r.number + r.name}>
              <div className="flex justify-between gap-2 text-sm">
                <span className="truncate"><strong>{r.number}</strong> <span className="text-muted">{r.name}</span></span>
                <span className="font-bold">{r.n}</span>
              </div>
              <div className="mt-1.5 h-2 rounded-full bg-soft"><div className="h-2 rounded-full bg-brand" style={{ width: `${(r.n / maxRoute) * 100}%` }} /></div>
            </li>
          ))}
        </ul>
      </Card>

      {/* Depots */}
      <Card className="md:col-span-2 xl:col-span-4">
        <h2 className="flex items-center gap-2 font-bold"><Building2 size={18} className="text-brand" /> Depots by district</h2>
        <ul className="mt-4 flex flex-wrap gap-2">
          {depotByDistrict.map((d) => (
            <li key={d.district} className="rounded-2xl bg-soft px-3 py-2 text-sm">
              <span className="font-semibold">{d.district}</span> <span className="text-muted">· {d.n}</span>
            </li>
          ))}
        </ul>
        <Link href="/depots" className="mt-4 inline-flex items-center gap-1 text-sm font-semibold text-brand">Manage depots <ArrowUpRight size={14} /></Link>
      </Card>

      {/* Staff */}
      <Card className="md:col-span-2 xl:col-span-4">
        <h2 className="flex items-center gap-2 font-bold"><Users size={18} className="text-brand" /> Staff</h2>
        <div className="mt-4 grid grid-cols-3 gap-3">
          {[['Drivers', staffBy.DRIVER], ['Conductors', staffBy.CONDUCTOR], ['Admins', (staffBy.ADMIN ?? 0) + (staffBy.SYSTEM_ADMIN ?? 0)]].map(([label, n]) => (
            <div key={label as string} className="rounded-2xl bg-soft p-3">
              <span className="text-xs font-semibold text-muted">{label}</span>
              <span className="block text-2xl font-extrabold">{n ?? 0}</span>
            </div>
          ))}
        </div>
      </Card>
    </div>
  );
}
