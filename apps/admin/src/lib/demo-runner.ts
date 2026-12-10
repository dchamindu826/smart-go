import 'server-only';
// Runs the demo simulation on the admin web's server, not in a browser, so it keeps going
// with no page open and every screen sees the same buses and trains: the admin Live map,
// the Smart Go app and the passenger web (through the live tracking server, server.js).
import { headingAt, pointAt } from './geo';
import { loadGeometry, toPts } from './demo-geometry';
import { Simulation, TRAIN_CARS, type Area } from './demo-sim';

/** Metres between train cars (a coach is about 20 m long). */
const CAR_SPACING_M = 22;
/** The demo stops by itself after this long, so it is never left running by mistake. */
const MAX_RUN_MS = 2 * 60 * 60 * 1000;
const STEP_MS = 250;
const SEND_EVERY_MS = 2000;

export type DemoScene = {
  routes: { number: string; name: string; color: string; area: Area; line: [number, number][] }[];
  rails: { name: string; color: string; area: Area; line: [number, number][]; stations: { name: string; lat: number; lng: number }[] }[];
  note: string;
};

export type DemoVehicle = {
  id: string;
  kind: 'bus' | 'train';
  label: string;
  variant?: string;
  lat: number;
  lng: number;
  heading: number;
  speed: number;
  state: 'moving' | 'at_stop';
  nextStop: string;
  /** Trains: every car from the engine back, as [lat, lng, heading]. */
  cars?: [number, number, number][];
};

export type DemoState = {
  running: boolean;
  starting: boolean;
  speed: number;
  startedAt: string | null;
  stopsAt: string | null;
  sharedWithApp: boolean;
  shareError: string | null;
  scene: DemoScene | null;
  vehicles: DemoVehicle[];
};

type Runner = {
  sim: Simulation;
  scene: DemoScene;
  speed: number;
  startedAt: number;
  stepTimer: ReturnType<typeof setInterval>;
  sendTimer: ReturnType<typeof setInterval>;
  shareError: string | null;
  shared: boolean;
};

// Kept on globalThis so it survives Next.js loading this module more than once.
const g = globalThis as unknown as { __smartGoDemo?: Runner | null; __smartGoDemoStarting?: Promise<void> | null };

/** Same rule as the live server: letters, digits, _ and -, at most 20 characters. */
export const shareId = (id: string) => id.replace(/[^A-Za-z0-9_-]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 20);

function liveServer() {
  const url = (process.env.LIVE_SERVER_URL ?? '').trim().replace(/\/+$/, '');
  const key = (process.env.LIVE_BRIDGE_KEY ?? '').trim();
  return url && key.length >= 16 ? { url, key } : null;
}

function snapshot(sim: Simulation): DemoVehicle[] {
  return sim.vehicles.map((v) => {
    const base: DemoVehicle = {
      id: shareId(v.id),
      kind: v.kind,
      label: v.label,
      variant: v.variant,
      lat: v.pos.lat,
      lng: v.pos.lng,
      heading: v.heading,
      speed: v.speed,
      state: v.state,
      nextStop: v.nextStop,
    };
    if (v.kind === 'train') {
      base.cars = Array.from({ length: TRAIN_CARS }, (_, i) => {
        const d = Math.max(0, v.d - i * CAR_SPACING_M);
        const p = pointAt(v.line, d);
        return [p.lat, p.lng, headingAt(v.line, d, CAR_SPACING_M * 0.4)] as [number, number, number];
      });
    }
    return base;
  });
}

async function share(runner: Runner) {
  const target = liveServer();
  if (!target) {
    runner.shared = false;
    runner.shareError = 'Not shown in the app: set LIVE_SERVER_URL and LIVE_BRIDGE_KEY in .env';
    return;
  }
  const vehicles = snapshot(runner.sim).map((v) => ({
    id: v.id,
    kind: v.kind,
    // The app shows buses by route number and trains by line name.
    label: v.kind === 'bus' ? v.label : v.label.replace(/ Line$/, ''),
    lat: v.lat,
    lng: v.lng,
    speed: Math.round(v.speed * 10) / 10,
    heading: v.state === 'moving' ? Math.round(v.heading) : undefined,
  }));
  try {
    const res = await fetch(target.url + '/api/bridge/demo', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Bridge-Key': target.key },
      body: JSON.stringify({ vehicles }),
      signal: AbortSignal.timeout(5000),
    });
    runner.shared = res.ok;
    runner.shareError = res.ok ? null : res.status === 401
      ? 'The live server refused the key: LIVE_BRIDGE_KEY must match on both'
      : `The live server answered HTTP ${res.status}`;
  } catch (e) {
    runner.shared = false;
    runner.shareError = 'The live server is not reachable at ' + target.url + (e instanceof Error ? ` (${e.message})` : '');
  }
}

