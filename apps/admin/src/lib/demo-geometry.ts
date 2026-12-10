// Road and rail shapes for the demo simulation. They come from public map servers
// (OSRM for roads, OpenStreetMap Overpass for rails), which are often busy, so every
// shape found is kept:
//   data/demo-geometry.json   - committed to the repo (made by `npm run demo:map`)
//   .cache/demo-geometry.json - saved by the server after a good download
// A shape missing from both is downloaded when the demo starts.
import { mkdir, readFile, writeFile } from 'fs/promises';
import path from 'path';
import { buildLine, type Line } from './geo';
import { DEMO_RAIL, DEMO_ROUTES, loadRail, loadRoad, type DemoRailLine, type DemoRoute } from './demo-sim';
import { lastRailError } from './rail';

type Pts = [number, number][];
export type Geometry = { roads: Record<string, Pts>; rails: Record<string, Pts> };

export const REPO_FILE = path.join(process.cwd(), 'data', 'demo-geometry.json');
export const CACHE_FILE = path.join(process.cwd(), '.cache', 'demo-geometry.json');

export async function read(file: string): Promise<Geometry> {
  try {
    const data = JSON.parse(await readFile(file, 'utf8')) as Partial<Geometry>;
    return { roads: data.roads ?? {}, rails: data.rails ?? {} };
  } catch {
    return { roads: {}, rails: {} };
  }
}

export async function save(file: string, geometry: Geometry) {
  await mkdir(path.dirname(file), { recursive: true });
  await writeFile(file, JSON.stringify(geometry));
}

const usable = (pts?: Pts) => Array.isArray(pts) && pts.length > 1;
export const toLine = (pts: Pts): Line => buildLine(pts.map(([lat, lng]) => ({ lat, lng })));
export const toPts = (line: Line): Pts =>
  line.pts.map((p) => [Math.round(p.lat * 1e6) / 1e6, Math.round(p.lng * 1e6) / 1e6]);

export type LoadedGeometry = {
  roads: { r: DemoRoute; line: Line; onRoad: boolean }[];
  rails: { rail: DemoRailLine; line: Line | null }[];
  /** Why rail shapes are missing, if any are. */
  railError: string;
};

/**
 * Every demo shape: saved ones first, the rest downloaded (and saved to the cache).
 * With `fresh`, everything is downloaded again and nothing saved is used.
 */
export async function loadGeometry(fresh = false): Promise<LoadedGeometry> {
  const saved: Geometry = fresh ? { roads: {}, rails: {} } : await read(REPO_FILE);
  const cache: Geometry = fresh ? { roads: {}, rails: {} } : await read(CACHE_FILE);
  let added = false;

  const roads = await Promise.all(DEMO_ROUTES.map(async (r) => {
    const pts = usable(saved.roads[r.number]) ? saved.roads[r.number] : cache.roads[r.number];
    if (usable(pts)) return { r, line: toLine(pts), onRoad: true };
    const got = await loadRoad(r);
    if (got.onRoad) { cache.roads[r.number] = toPts(got.line); added = true; }
    return { r, ...got };
  }));

  // One line at a time: the rail servers turn away several requests at once.
  const rails: LoadedGeometry['rails'] = [];
  let railError = '';
  for (const rail of DEMO_RAIL) {
    const pts = usable(saved.rails[rail.name]) ? saved.rails[rail.name] : cache.rails[rail.name];
    if (usable(pts)) { rails.push({ rail, line: toLine(pts) }); continue; }
    const line = await loadRail(rail);
    if (line) { cache.rails[rail.name] = toPts(line); added = true; }
    else railError = lastRailError || 'the track between the stations was not found';
    rails.push({ rail, line });
  }

  if (added && !fresh) await save(CACHE_FILE, cache).catch(() => undefined);
  return { roads, rails, railError };
}
