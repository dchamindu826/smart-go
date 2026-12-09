# Smart Go – Live Bus Tracker

| Folder | What it is |
|---|---|
| `/` (`server.js`, `public/`) | Live tracking server and web demo (below) |
| [`apps/mobile`](apps/mobile/README.md) | Flutter passenger app for Android and iPhone, built by GitHub Actions |

## Live tracking server and web demo

Put it online for free with Render: New → **Blueprint** → this repository (`render.yaml`).
Optional environment variable `BUS_KEY`: when set, a phone must enter this key to act as a bus.
`GET /api/buses` lists the buses that sent a position in the last minute.

One phone acts as the bus and streams its GPS. Passengers open the web page, set where they are waiting, and watch the bus move on the road with its live speed and an estimated arrival time.

## Pages

| Page | Who opens it | What it does |
|---|---|---|
| `/bus.html` | The phone travelling as the bus | Sends GPS position, speed and heading every 2 seconds. Keeps the screen on. |
| `/` | Passenger (phone or laptop) | Map with the moving bus icon, road route to your stop, speed, distance and ETA. |

## Run it

```bash
npm install
npm start          # http://localhost:3000
```

Phones only allow GPS on **https** links, so expose the server with a tunnel:

```bash
# Option A – Cloudflare (no account needed)
cloudflared tunnel --url http://localhost:3000

# Option B – ngrok
ngrok http 3000
```

Use the https link it prints:

- Friend's phone (the bus): `https://<your-link>/bus.html` → enter `138` → **Start tracking** → allow location.
- You (passenger): `https://<your-link>/` → enter `138` → **Track** → tap the map where you are waiting (or **Use my location**).

No phone handy? Tick **Simulate movement** on the bus page to test indoors.

## Admin web (apps/admin)

The admin console for depots, routes, buses, staff, the live map and passenger feedback,
plus the REST API for the driver, conductor and passenger apps. Next.js + PostgreSQL.
It runs next to `server.js` on port 3001, e.g. at `https://admin.your-domain.lk`.
To put it live, follow **apps/admin/DEPLOY.md**.

## Test without travelling: a simulated bus

`tools/simulate-bus.js` drives a pretend bus along real roads and sends the same updates as
the app's bus mode, with stops at halts, traffic, GPS noise and the odd late update.

```bash
npm install
npm run simulate -- --server https://your-server.lk --route 138 --key YOUR_BUS_KEY
```

Then open the app's Live tab and track bus 138. Options: `--route 138|177|100`, `--bus <id>`,
`--speed 3` (three times as fast), `--clean` (no GPS noise). Ctrl+C takes the bus off the map.
The app has the same thing: Me → Share my location as a bus → Simulate a drive.

## How the ETA works

1. The road route from the bus to your stop comes from the public OSRM router (`router.project-osrm.org`).
2. While the bus is moving, ETA = road distance ÷ the bus's smoothed recent speed.
3. When the bus is stopped (below about 11 km/h) the router's driving time is used, multiplied by 1.4 because buses are slower than cars.
4. Between GPS updates the bus icon slides smoothly along, so it does not jump.

## Notes for a real deployment

- The OSRM demo server is fine for testing only. For production, host your own OSRM or Valhalla with the Sri Lanka OpenStreetMap extract.
- OpenStreetMap's public tiles have a usage policy; use your own tile server or a paid provider at scale.
- Positions are kept in memory only. Add a database (PostgreSQL + PostGIS) to keep history for learning travel times.
- A browser tab stops sending GPS if the phone locks or the tab is closed. The real bus device (Teltonika etc.) replaces this phone later.