export async function startDemo(speed = 1): Promise<void> {
  const running = g.__smartGoDemo;
  if (running) {
    running.speed = speed;
    return;
  }
  if (g.__smartGoDemoStarting) return g.__smartGoDemoStarting;

  g.__smartGoDemoStarting = (async () => {
    const { roads, rails, railError } = await loadGeometry();
    const sim = new Simulation();
    sim.carSpacingM = CAR_SPACING_M;
    // A train runs only on track that was found, never across open ground or the sea.
    for (const { rail, line } of rails) if (line) sim.addRail(rail, line);
    for (const { r, line } of roads) sim.addRoute(r, line);

    const roadOk = roads.every((x) => x.onRoad);
    const noTrack = rails.filter((x) => !x.line).map((x) => x.rail.name);
    const scene: DemoScene = {
      routes: roads.map(({ r, line }) => ({
        number: r.number, name: r.name, color: r.color, area: r.area,
        line: toPts(line),
      })),
      rails: rails.filter((x) => x.line).map(({ rail, line }) => ({
        name: rail.name, color: rail.color, area: rail.area, stations: rail.stations,
        line: toPts(line!),
      })),
      note: [
        roadOk ? '' : 'Road router unreachable: straight lines between stops.',
        noTrack.length
          ? `No trains on ${noTrack.join(', ')}: rail data could not be downloaded (${railError}). Run "npm run demo:map" in apps/admin, then restart the demo.`
          : '',
      ].filter(Boolean).join(' '),
    };

    const runner: Runner = {
      sim, scene, speed, startedAt: Date.now(), shareError: null, shared: false,
      stepTimer: setInterval(() => {
        sim.step((STEP_MS / 1000) * runner.speed);
        if (Date.now() - runner.startedAt > MAX_RUN_MS) void stopDemo();
      }, STEP_MS),
      sendTimer: setInterval(() => void share(runner), SEND_EVERY_MS),
    };
    g.__smartGoDemo = runner;
    void share(runner);
  })().finally(() => {
    g.__smartGoDemoStarting = null;
  });
  return g.__smartGoDemoStarting;
}

export async function stopDemo(): Promise<void> {
  const runner = g.__smartGoDemo;
  if (!runner) return;
  clearInterval(runner.stepTimer);
  clearInterval(runner.sendTimer);
  g.__smartGoDemo = null;
  const target = liveServer();
  if (target) {
    // Take the demo vehicles off the app and the passenger web at once.
    await fetch(target.url + '/api/bridge/demo/stop', {
      method: 'POST',
      headers: { 'X-Bridge-Key': target.key },
      signal: AbortSignal.timeout(5000),
    }).catch(() => undefined);
  }
}

export function demoState(withScene: boolean): DemoState {
  const runner = g.__smartGoDemo;
  if (!runner) {
    return {
      running: false, starting: Boolean(g.__smartGoDemoStarting), speed: 1, startedAt: null, stopsAt: null,
      sharedWithApp: false, shareError: liveServer() ? null : 'Not shown in the app: set LIVE_SERVER_URL and LIVE_BRIDGE_KEY in .env',
      scene: null, vehicles: [],
    };
  }
  return {
    running: true,
    starting: false,
    speed: runner.speed,
    startedAt: new Date(runner.startedAt).toISOString(),
    stopsAt: new Date(runner.startedAt + MAX_RUN_MS).toISOString(),
    sharedWithApp: runner.shared,
    shareError: runner.shareError,
    scene: withScene ? runner.scene : null,
    vehicles: snapshot(runner.sim),
  };
}
