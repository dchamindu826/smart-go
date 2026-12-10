# Put the admin web live on your server

The admin web (this folder) runs next to the live tracking server (`server.js` in the repo root):

| What | Port | Address |
|---|---|---|
| Live tracking server + passenger web | 3000 | `https://your-domain.lk` |
| Admin web + API for the apps | 3001 | `https://admin.your-domain.lk` |

Steps for an Ubuntu server where the repo is already cloned. Replace `your-domain.lk`.

## 1. Node.js 20 or newer and PostgreSQL

```bash
node -v                                   # must be v20 or newer
sudo apt update && sudo apt install -y postgresql
```

## 2. Database

```bash
sudo -u postgres psql
```
```sql
CREATE USER smartgo WITH PASSWORD 'choose-a-strong-password';
CREATE DATABASE smart_go_admin OWNER smartgo;
\q
```

## 3. Settings

```bash
cd /path/to/smart-go/apps/admin
cp .env.example .env
nano .env
```

```
DATABASE_URL=postgres://smartgo:choose-a-strong-password@localhost:5432/smart_go_admin
AUTH_SECRET=<paste the output of: openssl rand -hex 32>
```

`.env` stays on the server only. Never commit it.

## 4. Install, create the tables, add yourself

```bash
npm ci
npm run db:migrate                                    # creates the tables
npm run db:setup -- --name "Your Name" --phone 0771234567 --password "a long password"
npm run build
```

`db:setup` adds the 25 districts and your system admin login, and no sample data.
(`db:seed` is only for a test computer: it deletes everything and adds sample buses and people.)

## 5. Run it with pm2

```bash
pm2 start deploy/ecosystem.config.cjs
pm2 save
```

Check: `curl -I http://127.0.0.1:3001/login` should answer `200`.

## 6. Subdomain and HTTPS

1. DNS: add an `A` record `admin` → your server's IP.
2. nginx:
   ```bash
   sudo cp deploy/nginx-admin.conf /etc/nginx/sites-available/smart-go-admin
   sudo nano /etc/nginx/sites-available/smart-go-admin     # set server_name
   sudo ln -s /etc/nginx/sites-available/smart-go-admin /etc/nginx/sites-enabled/
   sudo nginx -t && sudo systemctl reload nginx
   sudo certbot --nginx -d admin.your-domain.lk
   ```
3. Open `https://admin.your-domain.lk/login` and sign in with the phone and password from step 4.

The login cookie is only sent over HTTPS in production, so sign-in needs step 6 done.

## 7. Connect the live tracking server (app buses on the admin map)

Buses shared from the Smart Go app (bus mode), `/bus.html` or the simulator go to the live
server (`server.js`). With this link the live server also saves them here, so they show on
the admin **Live** map and **Dashboard**, and their trips are kept.

1. Make a key: `openssl rand -hex 24`
2. Put it in `apps/admin/.env`:
   ```
   LIVE_BRIDGE_KEY=<the key>
   ```
   and the live server's address on this machine:
   ```
   LIVE_SERVER_URL=http://127.0.0.1:3000
   ```
   then `pm2 restart smart-go-admin`.
3. Restart the live server with the same key and the admin address:
   ```bash
   cd /path/to/smart-go
   BUS_KEY=<your bus key> ADMIN_BRIDGE_URL=http://127.0.0.1:3001 LIVE_BRIDGE_KEY=<the key> \
     pm2 restart smart-go --update-env
   ```
4. Check `https://your-domain.lk/health` shows `"adminBridge":true`.

Which bus a shared position belongs to:
- If the id typed in the app is a bus's **registration number** (e.g. `NB-1234` or `NB1234`),
  it goes to that bus.
- Otherwise a bus called `APP-<id>` is made (e.g. `APP-138`) and put on route 138 if that route exists.

So for real buses, type the registration number in the app's bus mode.

**Demo simulation for everyone.** Live → Demo simulation → **Start simulation** (system admin)
runs sample buses and trains on the admin server. With this link they also show in the app
and on the passenger web, until **Stop simulation** (or after 2 hours). Demo vehicles are
never saved in the database.

**Demo map shapes.** Buses follow real roads and trains real track, downloaded from public
map servers (OSRM and OpenStreetMap). Trains run only where their track was found, so a
train is never shown off the rails. If the Live map's note says a line has no trains, run
this once from `apps/admin` (on the server or any computer with internet):

```bash
npm run demo:map
```

It saves the shapes to `data/demo-geometry.json`; commit that file so the demo never
needs those servers again, then stop and start the demo.

## Updating later

```bash
cd /path/to/smart-go && git pull
cd apps/admin
npm ci
npm run db:migrate        # only does something when the tables changed
npm run build
pm2 restart smart-go-admin
```

## When something is wrong

| You see | Do this |
|---|---|
| `AUTH_SECRET is missing or too short` | Set `AUTH_SECRET` in `.env` (32+ characters), then `pm2 restart smart-go-admin` |
| `password authentication failed` | The user or password in `DATABASE_URL` does not match step 2 |
| `relation "users" does not exist` | Run `npm run db:migrate` |
| Login page loads but sign-in does nothing | Use the `https://` address (step 6) |
| `502 Bad Gateway` | `pm2 logs smart-go-admin` shows why the app stopped |
