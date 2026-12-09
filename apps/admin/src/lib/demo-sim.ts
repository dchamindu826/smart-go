// Demo simulation: buses on real roads (OSRM) and trains on real rails (OpenStreetMap),
// slowing down and stopping at stops/stations, then turning back at the end of the line.
// All routes, stations and vehicles here are SAMPLE data. Coordinates are approximate.
import { buildLine, headingAt, pointAt, projectDistance, reverseLine, type LatLng, type Line } from './geo';
import { loadRailGraph, railLine, type BBox } from './rail';
import type { BusVariant } from '@/components/bus-art';

export type Area = 'colombo' | 'hatton';
export const AREAS: { id: Area; label: string }[] = [
  { id: 'colombo', label: 'Colombo' },
  { id: 'hatton', label: 'Hatton' },
];

type Stop = LatLng & { name: string };

export type DemoRoute = {
  number: string;
  name: string;
  area: Area;
  color: string;
  stops: Stop[];
  haltEveryM?: number; // extra unnamed halts between the named stops
  buses: { regNo: string; variant: BusVariant }[];
};

export type DemoRailLine = {
  name: string;
  area: Area;
  color: string;
  bbox: BBox;
  stations: Stop[];
  trains: { name: string }[];
};

export const DEMO_ROUTES: DemoRoute[] = [
  {
    number: '138', name: 'Maharagama – Pettah', area: 'colombo', color: '#d92d20',
    stops: [
      { name: 'Maharagama', lat: 6.8480, lng: 79.9265 },
      { name: 'Navinna', lat: 6.8535, lng: 79.9175 },
      { name: 'Delkanda', lat: 6.8625, lng: 79.9035 },
      { name: 'Nugegoda', lat: 6.8721, lng: 79.8890 },
      { name: 'Kirulapone', lat: 6.8790, lng: 79.8770 },
      { name: 'Thimbirigasyaya', lat: 6.8930, lng: 79.8705 },
      { name: 'Town Hall', lat: 6.9160, lng: 79.8640 },
      { name: 'Pettah', lat: 6.9355, lng: 79.8500 },
    ],
    buses: [
      { regNo: 'NB-4521', variant: 'ctb' }, { regNo: 'NC-2210', variant: 'pvt' },
      { regNo: 'NB-4522', variant: 'ctb' }, { regNo: 'NC-2290', variant: 'pvt' },
    ],
  },
  {
    number: '100', name: 'Moratuwa – Pettah', area: 'colombo', color: '#2453e6',
    stops: [
      { name: 'Moratuwa', lat: 6.7730, lng: 79.8820 },
      { name: 'Rawathawatta', lat: 6.7880, lng: 79.8790 },
      { name: 'Ratmalana', lat: 6.8190, lng: 79.8710 },
      { name: 'Mount Lavinia', lat: 6.8380, lng: 79.8650 },
      { name: 'Dehiwala', lat: 6.8510, lng: 79.8640 },
      { name: 'Wellawatte', lat: 6.8740, lng: 79.8600 },
      { name: 'Bambalapitiya', lat: 6.8900, lng: 79.8560 },
      { name: 'Kollupitiya', lat: 6.9110, lng: 79.8490 },
      { name: 'Pettah', lat: 6.9355, lng: 79.8500 },
    ],
    buses: [
      { regNo: 'NB-5101', variant: 'ctb' }, { regNo: 'NC-3301', variant: 'pvt-ac' },
      { regNo: 'NB-5102', variant: 'ctb' }, { regNo: 'NC-2211', variant: 'pvt' },
    ],
  },
  {
    number: '120', name: 'Piliyandala – Pettah', area: 'colombo', color: '#0e9384',
    stops: [
      { name: 'Piliyandala', lat: 6.8014, lng: 79.9227 },
      { name: 'Boralesgamuwa', lat: 6.8406, lng: 79.9013 },
      { name: 'Kohuwala', lat: 6.8667, lng: 79.8848 },
      { name: 'Kirulapone', lat: 6.8790, lng: 79.8770 },
      { name: 'Town Hall', lat: 6.9160, lng: 79.8640 },
      { name: 'Pettah', lat: 6.9355, lng: 79.8500 },
    ],
    buses: [{ regNo: 'NB-4610', variant: 'ctb-ac' }, { regNo: 'NB-4530', variant: 'ctb' }, { regNo: 'NC-3302', variant: 'pvt-ac' }],
  },
  {
    number: 'HTN', name: 'Hatton – Nuwara Eliya', area: 'hatton', color: '#7a5af8',
    stops: [
      { name: 'Hatton', lat: 6.8915, lng: 80.5955 },
      { name: 'Talawakele', lat: 6.9368, lng: 80.6595 },
      { name: 'Nuwara Eliya', lat: 6.9708, lng: 80.7829 },
    ],
    haltEveryM: 2500,
    buses: [{ regNo: 'NB-7101', variant: 'ctb' }, { regNo: 'NC-7202', variant: 'pvt' }, { regNo: 'NB-7103', variant: 'ctb' }],
  },
];

