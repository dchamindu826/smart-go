import Link from 'next/link';
import { asc } from 'drizzle-orm';
import { Gauge, PlayCircle, Radio, Snowflake } from 'lucide-react';
import clsx from 'clsx';
import { db, schema } from '@/db';
import { depotScope, requireAdmin } from '@/lib/auth';
import { latestPositions, timeAgo } from '@/lib/queries';
import { AREAS, DEMO_RAIL, DEMO_ROUTES } from '@/lib/demo-sim';
import { Badge, Button, Card, PageHeader } from '@/components/ui';
import { BusSide, TrainSide, variantOf } from '@/components/bus-art';
import { LiveMapClient } from '@/components/live-map-client';

export const dynamic = 'force-dynamic';

export default async function LivePage({ searchParams }: { searchParams: Promise<{ route?: string; demo?: string }> }) {
  const session = await requireAdmin();
  const { route, demo: demoParam } = await searchParams;
  const demo = demoParam === '1';
  const [positions, routeList] = await Promise.all([
    demo ? Promise.resolve([]) : latestPositions({ depotId: depotScope(session), routeNumber: route || null }),
    db.select({ number: schema.routes.number, name: schema.routes.name }).from(schema.routes).orderBy(asc(schema.routes.number)),
  ]);

  const tabs = [
    { href: '/live', label: 'Live', icon: Radio, active: !demo },
    { href: '/live?demo=1', label: 'Demo simulation', icon: PlayCircle, active: demo },
  ];

  return (
    <>
      <PageHeader
        title="Live map"
        subtitle={demo ? 'Simulated buses on real roads and trains on real rails – zoom in to watch them turn' : 'Latest position of every tracked bus · refreshes every 5 seconds'}
        action={
          <div className="flex flex-wrap gap-2">
            <nav className="flex rounded-2xl border border-line bg-card p-1" aria-label="Map mode">
              {tabs.map(({ href, label, icon: Icon, active }) => (
                <Link key={href} href={href} aria-current={active ? 'page' : undefined}
                  className={clsx('flex h-9 items-center gap-2 rounded-xl px-3 text-sm font-semibold', active ? 'bg-brand text-brand-ink' : 'text-muted hover:text-ink')}>
                  <Icon size={16} /> {label}
                </Link>
              ))}
            </nav>
            {!demo && (
              <form className="flex gap-2">
                <select name="route" defaultValue={route ?? ''} className="field w-56" aria-label="Route">
                  <option value="">All routes</option>
                  {routeList.map((r) => <option key={r.number} value={r.number}>{r.number} · {r.name}</option>)}
                </select>
                <Button type="submit" variant="secondary">Show</Button>
              </form>
            )}
          </div>
        }
      />
      <div className="grid gap-4 xl:grid-cols-[1fr_340px]">
        <Card className="h-[72dvh] min-h-[440px] p-2">
          <LiveMapClient key={demo ? 'demo' : route ?? 'all'} initial={positions} refreshMs={5000} route={route} demo={demo} />
        </Card>

        <Card className="max-h-[72dvh] overflow-y-auto p-3">
          {demo ? (
            <>
              {AREAS.map((a) => (
                <section key={a.id} className="mb-3">
                  <h2 className="px-2 pb-2 pt-1 font-bold">{a.label}</h2>
                  <ul className="flex flex-col gap-2">
                    {DEMO_RAIL.filter((r) => r.area === a.id).map((r) => (
                      <li key={r.name} className="rounded-2xl bg-soft p-3">
                        <p className="font-bold">{r.name} <span className="font-normal text-muted">· train</span></p>
                        <p className="text-xs text-muted">{r.stations[0].name} – {r.stations[r.stations.length - 1].name} · {r.stations.length} stations · {r.trains.length} {r.trains.length === 1 ? 'train' : 'trains'}</p>
                        <TrainSide size={150} className="mt-2" />
                      </li>
                    ))}
                    {DEMO_ROUTES.filter((r) => r.area === a.id).map((r) => (
                      <li key={r.number} className="rounded-2xl bg-soft p-3">
                        <p className="font-bold">{r.number} <span className="font-normal text-muted">{r.name}</span></p>
                        <p className="text-xs text-muted">{r.stops.length} main stops · {r.buses.length} buses</p>
                        <div className="mt-2 flex flex-wrap gap-1">
                          {r.buses.map((b) => <BusSide key={b.regNo} variant={b.variant} size={52} />)}
                        </div>
                      </li>
                    ))}
                  </ul>
                </section>
              ))}
              <p className="px-2 text-xs text-muted">Switch area on the map. Hover a bus or engine to see speed and next stop. Red bus = CTB, yellow = private, roof unit = AC. Sample routes and timings.</p>
            </>
          ) : (
            <>
              <h2 className="px-2 pb-2 pt-1 font-bold">{positions.length} buses</h2>
              <ul className="flex flex-col gap-2">
                {positions.map((p) => {
                  const stale = Date.now() - new Date(p.recordedAt).getTime() > 5 * 60000;
                  return (
                    <li key={p.busId} className="flex items-center gap-3 rounded-2xl bg-soft p-3">
                      <BusSide variant={variantOf(p.operator, p.serviceClass)} size={56} className="shrink-0" />
                      <span className="min-w-0 flex-1">
                        <span className="flex items-center gap-1.5 font-bold">{p.routeNumber ?? '—'} · {p.regNo}{p.serviceClass === 'AC' && <Snowflake size={13} className="text-[var(--cyan-fg)]" />}</span>
                        <span className="block truncate text-xs text-muted">{timeAgo(p.recordedAt)}</span>
                      </span>
                      {stale ? <Badge tone="gray">Offline</Badge> : (
                        <span className="flex items-center gap-1 whitespace-nowrap text-sm font-semibold"><Gauge size={14} className="text-muted" />{p.speed != null ? Math.round(p.speed * 3.6) : '–'} km/h</span>
                      )}
                    </li>
                  );
                })}
              </ul>
            </>
          )}
        </Card>
      </div>
    </>
  );
}
