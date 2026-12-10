// Railway geometry from OpenStreetMap (Overpass API): builds a track graph and finds
// the path along the rails between stations. Falls back to straight lines if unavailable.
import { buildLine, distance, type LatLng, type Line } from './geo';

type Graph = { nodes: Map<string, LatLng>; adj: Map<string, { to: string; w: number }[]> };
export type BBox = [south: number, west: number, north: number, east: number];

// Public Overpass servers, tried in turn: the main one is often busy.
const OVERPASS = [
  'https://overpass-api.de/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
];
const key = (p: { lat: number; lon: number }) => p.lat.toFixed(6) + ',' + p.lon.toFixed(6);

type OverpassWay = { type: string; geometry?: { lat: number; lon: number }[] };

async function fetchRailWays(query: string): Promise<OverpassWay[] | null> {
  for (const url of OVERPASS) {
    try {
      const res = await fetch(url, {
        method: 'POST',
        body: 'data=' + encodeURIComponent(query),
        headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'User-Agent': 'smart-go-admin (demo simulation)' },
        signal: AbortSignal.timeout(30000),
      });
      if (!res.ok) continue;
      const data = (await res.json()) as { elements?: OverpassWay[] };
      if (data.elements && data.elements.length > 0) return data.elements;
    } catch {
      // try the next server
    }
  }
  return null;
}

export async function loadRailGraph(boxes: BBox[]): Promise<Graph | null> {
  const parts = boxes.map((b) => `way["railway"="rail"](${b.join(',')});`).join('');
  const query = `[out:json][timeout:25];(${parts});out geom;`;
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

/** Track line through the stations, in order. Any stretch with no track found is drawn straight. */
export function railLine(graph: Graph | null, stations: LatLng[]): { line: Line; onRails: boolean } {
  if (!graph) return { line: buildLine(stations), onRails: false };
  const pts: LatLng[] = [];
  let found = 0;
  for (let i = 1; i < stations.length; i++) {
    const path = shortestPath(graph, nearest(graph, stations[i - 1]), nearest(graph, stations[i]));
    if (path && path.length > 1) {
      found += 1;
      for (const k of pts.length ? path.slice(1) : path) pts.push(graph.nodes.get(k)!);
    } else {
      if (!pts.length) pts.push(stations[i - 1]);
      pts.push(stations[i]);
    }
  }
  return { line: buildLine(pts), onRails: found === stations.length - 1 };
}
