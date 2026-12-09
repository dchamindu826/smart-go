# LUMI Transit – System Plan

## 1. Who uses what

| Role | Where | Login | What they do |
|---|---|---|---|
| System admin | Web | Yes | Everything: districts, depots, all admins, all buses and routes, system settings |
| Admin | Web | Yes | Buses, routes and staff. If linked to a depot, sees only that depot |
| Driver | Flutter app | Yes | Starts and ends trips, SOS |
| Conductor | Flutter app | Yes | Starts trips with the driver, sends crowd level (seats / standing / full) |
| Passenger | Flutter app + web | **No** | Live map, ETA, alerts, crowd and feedback reports (anonymous device ID) |

Drivers and conductors who log in on the web are sent to a "use the mobile app" page.

## 2. Architecture

```
GPS tracker (Teltonika) ──TCP──► Tracker gateway (Traccar or Node) ──► POST /api/v1/positions
Flutter apps (driver / conductor / passenger) ──HTTPS──► Next.js /api/v1/*
Next.js web (admin panel) ──► same Next.js app (server components + server actions)
                    │
                    ▼
          PostgreSQL 16 (+ PostGIS later)      Redis (later: live positions, pub/sub)
```

- **One Next.js app** = admin web + REST API (`/api/v1`) for all Flutter apps. One codebase, one deploy.
- **Database:** PostgreSQL with **Drizzle ORM** (TypeScript schema in `src/db/schema.ts`, migrations with drizzle-kit).
- **Auth:** JWT signed with `jose`.
  - Web: token in an httpOnly cookie, checked in `middleware.ts`.
  - Flutter: `POST /api/v1/auth/login` returns the token; send `Authorization: Bearer <token>`.
  - Passwords hashed with bcrypt.
  - Passengers: no account; the app sends an `X-Device-Id` header (random UUID made on install).
- **Trackers:** each device has an IMEI and an API key. The gateway (or a phone in the demo) posts positions with that key.
- **Live data now:** latest position read from the `positions` table. **At scale:** keep the latest position in Redis and push over WebSocket; keep history in Postgres (TimescaleDB or partitioned table).

## 3. Database tables

| Table | Key columns | Notes |
|---|---|---|
| `districts` | name, province | 25 districts of Sri Lanka |
| `depots` | name, code, district_id, lat, lng | CTB depots and private operator bases |
| `routes` | number, name, origin, destination, distance_km, is_expressway | e.g. 138 Maharagama – Pettah |
| `route_depots` | route_id, depot_id | Which depots run a route (many to many) → this is how routes are allocated to depots and districts |
| `stops` | name, lat, lng, district_id, source, verified | source = manual / auto_detected / crowd |
| `route_stops` | route_id, stop_id, direction, sequence | Ordered stops per direction |
| `buses` | reg_no, fleet_no, **operator** (CTB / private), **service_class** (normal / semi-luxury / AC), seats, status, depot_id, route_id, owner_name, permit_no | Covers CTB, private, AC CTB, AC private |
| `devices` | imei, model, sim_number, api_key, bus_id, last_seen_at | GPS trackers |
| `users` | name, phone, email, password_hash, **role**, depot_id, employee_no, is_active | Staff only |
| `trips` | bus_id, route_id, driver_id, conductor_id, direction, status, started_at, ended_at | One run of a bus on a route |
| `positions` | bus_id, trip_id, lat, lng, speed, heading, recorded_at | GPS history (largest table) |
| `crowd_reports` | bus_id, trip_id, level, source, device_id, user_id | From conductors and passengers |
| `feedback` | bus_id, route_id, type, rating, message, device_id, status | Complaints, ratings, incidents |

## 4. API for the Flutter apps

| Method | Path | Who |
|---|---|---|
| POST | `/api/v1/auth/login` | Driver, conductor, admin |
| GET | `/api/v1/me` | Logged-in staff |
| POST | `/api/v1/trips` | Driver / conductor – start trip |
| PATCH | `/api/v1/trips/:id` | Driver / conductor – end trip |
| POST | `/api/v1/positions` | Tracker gateway (device API key) |
| GET | `/api/v1/public/routes` | Anyone |
| GET | `/api/v1/public/buses/live?route=138` | Anyone |
| POST | `/api/v1/public/reports` | Anyone (crowd level or feedback, with X-Device-Id) |

## 5. Next steps

1. Stops and route_stops editor on a map (draw the route, drop stops).
2. Tracker gateway: Traccar → forward to `/api/v1/positions`.
3. Redis + WebSocket for live positions; ETA service (segment travel times).
4. PostGIS: geometry columns for stops and route lines, nearest-stop queries.
5. Flutter apps on the same API.
