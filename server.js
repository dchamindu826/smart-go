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

const app = express();
app.use(express.static(path.join(__dirname, 'public')));
app.get('/health', (_req, res) => res.json({ ok: true, busKeyRequired: Boolean(BUS_KEY) }));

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

io.on('connection', (socket) => {
  // Passenger subscribes to one bus.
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

  function keyOk(msg) {
    if (!BUS_KEY) return true;
    if (msg && msg.key === BUS_KEY) return true;
    socket.emit('bus:error', 'wrong-key');
    return false;
  }

  // Bus phone sends its position.
  socket.on('bus:update', (msg) => {
    if (!msg || typeof msg !== 'object') return;
    const busId = cleanBusId(msg.busId);
    if (!busId || !keyOk(msg)) return;
    if (!isNum(msg.lat, -90, 90) || !isNum(msg.lng, -180, 180)) return;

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
    io.to('bus:' + busId).emit('position', position);
  });

  // Bus phone stops sharing: passengers see it go offline at once.
  socket.on('bus:stop', (msg) => {
    if (!msg || typeof msg !== 'object') return;
    const busId = cleanBusId(msg.busId);
    if (!busId || !keyOk(msg)) return;
    lastPositions.delete(busId);
    io.to('bus:' + busId).emit('bus:offline', { busId });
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
