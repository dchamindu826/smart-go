'use client';

import { useEffect, useRef, useState } from 'react';
import { MapContainer, TileLayer, useMap } from 'react-leaflet';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import type { LivePosition } from '@/lib/queries';
import { bearing, distance, headingAt, lerp, lerpAngle, pointAt, type LatLng } from '@/lib/geo';
import { AREAS, type Area } from '@/lib/demo-sim';
import type { DemoScene, DemoState } from '@/lib/demo-runner';
import { busTopSvg, trainCoachTopSvg, trainEngineTopSvg, variantOf, type BusVariant } from './bus-art';

// ---------- Bus sprite (one Leaflet marker that can turn) ----------

/** Bus width in pixels for each zoom level; the bus grows as you zoom in. */
function busWidth(zoom: number) {
  if (zoom >= 18) return 34;
  if (zoom >= 17) return 26;
  if (zoom >= 16) return 20;
  if (zoom >= 15) return 14;
  if (zoom >= 14) return 11;
  if (zoom >= 13) return 9;
  return 7;
}

const esc = (s: string) => s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!);

type Sprite = { marker: L.Marker; rot: HTMLElement; shownHeading: number };

/** Train car width in pixels for each zoom level. Cars are 110/32 times as long as wide. */
function carWidth(zoom: number) {
  if (zoom >= 18) return 28;
  if (zoom >= 17) return 21;
  if (zoom >= 16) return 15;
  if (zoom >= 15) return 11;
  if (zoom >= 14) return 8;
  if (zoom >= 13) return 6;
  return 5;
}
const CAR_RATIO = 110 / 32;

function createSprite(map: L.Map, pos: LatLng, svg: string, heading: number, cls = 'bus-rot', tooltip = true): Sprite {
  const icon = L.divIcon({ className: 'bus-marker', iconSize: [0, 0], html: `<div class="${cls}">${svg}</div>` });
  const marker = L.marker([pos.lat, pos.lng], { icon, keyboard: false, riseOnHover: true }).addTo(map);
  if (tooltip) marker.bindTooltip('', { direction: 'top', offset: [0, -22], opacity: 0.95 });
  const rot = marker.getElement()!.querySelector('.' + cls) as HTMLElement;
  rot.style.transform = `rotate(${heading}deg)`;
  return { marker, rot, shownHeading: heading };
}

/** Turns the bus smoothly toward the target heading (the short way round). */
function turn(sprite: Sprite, target: number, t: number) {
  sprite.shownHeading = lerpAngle(sprite.shownHeading, target, t);
  sprite.rot.style.transform = `rotate(${sprite.shownHeading}deg)`;
}

function BusScale() {
  const map = useMap();
  useEffect(() => {
    const apply = () => {
      map.getContainer().style.setProperty('--bus-w', busWidth(map.getZoom()) + 'px');
      map.getContainer().style.setProperty('--car-w', carWidth(map.getZoom()) + 'px');
    };
    apply();
    map.on('zoomend', apply);
    return () => { map.off('zoomend', apply); };
  }, [map]);
  return null;
}

// ---------- Live mode: real positions from the API ----------

type Tracked = { sprite: Sprite; from: LatLng; to: LatLng; t0: number; dur: number; heading: number };

