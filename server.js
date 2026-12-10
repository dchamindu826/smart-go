// Live bus tracking demo server.
// A phone opens /bus.html and streams its GPS position.
// Passengers open / and receive the bus position in real time.

const path = require('path');
const http = require('http');
const express = require('express');
const { Server } = require('socket.io');

const PORT = process.env.PORT || 3000;
const STALE_AFTER_MS = 5 * 60 * 1000; // forget buses silent for 5 minutes
const LIVE_FOR_MS = 60 * 1000; // a bus counts as live if it sent a position in the last minute
// Optional shared key that a phone must send to act as a bus. Leave empty for open testing.
const BUS_KEY = (process.env.BUS_KEY || '').trim();

// Optional link to the admin web (apps/admin): every bus position is also saved there, so
// buses shared from the app show on the admin live map and their trips are kept.
// Set both on the server, with the same LIVE_BRIDGE_KEY in apps/admin/.env.
const ADMIN_BRIDGE_URL = (process.env.ADMIN_BRIDGE_URL || '').trim().replace(/\/+$/, '');
const LIVE_BRIDGE_KEY = (process.env.LIVE_BRIDGE_KEY || '').trim();
const BRIDGE_EVERY_MS = 5000; // at most one saved position per bus every 5 s

const app = express();
app.use(express.static(path.join(__dirname, 'public')));
const smallJson = express.json({ limit: '4kb' });
// The demo fleet sends many vehicles at once and has its own, larger limit below.
app.use((req, res, next) => (req.path === '/api/bridge/demo' ? next() : smallJson(req, res, next)));
app.get('/health', (_req, res) =>
  res.json({ ok: true, busKeyRequired: Boolean(BUS_KEY), adminBridge: Boolean(ADMIN_BRIDGE_URL && LIVE_BRIDGE_KEY) })
);

// Buses that sent a position recently, newest first. Used by the app's live bus list.
app.get('/api/buses', (_req, res) => {
  const now = Date.now();
  const buses = [...lastPositions.values()]
    .filter((p) => now - p.ts < LIVE_FOR_MS)
    .sort((a, b) => b.ts - a.ts);
  res.set('Access-Control-Allow-Origin', '*');
  res.json({ buses, now });
});

const server = http.createServer(app);
const io = new Server(server, { cors: { origin: '*' } });

// Last known position per bus id, so a passenger who joins late sees the bus at once.
const lastPositions = new Map();

function cleanBusId(value) {
  const id = String(value || '').trim().slice(0, 20);
  return /^[A-Za-z0-9_-]+$/.test(id) ? id : null;
}

function isNum(n, min, max) {
  return typeof n === 'number' && Number.isFinite(n) && n >= min && n <= max;
}

// ---------- Link to the admin web ----------
const bridgeQueue = [];
const bridgeLastSent = new Map(); // busId -> time of the last position queued
let bridgeFailures = 0;

function queueForAdmin(position) {
  if (!ADMIN_BRIDGE_URL || !LIVE_BRIDGE_KEY) return;
  const last = bridgeLastSent.get(position.busId) || 0;
  if (position.ts - last < BRIDGE_EVERY_MS) return;
  bridgeLastSent.set(position.busId, position.ts);
  bridgeQueue.push({
    shareId: position.busId,
    lat: position.lat,
    lng: position.lng,
    speed: position.speed,
    heading: position.heading,
    recordedAt: new Date(position.ts).toISOString(),
  });
  // If the admin web is down for long, keep only the newest positions.
  if (bridgeQueue.length > 2000) bridgeQueue.splice(0, bridgeQueue.length - 2000);
}

async function flushToAdmin() {
  if (bridgeQueue.length === 0) return;
  const batch = bridgeQueue.splice(0, 100);
  try {
    const res = await fetch(ADMIN_BRIDGE_URL + '/api/v1/bridge/positions', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Bridge-Key': LIVE_BRIDGE_KEY },
      body: JSON.stringify(batch),
      signal: AbortSignal.timeout(8000),
    });
    if (res.status === 401 || res.status === 403 || res.status === 503) {
      // Wrong key or the link is switched off on the admin side: retrying will not help.
      if (bridgeFailures++ % 60 === 0) console.warn(`Admin link refused (HTTP ${res.status}); check LIVE_BRIDGE_KEY`);
      return;
    }
    if (res.status === 400) {
      // The admin web will never accept these (e.g. outside Sri Lanka): drop them.
      console.warn('Admin web rejected ' + batch.length + ' positions (HTTP 400)');
      return;
    }
    if (!res.ok) throw new Error('HTTP ' + res.status);
    bridgeFailures = 0;
  } catch (e) {
    bridgeQueue.unshift(...batch); // try again on the next round
    if (bridgeFailures++ % 60 === 0) console.warn(`Admin web not reachable (${e.message}); will keep trying`);
  }
}
if (ADMIN_BRIDGE_URL && LIVE_BRIDGE_KEY) {
  setInterval(flushToAdmin, 3000);
  console.log('Saving bus positions to the admin web at ' + ADMIN_BRIDGE_URL);
}

function keyMatches(msg) {
  return !BUS_KEY || (msg && msg.key === BUS_KEY);
}

