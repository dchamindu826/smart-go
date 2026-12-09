// Railway geometry from OpenStreetMap (Overpass API): builds a track graph and finds
// the path along the rails between stations. Falls back to straight lines if unavailable.
import { buildLine, distance, type LatLng, type Line } from './geo';

type Graph = { nodes: Map<string, LatLng>; adj: Map<string, { to: string; w: number }[]> };
export type BBox = [south: number, west: number, north: number, east: number];

const OVERPASS = 'https://overpass-api.de/api/interpreter';
const key = (p: { lat: number; lon: number }) => p.lat.toFixed(6) + ',' + p.lon.toFixed(6);

export async function loadRailGraph(boxes: BBox[]): Promise<Graph | null> {
  const parts = boxes.map((b) => `way["railway"="rail"](${b.join(',')});`).join('');
  const query = `[out:json][timeout:25];(${parts});out geom;`;
  try {
    const res = await fetch(OVERPASS, { method: 'POST', body: 'data=' + encodeURIComponent(query), headers: { 'Content-Type': 'application/x-www-form-urlencoded' } });
    if (!res.ok) return null;
    const data = (await res.json()) as { elements: { type: string; geometry?: { lat: number; lon: number }[] }[] };
    const nodes = new Map<string, LatLng>();
    const adj = new Map<string, { to: string; w: number }[]>();
    const link = (a: string, b: string, w: number) => {
      if (!adj.has(a)) adj.set(a, []);
      adj.get(a)!.push({ to: b, w });
    };
    for (const el of data.elements) {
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
    return nodes.size ? { nodes, adj } : null;
  } catch {
    return null;
  }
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

/** Track line through the stations, in order. */
export function railLine(graph: Graph | null, stations: LatLng[]): { line: Line; onRails: boolean } {
  if (graph) {
    const pts: LatLng[] = [];
    let ok = true;
    for (let i = 1; i < stations.length && ok; i++) {
      const path = shortestPath(graph, nearest(graph, stations[i - 1]), nearest(graph, stations[i]));
      if (!path) { ok = false; break; }
      for (const k of i === 1 ? path : path.slice(1)) pts.push(graph.nodes.get(k)!);
    }
    if (ok && pts.length > 1) return { line: buildLine(pts), onRails: true };
  }
  return { line: buildLine(stations), onRails: false };
}
