'use client';

import { useEffect, useRef, useState } from 'react';
import { MapContainer, TileLayer, useMap } from 'react-leaflet';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import type { LivePosition } from '@/lib/queries';
import { bearing, distance, headingAt, lerp, lerpAngle, pointAt, type LatLng } from '@/lib/geo';
import { AREAS, DEMO_RAIL, DEMO_ROUTES, loadRails, loadRoad, Simulation, TRAIN_CARS, type Area } from '@/lib/demo-sim';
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

// ---------- Demo mode: simulated buses on real roads and trains on real rails ----------

function DemoLayer({ speed, area, onStatus }: { speed: number; area: Area; onStatus: (s: string) => void }) {
  const map = useMap();
  const speedRef = useRef(speed);
  speedRef.current = speed;
  const boundsRef = useRef(new Map<Area, L.LatLngBounds>());

  useEffect(() => {
    let cancelled = false;
    let frame = 0;
    const layers: L.Layer[] = [];
    const sprites = new Map<string, Sprite[]>(); // bus: 1 sprite; train: engine + coaches
    const sim = new Simulation();

    onStatus('Loading roads and rails…');
    Promise.all([
      Promise.all(DEMO_ROUTES.map(async (r) => ({ r, ...(await loadRoad(r)) }))),
      loadRails(DEMO_RAIL),
    ]).then(([roads, rails]) => {
      if (cancelled) return;
      const extend = (a: Area, b: L.LatLngBounds) => {
        const cur = boundsRef.current.get(a);
        boundsRef.current.set(a, cur ? cur.extend(b) : L.latLngBounds(b.getSouthWest(), b.getNorthEast()));
      };

      for (const { rail, line } of rails) {
        const latlngs = line.pts.map((p) => [p.lat, p.lng] as [number, number]);
        const bed = L.polyline(latlngs, { color: '#57534e', weight: 7, opacity: 0.55 }).addTo(map);
        const ties = L.polyline(latlngs, { color: '#f5f5f4', weight: 3, opacity: 0.9, dashArray: '2 6' }).addTo(map);
        bed.bindTooltip(esc(rail.name), { sticky: true });
        layers.push(bed, ties);
        for (const st of rail.stations) {
          const dot = L.circleMarker([st.lat, st.lng], { radius: 5, color: '#fff', weight: 2, fillColor: rail.color, fillOpacity: 1 })
            .bindTooltip(esc(st.name) + ' station').addTo(map);
          layers.push(dot);
        }
        extend(rail.area, bed.getBounds());
        sim.addRail(rail, line);
      }
      for (const { r, line } of roads) {
        const pl = L.polyline(line.pts.map((p) => [p.lat, p.lng] as [number, number]), {
          color: r.color, weight: 6, opacity: 0.35, lineCap: 'round',
        }).addTo(map);
        pl.bindTooltip(`Route ${esc(r.number)} · ${esc(r.name)}`, { sticky: true });
        layers.push(pl);
        extend(r.area, pl.getBounds());
        sim.addRoute(r, line);
      }

      for (const v of sim.vehicles) {
        if (v.kind === 'bus') {
          sprites.set(v.id, [createSprite(map, v.pos, busTopSvg(v.variant!), v.heading)]);
        } else {
          // Last coach first so the engine draws on top.
          const cars: Sprite[] = [];
          for (let i = TRAIN_CARS - 1; i >= 0; i--) {
            cars[i] = createSprite(map, v.pos, i === 0 ? trainEngineTopSvg() : trainCoachTopSvg(), v.heading, 'train-rot', i === 0);
          }
          sprites.set(v.id, cars);
        }
      }

      const b = boundsRef.current.get(area);
      if (b) map.fitBounds(b, { padding: [30, 30] });
      const roadOk = roads.every((x) => x.onRoad);
      const railOk = rails.every((x) => x.onRails);
      onStatus(roadOk && railOk
        ? `${sim.vehicles.filter((v) => v.kind === 'bus').length} buses · ${sim.vehicles.filter((v) => v.kind === 'train').length} trains`
        : `${roadOk ? '' : 'Road router unreachable. '}${railOk ? '' : 'Rail data unreachable – straight lines between stations.'}`.trim());

      let last = performance.now();
      let tooltipAt = 0;
      const loop = (now: number) => {
        const dt = Math.min(0.1, (now - last) / 1000) * speedRef.current;
        last = now;

        // Space train cars so they touch on screen at the current zoom.
        const zoom = map.getZoom();
        const mpp = (156543.03392 * Math.cos((map.getCenter().lat * Math.PI) / 180)) / 2 ** zoom;
        const spacing = carWidth(zoom) * CAR_RATIO * mpp * 1.0;
        sim.carSpacingM = spacing;
        sim.step(dt);

        const refreshTips = now - tooltipAt > 500;
        if (refreshTips) tooltipAt = now;
        for (const v of sim.vehicles) {
          const cars = sprites.get(v.id)!;
          if (v.kind === 'bus') {
            cars[0].marker.setLatLng([v.pos.lat, v.pos.lng]);
            turn(cars[0], v.heading, 0.25);
          } else {
            cars.forEach((car, i) => {
              const d = v.d - i * spacing;
              const p = pointAt(v.line, d);
              car.marker.setLatLng([p.lat, p.lng]);
              turn(car, headingAt(v.line, d, Math.max(4, spacing * 0.4)), 0.35);
            });
          }
          if (refreshTips) {
            const status = v.state === 'at_stop' ? `Stopped at ${esc(v.nextStop)}` : `${Math.round(v.speed * 3.6)} km/h · next ${esc(v.nextStop)}`;
            const title = v.kind === 'bus' ? `${esc(v.label)} · ${esc(v.id)}` : `${esc(v.id)} · ${esc(v.label)}`;
            cars[0].marker.setTooltipContent(`<strong>${title}</strong><br>${status}`);
          }
        }
        frame = requestAnimationFrame(loop);
      };
      frame = requestAnimationFrame(loop);
    });

    return () => {
      cancelled = true;
      cancelAnimationFrame(frame);
      layers.forEach((l) => l.remove());
      sprites.forEach((list) => list.forEach((s) => s.marker.remove()));
    };
    // The scene loads once; area changes only move the camera (below).
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [map, onStatus]);

  useEffect(() => {
    const b = boundsRef.current.get(area);
    if (b) map.flyToBounds(b, { padding: [30, 30], duration: 1.2 });
  }, [area, map]);

  return null;
}

// ---------- Map ----------

export default function LiveMap({ initial, refreshMs, route, height = '100%', demo = false }: {
  initial: LivePosition[];
  refreshMs?: number;
  route?: string;
  height?: string;
  demo?: boolean;
}) {
  const [speed, setSpeed] = useState(1);
  const [area, setArea] = useState<Area>('colombo');
  const [status, setStatus] = useState('');

  return (
    <div className="relative h-full" style={{ height }}>
      <MapContainer center={[6.88, 79.88]} zoom={13} style={{ height: '100%', width: '100%', borderRadius: '1.25rem' }} scrollWheelZoom>
        <TileLayer attribution="&copy; OpenStreetMap contributors" url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png" maxZoom={19} />
        <BusScale />
        {demo
          ? <DemoLayer speed={speed} area={area} onStatus={setStatus} />
          : <LiveLayer initial={initial} refreshMs={refreshMs} route={route} />}
      </MapContainer>

      {demo && (
        <div className="absolute bottom-8 left-3 right-3 z-[1000] flex flex-wrap items-center gap-2 rounded-2xl border border-line bg-card/95 p-2 text-sm shadow-lg sm:right-auto">
          <div className="flex gap-1" role="group" aria-label="Area">
            {AREAS.map((a) => (
              <button key={a.id} type="button" onClick={() => setArea(a.id)} aria-pressed={area === a.id}
                className={`h-9 rounded-xl px-3 font-bold ${area === a.id ? 'bg-ink text-bg' : 'bg-soft text-ink'}`}>
                {a.label}
              </button>
            ))}
          </div>
          <div className="flex gap-1" role="group" aria-label="Simulation speed">
            {[1, 5, 20].map((s) => (
              <button key={s} type="button" onClick={() => setSpeed(s)} aria-pressed={speed === s}
                className={`h-9 rounded-xl px-3 font-bold ${speed === s ? 'bg-brand text-brand-ink' : 'bg-soft text-ink'}`}>
                {s}×
              </button>
            ))}
          </div>
          <span className="px-2 font-semibold">{status}</span>
        </div>
      )}
    </div>
  );
}
