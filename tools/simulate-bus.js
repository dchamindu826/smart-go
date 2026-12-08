#!/usr/bin/env node
/*
 * Simulated bus for testing the live map without anyone travelling.
 *
 * It drives a bus along real roads (route from the public OSRM demo server, or straight
 * lines between halts if that is not reachable), like a real bus: speeds up, slows down
 * in traffic, stops at halts, turns back at the end. It sends 'bus:update' every 2 s,
 * the same as the app's bus mode and /bus.html, with realistic GPS noise, the odd bad fix
 * and the odd late update, so the passenger app's smoothing can be checked.
 *
 * Usage:
 *   npm run simulate -- --server https://your-server.lk --bus 138 --key YOUR_BUS_KEY
 *   npm run simulate -- --server http://localhost:3000 --route 177 --speed 3
 *
 * Options:
 *   --server  live server address (default http://localhost:3000)
 *   --bus     bus id shown to passengers (default: the route number)
 *   --route   138, 177 or 100 (default 138)
 *   --key     bus key, if the server has BUS_KEY set
 *   --speed   run the clock faster, e.g. 3 for three times as fast (default 1)
 *   --clean   no GPS noise, glitches or late updates
 * Stop with Ctrl+C: the bus leaves the map at once.
 */

const { io } = require('socket.io-client');

const ROUTES = {
  // Halts as [lat, lng], from the app's sample data.
  138: [[6.9355, 79.8487], [6.916, 79.864], [6.879, 79.877], [6.8721, 79.889], [6.848, 79.9265], [6.841, 79.965]],
  177: [[6.911, 79.8497], [6.9147, 79.8778], [6.902, 79.918], [6.906, 79.958], [6.931, 79.984]],
  100: [[6.9355, 79.8487], [6.911, 79.8497], [6.874, 79.859], [6.851, 79.865], [6.839, 79.863], [6.773, 79.882], [6.713, 79.904]],
};

function args() {
  const out = {};
  const a = process.argv.slice(2);
  for (let i = 0; i < a.length; i++) {
    if (!a[i].startsWith('--')) continue;
    const name = a[i].slice(2);
    const next = a[i + 1];
    if (next === undefined || next.startsWith('--')) out[name] = true;
    else out[name] = next, i++;
  }
  return out;
}

const opt = args();
const server = String(opt.server || 'http://localhost:3000').replace(/\/+$/, '');
const routeId = String(opt.route || '138');
const busId = String(opt.bus || routeId);
const key = opt.key ? String(opt.key) : '';
const clockSpeed = Math.max(0.5, Math.min(20, Number(opt.speed) || 1));
const clean = Boolean(opt.clean);
const halts = ROUTES[routeId];
if (!halts) {
  console.error(`Unknown route "${routeId}". Use one of: ${Object.keys(ROUTES).join(', ')}`);
  process.exit(1);
}

const R = 6371000;
const rad = (d) => (d * Math.PI) / 180;
function metres(a, b) {
  const dLat = rad(b[0] - a[0]);
  const dLng = rad(b[1] - a[1]);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a[0])) * Math.cos(rad(b[0])) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
}
function bearing(a, b) {
  const y = Math.sin(rad(b[1] - a[1])) * Math.cos(rad(b[0]));
  const x = Math.cos(rad(a[0])) * Math.sin(rad(b[0])) - Math.sin(rad(a[0])) * Math.cos(rad(b[0])) * Math.cos(rad(b[1] - a[1]));
  return ((Math.atan2(y, x) * 180) / Math.PI + 360) % 360;
}
const randn = () => Math.sqrt(-2 * Math.log(1 - Math.random())) * Math.cos(2 * Math.PI * Math.random());

/** Road path through the halts from OSRM; straight lines if OSRM cannot be reached. */
async function roadPath(points) {
  const coords = points.map(([lat, lng]) => `${lng},${lat}`).join(';');
  const url = `https://router.project-osrm.org/route/v1/driving/${coords}?overview=full&geometries=geojson`;
  try {
    const res = await fetch(url, { signal: AbortSignal.timeout(10000), headers: { 'User-Agent': 'smart-go-simulator' } });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const data = await res.json();
    const line = data.routes && data.routes[0] && data.routes[0].geometry.coordinates;
    if (!line || line.length < 2) throw new Error('no route');
    console.log(`Road route from OSRM: ${(data.routes[0].distance / 1000).toFixed(1)} km`);
    return line.map(([lng, lat]) => [lat, lng]);
  } catch (e) {
    console.log(`OSRM not reachable (${e.message}); driving straight between halts.`);
    return points;
  }
}

/** Path with distance from the start at each point, and where each halt is along it. */
function measure(path, haltPoints) {
  const dist = [0];
  for (let i = 1; i < path.length; i++) dist.push(dist[i - 1] + metres(path[i - 1], path[i]));
  const haltsAt = haltPoints.map((h) => {
    let best = 0;
    let bestD = Infinity;
    path.forEach((p, i) => {
      const d = metres(p, h);
      if (d < bestD) (bestD = d), (best = i);
    });
    return dist[best];
  });
  return { path, dist, total: dist[dist.length - 1], haltsAt };
}