function LiveLayer({ initial, refreshMs, route }: { initial: LivePosition[]; refreshMs?: number; route?: string }) {
  const map = useMap();
  const tracked = useRef(new Map<number, Tracked>());
  const fitted = useRef(false);

  useEffect(() => {
    const store = tracked.current;

    function apply(points: LivePosition[]) {
      const now = performance.now();
      const seen = new Set<number>();
      for (const p of points) {
        seen.add(p.busId);
        const to = { lat: p.lat, lng: p.lng };
        let t = store.get(p.busId);
        if (!t) {
          const heading = p.heading ?? 0;
          t = { sprite: createSprite(map, to, busTopSvg(variantOf(p.operator, p.serviceClass)), heading), from: to, to, t0: now, dur: 1, heading };
          store.set(p.busId, t);
        } else {
          const current = t.sprite.marker.getLatLng();
          t.from = { lat: current.lat, lng: current.lng };
          t.to = to;
          t.t0 = now;
          t.dur = refreshMs ?? 1000; // glide to the new point over one refresh period
          if (p.heading != null) t.heading = p.heading;
          else if (distance(t.from, to) > 3) t.heading = bearing(t.from, to);
        }
        const kmh = p.speed != null ? Math.round(p.speed * 3.6) + ' km/h' : 'speed unknown';
        t.sprite.marker.setTooltipContent(`<strong>${esc(p.routeNumber ?? '—')} · ${esc(p.regNo)}</strong><br>${kmh}`);
      }
      for (const [id, t] of store) {
        if (!seen.has(id)) { t.sprite.marker.remove(); store.delete(id); }
      }
      if (!fitted.current && points.length) {
        map.fitBounds(L.latLngBounds(points.map((p) => [p.lat, p.lng])), { padding: [40, 40], maxZoom: 15 });
        fitted.current = true;
      }
    }

    apply(initial);

    let frame = 0;
    const loop = (now: number) => {
      for (const t of store.values()) {
        const k = Math.min(1, (now - t.t0) / t.dur);
        const pos = lerp(t.from, t.to, k);
        t.sprite.marker.setLatLng([pos.lat, pos.lng]);
        turn(t.sprite, t.heading, 0.12);
      }
      frame = requestAnimationFrame(loop);
    };
    frame = requestAnimationFrame(loop);

    const timer = refreshMs ? setInterval(async () => {
      try {
        const qs = route ? '?route=' + encodeURIComponent(route) : '';
        const res = await fetch('/api/v1/public/buses/live' + qs, { cache: 'no-store' });
        if (res.ok) apply((await res.json()).buses);
      } catch { /* keep the last positions on a network error */ }
    }, refreshMs) : null;

    return () => {
      cancelAnimationFrame(frame);
      if (timer) clearInterval(timer);
      for (const t of store.values()) t.sprite.marker.remove();
      store.clear();
    };
  }, [map, initial, refreshMs, route]);

  return null;
}

// ---------- Demo mode: the server's simulated buses and trains ----------
// The simulation runs on the server (lib/demo-runner.ts), so the Smart Go app and the
// passenger web show exactly these vehicles too. This layer draws what the server reports
// and glides each vehicle between reports.

type DemoPoll = DemoState & { at: number };