export const DEMO_RAIL: DemoRailLine[] = [
  {
    name: 'Coast Line', area: 'colombo', color: '#f79009', bbox: [6.76, 79.84, 6.94, 79.89],
    stations: [
      { name: 'Colombo Fort', lat: 6.9337, lng: 79.8500 },
      { name: 'Kollupitiya', lat: 6.9106, lng: 79.8478 },
      { name: 'Bambalapitiya', lat: 6.8936, lng: 79.8530 },
      { name: 'Wellawatte', lat: 6.8747, lng: 79.8572 },
      { name: 'Dehiwala', lat: 6.8513, lng: 79.8619 },
      { name: 'Mount Lavinia', lat: 6.8382, lng: 79.8636 },
      { name: 'Ratmalana', lat: 6.8180, lng: 79.8710 },
      { name: 'Moratuwa', lat: 6.7745, lng: 79.8820 },
    ],
    trains: [{ name: 'Coast Line Express' }, { name: 'Coast Line Local' }],
  },
  {
    name: 'Up-country Line', area: 'hatton', color: '#f79009', bbox: [6.86, 80.57, 6.98, 80.78],
    stations: [
      { name: 'Hatton', lat: 6.8907, lng: 80.5953 },
      { name: 'Kotagala', lat: 6.9225, lng: 80.6280 },
      { name: 'Talawakele', lat: 6.9374, lng: 80.6578 },
      { name: 'Nanu Oya', lat: 6.9440, lng: 80.7400 },
    ],
    trains: [{ name: 'Up-country Express' }],
  },
];

export const TRAIN_CARS = 7; // 1 engine + 6 coaches

/** Road geometry through all stops. Falls back to straight lines if the router is unreachable. */
export async function loadRoad(route: DemoRoute): Promise<{ line: Line; onRoad: boolean }> {
  const coords = route.stops.map((s) => `${s.lng},${s.lat}`).join(';');
  try {
    const res = await fetch(`https://router.project-osrm.org/route/v1/driving/${coords}?overview=full&geometries=geojson`);
    const data = await res.json();
    const pts: LatLng[] = data.routes[0].geometry.coordinates.map(([lng, lat]: [number, number]) => ({ lat, lng }));
    if (pts.length > 1) return { line: buildLine(pts), onRoad: true };
  } catch { /* use the fallback below */ }
  return { line: buildLine(route.stops), onRoad: false };
}

/** Rail geometry for every demo line, from one OpenStreetMap request. */
export async function loadRails(lines: DemoRailLine[]) {
  const graph = await loadRailGraph(lines.map((l) => l.bbox));
  return lines.map((l) => ({ rail: l, ...railLine(graph, l.stations) }));
}

// ---------- Vehicles ----------

type Motion = { accel: number; brake: number; cruise: [number, number]; dwell: [number, number] };
const BUS: Motion = { accel: 1.1, brake: 1.4, cruise: [7, 14], dwell: [5, 12] };
const TRAIN: Motion = { accel: 0.45, brake: 0.7, cruise: [14, 22], dwell: [20, 35] };

export type SimVehicle = {
  kind: 'bus' | 'train';
  id: string;
  label: string;       // route number or line name
  variant?: BusVariant;
  area: Area;
  line: Line;
  d: number;           // metres along the line (bus position / train engine position)
  pos: LatLng;
  heading: number;
  speed: number;       // m/s
  nextStop: string;
  state: 'moving' | 'at_stop';
};

type Internal = SimVehicle & {
  motion: Motion;
  stopDist: number[];
  stopNames: string[];
  stopIdx: number;
  cruise: number;
  dwellLeft: number;
  cruiseTimer: number;
};

const rand = ([a, b]: [number, number]) => a + Math.random() * (b - a);

/** Stop distances along a line, with optional unnamed halts in between. */
function stopsAlong(line: Line, stops: Stop[], haltEveryM?: number) {
  const named = stops.map((s) => ({ d: projectDistance(line, s), name: s.name }));
  if (!haltEveryM) return named;
  const all = [...named];
  for (let i = 1; i < named.length; i++) {
    const gap = named[i].d - named[i - 1].d;
    const n = Math.floor(gap / haltEveryM);
    for (let k = 1; k < n; k++) all.push({ d: named[i - 1].d + (gap * k) / n, name: 'Halt' });
  }
  return all.sort((a, b) => a.d - b.d);
}