function pointAt(route, s) {
  const { path, dist } = route;
  let i = 1;
  while (i < dist.length - 1 && dist[i] < s) i++;
  const span = dist[i] - dist[i - 1] || 1;
  const f = Math.min(1, Math.max(0, (s - dist[i - 1]) / span));
  const a = path[i - 1];
  const b = path[i];
  return { lat: a[0] + (b[0] - a[0]) * f, lng: a[1] + (b[1] - a[1]) * f, heading: bearing(a, b) };
}

async function main() {
  const forward = measure(await roadPath(halts), halts);
  const backward = measure([...forward.path].reverse(), [...halts].reverse());
  let route = forward;
  let s = 0; // metres along the route
  let v = 0; // m/s
  let cruise = 11; // m/s, changes now and then
  let dwell = 8; // seconds left at the current halt
  let nextHalt = 1;
  let traffic = 0; // seconds of slow traffic left

  console.log(`Bus ${busId} on route ${routeId}: ${(forward.total / 1000).toFixed(1)} km, ${halts.length} halts`);
  console.log(`Server ${server}${key ? ' (with bus key)' : ''}. Ctrl+C to stop.`);

  const socket = io(server, { transports: ['websocket'], reconnectionDelay: 1000, reconnectionDelayMax: 3000 });
  socket.on('connect', () => console.log('Connected to the live server.'));
  socket.on('disconnect', () => console.log('Disconnected; trying again…'));
  socket.on('connect_error', (e) => console.log(`Cannot connect yet: ${e.message}`));
  socket.on('bus:error', (code) => {
    if (code === 'wrong-key') {
      console.error('The server says the bus key is wrong. Pass --key with the BUS_KEY set on the server.');
      process.exit(1);
    }
  });

  const step = 0.5; // seconds of simulated time per tick
  let sinceSend = 0;
  let sent = 0;

  const timer = setInterval(() => {
    // Driving.
    if (dwell > 0) {
      dwell -= step;
      v = 0;
    } else {
      if (traffic > 0) traffic -= step;
      else if (Math.random() < 0.004) traffic = 10 + Math.random() * 20;
      if (Math.random() < 0.01) cruise = 8 + Math.random() * 6; // about 30 to 50 km/h
      const haltAt = route.haltsAt[nextHalt] ?? route.total;
      const toHalt = haltAt - s;
      const brakeDist = (v * v) / (2 * 1.4) + 4;
      let target = traffic > 0 ? 2.5 : cruise;
      if (toHalt < brakeDist + 2) target = 0;
      v = target > v ? Math.min(target, v + 1.0 * step) : Math.max(target, v - 1.6 * step);
      s += v * step;
      if (toHalt <= 3 || (v < 0.3 && toHalt < 25)) {
        s = Math.min(haltAt, route.total);
        v = 0;
        dwell = 12 + Math.random() * 18;
        nextHalt += 1;
        if (nextHalt >= route.haltsAt.length) {
          console.log('End of the route: turning back.');
          route = route === forward ? backward : forward;
          s = 0;
          nextHalt = 1;
          dwell = 30;
        }
      }
    }

    // Sending, every 2 s of simulated time, like the app.
    sinceSend += step;
    if (sinceSend < 2) return;
    sinceSend = 0;
    if (!socket.connected) return;
    if (!clean && Math.random() < 0.05) return; // a late update now and then

    const p = pointAt(route, s);
    let accuracy = 5 + Math.random() * 6;
    let noise = clean ? 0 : 3.5;
    if (!clean && Math.random() < 0.03) {
      accuracy = 45 + Math.random() * 30; // a bad fix, as under trees or tall buildings
      noise = 35;
    }
    const dn = randn() * noise;
    const de = randn() * noise;
    const lat = p.lat + dn / 111320;
    const lng = p.lng + de / (111320 * Math.cos(rad(p.lat)));
    socket.emit('bus:update', {
      busId,
      key,
      lat,
      lng,
      speed: Math.round(v * 10) / 10,
      heading: v > 1 ? Math.round(p.heading) : undefined,
      accuracy: Math.round(accuracy),
    });
    sent += 1;
    if (sent % 5 === 0) {
      const state = dwell > 0 ? 'at a halt' : traffic > 0 ? 'in traffic' : 'driving';
      console.log(`#${sent}  ${(v * 3.6).toFixed(0).padStart(3)} km/h  ${state}  ${(s / 1000).toFixed(2)} km`);
    }
  }, (step * 1000) / clockSpeed);

  const stop = () => {
    clearInterval(timer);
    console.log('\nStopping: the bus leaves the map.');
    if (socket.connected) socket.emit('bus:stop', { busId, key });
    setTimeout(() => process.exit(0), 300);
  };
  process.on('SIGINT', stop);
  process.on('SIGTERM', stop);
}

main();
