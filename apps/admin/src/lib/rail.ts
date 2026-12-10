// Railway geometry from OpenStreetMap (Overpass API): builds a track graph and finds
// the path along the rails between stations. A train is never drawn off the track: with no
// track found, the line is left out.
import { buildLine, distance, type LatLng, type Line } from './geo';

type Graph = { nodes: Map<string, LatLng>; adj: Map<string, { to: string; w: number }[]> };
export type BBox = [south: number, west: number, north: number, east: number];

// Public Overpass servers, tried in turn: each one is often busy or rate-limited.
const OVERPASS = [
  'https://overpass-api.de/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
  'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
];
const key = (p: { lat: number; lon: number }) => p.lat.toFixed(6) + ',' + p.lon.toFixed(6);

type OverpassWay = { type: string; geometry?: { lat: number; lon: number }[] };

/** Why the last rail download failed, for the admin's note and the setup script. */
export let lastRailError = '';

async function fetchRailWays(query: string): Promise<OverpassWay[] | null> {
  const errors: string[] = [];
  for (let round = 0; round < 2; round++) {
    for (const url of OVERPASS) {
      const host = new URL(url).host;
      try {
        const res = await fetch(url, {
          method: 'POST',
          body: 'data=' + encodeURIComponent(query),
          headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'User-Agent': 'smart-go-admin (demo simulation)' },
          signal: AbortSignal.timeout(45000),
        });
        if (!res.ok) { errors.push(`${host}: HTTP ${res.status}`); continue; }
        const data = (await res.json()) as { elements?: OverpassWay[] };
        if (data.elements && data.elements.length > 0) { lastRailError = ''; return data.elements; }
        errors.push(`${host}: no track in the area`);
      } catch (e) {
        const cause = e instanceof Error && e.cause instanceof Error ? ` (${e.cause.message})` : '';
        errors.push(`${host}: ${e instanceof Error ? e.message : 'failed'}${cause}`);
      }
    }
    // Busy servers usually answer again after a short wait.
    if (round === 0) await new Promise((r) => setTimeout(r, 4000));
  }
  lastRailError = errors.slice(-OVERPASS.length).join('; ');
  return null;
}

export async function loadRailGraph(boxes: BBox[]): Promise<Graph | null> {
  const parts = boxes.map((b) => `way["railway"="rail"](${b.join(',')});`).join('');
  const query = `[out:json][timeout:40];(${parts});out geom;`;
  const elements = await fetchRailWays(query);
  if (!elements) return null;
  const nodes = new Map<string, LatLng>();
  const adj = new Map<string, { to: string; w: number }[]>();
  const link = (a: string, b: string, w: number) => {
    if (!adj.has(a)) adj.set(a, []);
    adj.get(a)!.push({ to: b, w });
  };
  for (const el of elements) {
    const g = el.geometry;
    if (el.type !== 'way' || !g) continue;
    for (let i = 0; i < g.length; i++) {
      const k = key(g[i]);
      nodes.set(k, { lat: g[i].lat, lng: g[i].lon });
      if (i > 0) {
        const pk = key(g[i - 1]);
        const w = distance(nodes.get(pk)!, nodes.get(k)!);
        link(pk, k, w);
        link(k, pk, w);
      }
    }
  }
  // Tracks drawn as separate pieces do not always share a point where they meet.
  // Join points closer than 12 m, at a higher cost so the route prefers real track.
  const cell = (p: LatLng) => `${Math.floor(p.lat / 0.0002)},${Math.floor(p.lng / 0.0002)}`;
  const grid = new Map<string, string[]>();
  for (const [k, p] of nodes) {
    const c = cell(p);
    if (!grid.has(c)) grid.set(c, []);
    grid.get(c)!.push(k);
  }
  for (const [k, p] of nodes) {
    const [cy, cx] = cell(p).split(',').map(Number);
    for (let dy = -1; dy <= 1; dy++) {
      for (let dx = -1; dx <= 1; dx++) {
        for (const other of grid.get(`${cy + dy},${cx + dx}`) ?? []) {
          if (other <= k) continue;
          const d = distance(p, nodes.get(other)!);
          if (d > 0 && d < 12 && !(adj.get(k) ?? []).some((e) => e.to === other)) {
            link(k, other, d * 3);
            link(other, k, d * 3);
          }
        }
      }
    }
  }
  return nodes.size ? { nodes, adj } : null;
}

function nearest(graph: Graph, p: LatLng) {
  let best = '';
  let bestD = Infinity;
  for (const [k, q] of graph.nodes) {
    const d = Math.abs(q.lat - p.lat) + Math.abs(q.lng - p.lng);
    if (d < bestD) { bestD = d; best = k; }
  }
  return best;
}

/** Dijkstra with a small binary heap. */
function shortestPath(graph: Graph, from: string, to: string): string[] | null {
  const dist = new Map<string, number>([[from, 0]]);
  const prev = new Map<string, string>();
  const heap: [number, string][] = [[0, from]];
  const push = (item: [number, string]) => {
    heap.push(item);
    let i = heap.length - 1;
    while (i > 0) {
      const p = (i - 1) >> 1;
      if (heap[p][0] <= heap[i][0]) break;
      [heap[p], heap[i]] = [heap[i], heap[p]];
      i = p;
    }
  };
  const pop = () => {
    const top = heap[0];
    const last = heap.pop()!;
    if (heap.length) {
      heap[0] = last;
      let i = 0;
      for (;;) {
        const l = 2 * i + 1, r = l + 1;
        let m = i;
        if (l < heap.length && heap[l][0] < heap[m][0]) m = l;
        if (r < heap.length && heap[r][0] < heap[m][0]) m = r;
        if (m === i) break;
        [heap[m], heap[i]] = [heap[i], heap[m]];
        i = m;
      }
    }
    return top;
  };
  while (heap.length) {
    const [d, u] = pop();
    if (u === to) break;
    if (d > (dist.get(u) ?? Infinity)) continue;
    for (const { to: v, w } of graph.adj.get(u) ?? []) {
      const nd = d + w;
      if (nd < (dist.get(v) ?? Infinity)) { dist.set(v, nd); prev.set(v, u); push([nd, v]); }
    }
  }
  if (!dist.has(to)) return null;
  const path = [to];
  while (path[path.length - 1] !== from) path.push(prev.get(path[path.length - 1])!);
  return path.reverse();
}

/** Track line through the stations, in order, or null if any stretch has no track found. */
export function railLine(graph: Graph | null, stations: LatLng[]): Line | null {
  if (!graph) return null;
  const pts: LatLng[] = [];
  for (let i = 1; i < stations.length; i++) {
    const a = nearest(graph, stations[i - 1]);
    const b = nearest(graph, stations[i]);
    // A station far from any track means the track there was not downloaded.
    if (distance(graph.nodes.get(a)!, stations[i - 1]) > 400 || distance(graph.nodes.get(b)!, stations[i]) > 400) return null;
    const path = shortestPath(graph, a, b);
    if (!path || path.length < 2) return null;
    for (const k of pts.length ? path.slice(1) : path) pts.push(graph.nodes.get(k)!);
  }
  return pts.length > 1 ? buildLine(pts) : null;
}