/** Saves and passes on a bus position. Returns null, or why it was refused. */
function busUpdate(msg) {
  if (!msg || typeof msg !== 'object') return 'bad-request';
  const busId = cleanBusId(msg.busId);
  if (!busId) return 'bad-request';
  if (!keyMatches(msg)) return 'wrong-key';
  if (!isNum(msg.lat, -90, 90) || !isNum(msg.lng, -180, 180)) return 'bad-request';
  const position = {
    busId,
    lat: msg.lat,
    lng: msg.lng,
    speed: isNum(msg.speed, 0, 60) ? msg.speed : null, // metres per second
    heading: isNum(msg.heading, 0, 360) ? msg.heading : null,
    accuracy: isNum(msg.accuracy, 0, 10000) ? msg.accuracy : null,
    ts: Date.now()
  };
  lastPositions.set(busId, position);
  // Passengers following this bus, and passengers watching every bus on the map.
  io.to('bus:' + busId).to('all').emit('position', position);
  queueForAdmin(position);
  return null;
}

/** Takes a bus off the map. Returns null, or why it was refused. */
function busStop(msg) {
  if (!msg || typeof msg !== 'object') return 'bad-request';
  const busId = cleanBusId(msg.busId);
  if (!busId) return 'bad-request';
  if (!keyMatches(msg)) return 'wrong-key';
  lastPositions.delete(busId);
  io.to('bus:' + busId).to('all').emit('bus:offline', { busId });
  return null;
}

// Bus phones can also send over plain HTTP. Phones keep these short requests going
// with the screen off more reliably than a socket that must stay open.
app.post('/api/bus/update', (req, res) => {
  const error = busUpdate(req.body);
  if (!error) return res.json({ ok: true });
  res.status(error === 'wrong-key' ? 403 : 400).json({ ok: false, error });
});

// ---------- Demo fleet from the admin web ----------
// The admin web's "Demo simulation" runs on its server and sends its buses and trains here,
// so the app and the passenger web show the same simulation. They are never saved anywhere.
const demoIds = new Set();

function bridgeKeyOk(req) {
  const sent = String(req.get('x-bridge-key') || '');
  return LIVE_BRIDGE_KEY.length >= 16 && sent.length === LIVE_BRIDGE_KEY.length &&
    require('crypto').timingSafeEqual(Buffer.from(sent), Buffer.from(LIVE_BRIDGE_KEY));
}

app.post('/api/bridge/demo', express.json({ limit: '64kb' }), (req, res) => {
  if (!bridgeKeyOk(req)) return res.status(401).json({ ok: false, error: 'wrong-key' });
  const list = Array.isArray(req.body && req.body.vehicles) ? req.body.vehicles.slice(0, 200) : [];
  const now = Date.now();
  let shown = 0;
  for (const v of list) {
    const busId = cleanBusId(v && v.id);
    if (!busId || !isNum(v.lat, -90, 90) || !isNum(v.lng, -180, 180)) continue;
    const position = {
      busId,
      kind: v.kind === 'train' ? 'train' : 'bus',
      label: typeof v.label === 'string' ? v.label.slice(0, 24) : null,
      demo: true,
      lat: v.lat,
      lng: v.lng,
      speed: isNum(v.speed, 0, 60) ? v.speed : null,
      heading: isNum(v.heading, 0, 360) ? v.heading : null,
      accuracy: 5,
      ts: now,
    };
    demoIds.add(busId);
    lastPositions.set(busId, position);
    io.to('bus:' + busId).to('all').emit('position', position);
    shown += 1;
  }
  res.json({ ok: true, shown });
});

app.post('/api/bridge/demo/stop', (req, res) => {
  if (!bridgeKeyOk(req)) return res.status(401).json({ ok: false, error: 'wrong-key' });
  for (const busId of demoIds) {
    lastPositions.delete(busId);
    io.to('bus:' + busId).to('all').emit('bus:offline', { busId });
  }
  const removed = demoIds.size;
  demoIds.clear();
  res.json({ ok: true, removed });
});

app.post('/api/bus/stop', (req, res) => {
  const error = busStop(req.body);
  if (!error) return res.json({ ok: true });
  res.status(error === 'wrong-key' ? 403 : 400).json({ ok: false, error });
});

io.on('connection', (socket) => {
  // Passenger follows one bus.
  socket.on('watch', (rawId) => {
    const busId = cleanBusId(rawId);
    if (!busId) return;
    for (const room of socket.rooms) {
      if (room.startsWith('bus:')) socket.leave(room);
    }
    socket.join('bus:' + busId);
    const last = lastPositions.get(busId);
    if (last) socket.emit('position', last);
  });

  // Passenger map showing every live bus. Sends what is live now, then every update.
  socket.on('watch:all', () => {
    for (const room of socket.rooms) {
      if (room.startsWith('bus:')) socket.leave(room);
    }
    socket.join('all');
    const now = Date.now();
    for (const pos of lastPositions.values()) {
      if (now - pos.ts <= LIVE_FOR_MS) socket.emit('position', pos);
    }
  });

  // Bus phone sends its position.
  socket.on('bus:update', (msg) => {
    if (busUpdate(msg) === 'wrong-key') socket.emit('bus:error', 'wrong-key');
  });

  // Bus phone stops sharing: passengers see it go offline at once.
  socket.on('bus:stop', (msg) => {
    if (busStop(msg) === 'wrong-key') socket.emit('bus:error', 'wrong-key');
  });
});

setInterval(() => {
  const now = Date.now();
  for (const [id, pos] of lastPositions) {
    if (now - pos.ts > STALE_AFTER_MS) lastPositions.delete(id);
  }
}, 60 * 1000);

server.listen(PORT, () => {
  console.log('Bus tracker demo running on http://localhost:' + PORT);
  console.log('Bus phone:  /bus.html');
  console.log('Passenger:  /');
});
