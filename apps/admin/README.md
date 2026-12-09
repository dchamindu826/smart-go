# Smart Go – Admin web + API

**Putting it live on the server: see [DEPLOY.md](DEPLOY.md).**

Next.js 15 admin console and REST API for live bus tracking (CTB and private, normal and AC).
The same API serves the Flutter apps for drivers, conductors and passengers.

See **docs/ARCHITECTURE.md** for the full plan (roles, tables, API, next steps).

## Stack

- Next.js 15 (App Router, server actions) · React 19 · TypeScript
- Tailwind CSS 4 · light and dark mode (next-themes) · bento layout
- PostgreSQL 16 · Drizzle ORM · drizzle-kit migrations
- JWT auth (jose) · bcrypt passwords · zod validation
- Leaflet + OpenStreetMap for the live map

## Run it

```bash
npm install
cp .env.example .env          # set DATABASE_URL and AUTH_SECRET
createdb lumi_transit         # or create it in pgAdmin
npm run db:push               # create the tables
npm run db:seed               # sample data
npm run dev                   # http://localhost:3000
```

Sample logins (seed data):

| Role | Phone | Password |
|---|---|---|
| System admin | 0770000000 | Admin@123 |
| Depot admin (Maharagama) | 0771111111 | Admin@123 |
| Driver (app / API only) | 0712000001 | Staff@123 |
| Conductor (app / API only) | 0713000001 | Staff@123 |

The depots, routes, buses, people and positions in the seed are **sample data**, not official records.

## Pages

| Page | What it does |
|---|---|
| `/login` | Phone + password sign-in for admins |
| `/dashboard` | Bento overview: fleet, buses on the road, live map, fleet mix, crowd reports, busiest routes, depots, staff |
| `/live` | Full live map with route filter and bus list (refreshes every 5 s) |
| `/buses` | Add / edit buses: CTB or private, normal / semi-luxury / AC, depot, route, tracker, NTC permit |
| `/routes` | Add / edit routes and allocate them to depots (and so to districts) |
| `/depots` | Depots grouped by the 25 districts; system admin adds depots |
| `/staff` | System admins, admins, drivers and conductors |
| `/feedback` | Passenger ratings, complaints and incidents with review status |

Admins linked to a depot only see and edit that depot's buses and staff.

## API (for the Flutter apps)

| Method | Path | Auth |
|---|---|---|
| POST | `/api/v1/auth/login` `{ phone, password }` | – returns `token` |
| GET | `/api/v1/me` | `Authorization: Bearer <token>` |
| POST | `/api/v1/trips` `{ regNo, routeId?, direction? }` | Driver / conductor |
| PATCH | `/api/v1/trips/:id` `{ action: "end" }` | Driver / conductor |
| POST | `/api/v1/positions` `{ lat, lng, speed?, heading? }` or an array | `X-Device-Key: <device api key>` |
| GET | `/api/v1/public/routes` | none |
| GET | `/api/v1/public/buses/live?route=138` | none |
| POST | `/api/v1/public/reports` `{ kind: "crowd", regNo, level }` or `{ kind: "feedback", type, … }` | `X-Device-Id: <uuid>` (passenger) or Bearer (conductor) |

Passengers never log in: the app makes a random UUID on install and sends it as `X-Device-Id`.

## Notes

- `drizzle/` holds the generated SQL migration. For production use `npm run db:generate` + migrations instead of `db:push`.
- The public OpenStreetMap tile server is for development; use your own tiles or a paid provider in production.