function DemoLayer({ poll, area }: { poll: DemoPoll | null; area: Area }) {
  const map = useMap();
  const scene = poll?.scene ?? null;
  const boundsRef = useRef(new Map<Area, L.LatLngBounds>());
  const sprites = useRef(new Map<string, { cars: Sprite[]; from: [number, number, number][]; to: [number, number, number][]; t0: number }>());
  const lastScene = useRef<DemoScene | null>(null);

  // Route and rail lines, drawn when a scene arrives.
  useEffect(() => {
    if (!scene) return;
    lastScene.current = scene;
    const layers: L.Layer[] = [];
    const bounds = new Map<Area, L.LatLngBounds>();
    const extend = (a: Area, b: L.LatLngBounds) => {
      const cur = bounds.get(a);
      bounds.set(a, cur ? cur.extend(b) : L.latLngBounds(b.getSouthWest(), b.getNorthEast()));
    };
    for (const rail of scene.rails) {
      const bed = L.polyline(rail.line, { color: '#57534e', weight: 7, opacity: 0.55 }).addTo(map);
      const ties = L.polyline(rail.line, { color: '#f5f5f4', weight: 3, opacity: 0.9, dashArray: '2 6' }).addTo(map);
      bed.bindTooltip(esc(rail.name), { sticky: true });
      layers.push(bed, ties);
      for (const st of rail.stations) {
        layers.push(L.circleMarker([st.lat, st.lng], { radius: 5, color: '#fff', weight: 2, fillColor: rail.color, fillOpacity: 1 })
          .bindTooltip(esc(st.name) + ' station').addTo(map));
      }
      extend(rail.area, bed.getBounds());
    }
    for (const r of scene.routes) {
      const pl = L.polyline(r.line, { color: r.color, weight: 6, opacity: 0.35, lineCap: 'round' }).addTo(map);
      pl.bindTooltip(`Route ${esc(r.number)} · ${esc(r.name)}`, { sticky: true });
      layers.push(pl);
      extend(r.area, pl.getBounds());
    }
    boundsRef.current = bounds;
    const b = bounds.get(area);
    if (b) map.fitBounds(b, { padding: [30, 30] });
    return () => layers.forEach((l) => l.remove());
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [scene, map]);

  // Vehicles: start a 1 s glide to every new report.
  useEffect(() => {
    const store = sprites.current;
    const vehicles = poll?.running ? poll.vehicles : [];
    const now = performance.now();
    const seen = new Set<string>();
    for (const v of vehicles) {
      seen.add(v.id);
      const target: [number, number, number][] = v.kind === 'train' && v.cars ? v.cars : [[v.lat, v.lng, v.heading]];
      let s = store.get(v.id);
      if (!s) {
        const cars: Sprite[] = [];
        if (v.kind === 'bus') {
          cars.push(createSprite(map, { lat: v.lat, lng: v.lng }, busTopSvg((v.variant ?? 'ctb') as BusVariant), v.heading));
        } else {
          // Last coach first so the engine draws on top.
          for (let i = target.length - 1; i >= 0; i--) {
            cars[i] = createSprite(map, { lat: target[i][0], lng: target[i][1] }, i === 0 ? trainEngineTopSvg() : trainCoachTopSvg(), target[i][2], 'train-rot', i === 0);
          }
        }
        s = { cars, from: target, to: target, t0: now };
        store.set(v.id, s);
      } else {
        s.from = s.cars.map((c) => {
          const ll = c.marker.getLatLng();
          return [ll.lat, ll.lng, c.shownHeading] as [number, number, number];
        });
        s.to = target;
        s.t0 = now;
      }
      const status = v.state === 'at_stop' ? `Stopped at ${esc(v.nextStop)}` : `${Math.round(v.speed * 3.6)} km/h · next ${esc(v.nextStop)}`;
      const title = v.kind === 'bus' ? `${esc(v.label)} · ${esc(v.id)}` : `${esc(v.id)} · ${esc(v.label)}`;
      s.cars[0].marker.setTooltipContent(`<strong>${title}</strong><br>${status}`);
    }
    for (const [id, s] of store) {
      if (!seen.has(id)) { s.cars.forEach((c) => c.marker.remove()); store.delete(id); }
    }
  }, [poll, map]);

  useEffect(() => {
    let frame = 0;
    const loop = (now: number) => {
      for (const s of sprites.current.values()) {
        const k = Math.min(1, (now - s.t0) / 1000);
        s.cars.forEach((car, i) => {
          const a = s.from[i] ?? s.to[i];
          const b = s.to[i];
          if (!b) return;
          const p = lerp({ lat: a[0], lng: a[1] }, { lat: b[0], lng: b[1] }, k);
          car.marker.setLatLng([p.lat, p.lng]);
          turn(car, b[2], 0.25);
        });
      }
      frame = requestAnimationFrame(loop);
    };
    frame = requestAnimationFrame(loop);
    const store = sprites.current;
    return () => {
      cancelAnimationFrame(frame);
      store.forEach((s) => s.cars.forEach((c) => c.marker.remove()));
      store.clear();
    };
  }, []);

  useEffect(() => {
    const b = boundsRef.current.get(area);
    if (b) map.flyToBounds(b, { padding: [30, 30], duration: 1.2 });
  }, [area, map]);

  return null;
}

/** Polls the server's demo once a second; the first poll also brings the route lines. */
function useDemo(enabled: boolean) {
  const [poll, setPoll] = useState<DemoPoll | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const needScene = useRef(true);

  useEffect(() => {
    if (!enabled) return;
    let stop = false;
    const tick = async () => {
      try {
        const res = await fetch('/api/admin/demo' + (needScene.current ? '?scene=1' : ''), { cache: 'no-store' });
        if (!res.ok) return;
        const state = (await res.json()) as DemoState;
        if (stop) return;
        if (state.scene) needScene.current = false;
        if (!state.running) needScene.current = true;
        setPoll({ ...state, at: Date.now() });
      } catch { /* keep the last state on a network error */ }
    };
    void tick();
    const timer = setInterval(tick, 1000);
    return () => { stop = true; clearInterval(timer); };
  }, [enabled]);

  async function send(action: 'start' | 'stop' | 'speed', speed?: number) {
    setBusy(true);
    setMessage(action === 'start' ? 'Loading roads and rails…' : '');
    try {
      const res = await fetch('/api/admin/demo', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action, speed }),
      });
      const data = await res.json();
      if (!res.ok) { setMessage(data.error ?? 'Something went wrong.'); return; }
      if (data.scene) needScene.current = false;
      setPoll({ ...(data as DemoState), at: Date.now() });
      setMessage('');
    } catch {
      setMessage('No connection to the admin server.');
    } finally {
      setBusy(false);
    }
  }

  return { poll, busy, message, send };
}