export class Simulation {
  private items: Internal[] = [];
  /** Distance between train cars in metres; the renderer updates it so cars touch at any zoom. */
  carSpacingM = 40;

  private add(base: Omit<Internal, 'pos' | 'heading' | 'nextStop' | 'state' | 'stopIdx' | 'speed' | 'cruise' | 'dwellLeft' | 'cruiseTimer'>) {
    const found = base.stopDist.findIndex((sd) => sd > base.d + 1);
    this.items.push({
      ...base,
      stopIdx: found === -1 ? base.stopDist.length : Math.max(1, found),
      pos: pointAt(base.line, base.d), heading: headingAt(base.line, base.d),
      speed: rand(base.motion.cruise) * 0.6, cruise: rand(base.motion.cruise),
      dwellLeft: 0, cruiseTimer: 5 + Math.random() * 6, nextStop: '', state: 'moving',
    });
  }

  addRoute(route: DemoRoute, line: Line) {
    const back = reverseLine(line);
    const fwd = stopsAlong(line, route.stops, route.haltEveryM);
    const bwd = stopsAlong(back, [...route.stops].reverse(), route.haltEveryM);
    route.buses.forEach((b, i) => {
      const forward = i % 2 === 0;
      const stops = forward ? fwd : bwd;
      const l = forward ? line : back;
      this.add({
        kind: 'bus', id: b.regNo, label: route.number, variant: b.variant, area: route.area, motion: BUS,
        line: l, d: (l.total * (i + 0.5)) / route.buses.length,
        stopDist: stops.map((s) => s.d), stopNames: stops.map((s) => s.name),
      });
    });
  }

  addRail(rail: DemoRailLine, line: Line) {
    const back = reverseLine(line);
    const fwd = stopsAlong(line, rail.stations);
    const bwd = stopsAlong(back, [...rail.stations].reverse());
    rail.trains.forEach((t, i) => {
      const forward = i % 2 === 0;
      const stops = forward ? fwd : bwd;
      const l = forward ? line : back;
      // Start just after a station, far enough along for the whole train to fit.
      const start = Math.max(stops[Math.min(1 + i * 2, stops.length - 2)].d + 5, this.carSpacingM * TRAIN_CARS);
      this.add({
        kind: 'train', id: t.name, label: rail.name, area: rail.area, motion: TRAIN,
        line: l, d: Math.min(start, l.total - 1),
        stopDist: stops.map((s) => s.d), stopNames: stops.map((s) => s.name),
      });
    });
  }

  /** Turn round at the end of the line without the vehicle jumping. */
  private reverse(v: Internal) {
    const back = reverseLine(v.line);
    const n = v.stopNames.length;
    v.stopDist = v.stopNames.map((_, i) => back.total - v.stopDist[n - 1 - i]);
    v.stopNames = [...v.stopNames].reverse();
    // A train's last car becomes the front, so the engine starts one train-length in.
    v.d = v.kind === 'train' ? Math.min(back.total, this.carSpacingM * (TRAIN_CARS - 1)) : 0;
    v.line = back;
    v.stopIdx = v.stopDist.findIndex((sd) => sd > v.d + 1);
    if (v.stopIdx === -1) v.stopIdx = n;
  }

  /** Advance the simulation by dt seconds. */
  step(dt: number) {
    for (const v of this.items) {
      const m = v.motion;
      if (v.dwellLeft > 0) {
        v.dwellLeft -= dt;
        v.state = 'at_stop';
        if (v.dwellLeft <= 0) v.stopIdx++;
        continue;
      }
      if (v.stopIdx >= v.stopDist.length) this.reverse(v);
      v.state = 'moving';
      v.cruiseTimer -= dt;
      if (v.cruiseTimer <= 0) { v.cruise = rand(m.cruise); v.cruiseTimer = 5 + Math.random() * 8; }

      const toStop = v.stopDist[v.stopIdx] - v.d;
      const brakingDistance = (v.speed * v.speed) / (2 * m.brake) + 3;
      const target = toStop <= brakingDistance ? 0 : v.cruise;
      v.speed = target > v.speed ? Math.min(target, v.speed + m.accel * dt) : Math.max(target, v.speed - m.brake * dt);
      if (toStop < 4 && v.speed < 1.5) {
        v.speed = 0;
        v.d = v.stopDist[v.stopIdx];
        v.dwellLeft = rand(m.dwell);
      } else {
        v.d = Math.min(v.line.total, v.d + Math.max(v.speed, 0.8) * dt);
      }
      v.pos = pointAt(v.line, v.d);
      v.heading = headingAt(v.line, v.d);
      v.nextStop = v.stopNames[Math.min(v.stopIdx, v.stopNames.length - 1)];
    }
  }

  get vehicles(): SimVehicle[] {
    return this.items;
  }
}
