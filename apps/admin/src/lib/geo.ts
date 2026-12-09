// Small geometry helpers for moving buses along road lines.

export type LatLng = { lat: number; lng: number };

const R = 6371000;
const rad = (d: number) => (d * Math.PI) / 180;
const deg = (r: number) => (r * 180) / Math.PI;

export function distance(a: LatLng, b: LatLng) {
  const dLat = rad(b.lat - a.lat);
  const dLng = rad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
}

/** Compass bearing from a to b in degrees (0 = north, 90 = east). */
export function bearing(a: LatLng, b: LatLng) {
  const y = Math.sin(rad(b.lng - a.lng)) * Math.cos(rad(b.lat));
  const x = Math.cos(rad(a.lat)) * Math.sin(rad(b.lat)) - Math.sin(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.cos(rad(b.lng - a.lng));
  return (deg(Math.atan2(y, x)) + 360) % 360;
}

/** Moves angle `from` toward `to` by `t` (0..1) the short way round. */
export function lerpAngle(from: number, to: number, t: number) {
  const diff = ((to - from + 540) % 360) - 180;
  return (from + diff * t + 360) % 360;
}

export function lerp(a: LatLng, b: LatLng, t: number): LatLng {
  return { lat: a.lat + (b.lat - a.lat) * t, lng: a.lng + (b.lng - a.lng) * t };
}

/** A polyline with cumulative distances, so we can ask "where is the point 1.2 km along?". */
export type Line = { pts: LatLng[]; cum: number[]; total: number };

export function buildLine(pts: LatLng[]): Line {
  const cum = [0];
  for (let i = 1; i < pts.length; i++) cum.push(cum[i - 1] + distance(pts[i - 1], pts[i]));
  return { pts, cum, total: cum[cum.length - 1] };
}

export function reverseLine(line: Line): Line {
  return buildLine([...line.pts].reverse());
}

export function pointAt(line: Line, d: number): LatLng {
  const dist = Math.max(0, Math.min(line.total, d));
  let lo = 0;
  let hi = line.cum.length - 1;
  while (hi - lo > 1) {
    const mid = (lo + hi) >> 1;
    if (line.cum[mid] <= dist) lo = mid; else hi = mid;
  }
  const seg = line.cum[hi] - line.cum[lo];
  return lerp(line.pts[lo], line.pts[hi], seg > 0 ? (dist - line.cum[lo]) / seg : 0);
}

/** Direction of travel at distance d, looking a few metres back and ahead to smooth corners. */
export function headingAt(line: Line, d: number, look = 6) {
  return bearing(pointAt(line, d - look), pointAt(line, d + look));
}

/** Distance along the line of the vertex closest to p. */
export function projectDistance(line: Line, p: LatLng) {
  let best = 0;
  let bestDist = Infinity;
  line.pts.forEach((q, i) => {
    const dd = distance(p, q);
    if (dd < bestDist) { bestDist = dd; best = line.cum[i]; }
  });
  return best;
}