// ---------- Map ----------

export default function LiveMap({ initial, refreshMs, route, height = '100%', demo = false }: {
  initial: LivePosition[];
  refreshMs?: number;
  route?: string;
  height?: string;
  demo?: boolean;
}) {
  const [area, setArea] = useState<Area>('colombo');
  const { poll, busy, message, send } = useDemo(demo);
  const running = Boolean(poll?.running);
  const buses = poll?.vehicles.filter((v) => v.kind === 'bus').length ?? 0;
  const trains = poll?.vehicles.filter((v) => v.kind === 'train').length ?? 0;

  return (
    <div className="relative h-full" style={{ height }}>
      <MapContainer center={[6.88, 79.88]} zoom={13} style={{ height: '100%', width: '100%', borderRadius: '1.25rem' }} scrollWheelZoom>
        <TileLayer attribution="&copy; OpenStreetMap contributors" url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png" maxZoom={19} />
        <BusScale />
        {demo
          ? <DemoLayer poll={poll} area={area} />
          : <LiveLayer initial={initial} refreshMs={refreshMs} route={route} />}
      </MapContainer>

      {demo && (
        <div className="absolute bottom-8 left-3 right-3 z-[1000] flex flex-wrap items-center gap-2 rounded-2xl border border-line bg-card/95 p-2 text-sm shadow-lg sm:right-auto">
          <button type="button" disabled={busy || poll?.starting}
            onClick={() => send(running ? 'stop' : 'start', poll?.speed ?? 1)}
            className={`h-9 rounded-xl px-4 font-bold disabled:opacity-60 ${running ? 'bg-[var(--red-bg,#fee4e2)] text-[var(--red-fg,#b42318)]' : 'bg-brand text-brand-ink'}`}>
            {busy || poll?.starting ? 'Please wait…' : running ? 'Stop simulation' : 'Start simulation'}
          </button>
          <div className="flex gap-1" role="group" aria-label="Area">
            {AREAS.map((a) => (
              <button key={a.id} type="button" onClick={() => setArea(a.id)} aria-pressed={area === a.id}
                className={`h-9 rounded-xl px-3 font-bold ${area === a.id ? 'bg-ink text-bg' : 'bg-soft text-ink'}`}>
                {a.label}
              </button>
            ))}
          </div>
          {running && (
            <div className="flex gap-1" role="group" aria-label="Simulation speed">
              {[1, 5, 20].map((s) => (
                <button key={s} type="button" disabled={busy} onClick={() => send('speed', s)} aria-pressed={poll?.speed === s}
                  className={`h-9 rounded-xl px-3 font-bold ${poll?.speed === s ? 'bg-brand text-brand-ink' : 'bg-soft text-ink'}`}>
                  {s}×
                </button>
              ))}
            </div>
          )}
          <span className="px-2 font-semibold">
            {message || (running
              ? `${buses} buses · ${trains} trains · ${poll?.sharedWithApp ? 'also in the app ✓' : (poll?.shareError ?? 'connecting to the app…')}`
              : 'Not running. Start it to show these buses and trains here, in the app and on the passenger web.')}
            {poll?.scene?.note ? ' ' + poll.scene.note : ''}
          </span>
        </div>
      )}
    </div>
  );
}
