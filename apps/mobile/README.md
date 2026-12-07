# Smart Go – passenger app (Flutter)

Live bus and train tracking for Sri Lanka, by LUMI AI Solutions.
Sinhala and English, light and dark mode, white + LUMI colours.

| Screen | What it does now |
|---|---|
| Welcome → Location | Choose සිංහල / English, then location must be allowed |
| Home | Bus / Train tabs, where you are, next buses and trains (sample data) |
| Live | Follows a real bus from `server.js` over Socket.IO, map, distance, speed and ETA |
| Timetable | Learned timetable layout (sample data) |
| Report | Crowd level and other reports, most urgent first (not sent yet) |
| Me | Guest profile, language, dark mode |

Sample data is marked in the code and will be replaced by the backend API.

## Run on your computer

```bash
cd apps/mobile
flutter create --org lk.lumi --project-name smart_go --platforms android,ios .   # first time only
rm -f test/widget_test.dart                                                        # sample test from flutter create
python3 tool/patch_platforms.py                                                    # permissions, app name, bundle id
flutter pub get
flutter run --dart-define=SERVER_URL=https://<your-tunnel>.trycloudflare.com
```

Start the live server from the repository root (`npm start`), open a tunnel
(`cloudflared tunnel --url http://localhost:3000`), and on another phone open
`https://<tunnel>/bus.html`, enter `138` and start tracking. The app's Live tab then
shows that phone moving. A phone's GPS only works on `https` pages, so use the tunnel.

After the first run it is best to **commit the generated `android/` and `ios/` folders**.
The workflows only create them when they are missing.

## Test with three phones

1. **Put the live server online** (once): [render.com](https://render.com) → New → **Blueprint** →
   pick this repository. Render reads `render.yaml` and gives a link such as
   `https://smart-go-live.onrender.com`. In the service's **Environment**, set `BUS_KEY`
   to a secret word so strangers cannot act as a bus (leave it empty for open testing).
   The free plan sleeps after 15 minutes without visitors; the first request wakes it in about a minute.
2. **Install the app** on every phone (APK from Actions, or TestFlight).
3. On every phone: **Me → Server address** → paste the Render link → Save.
4. **Bus phone**: Me → **Share my location as a bus** → bus number `138`, the bus key →
   **Start sharing**. You can now lock the phone or open other apps: Android shows a
   "Sharing this bus location" notification, iPhone shows the blue location pill.
   (Or open `https://<render-link>/bus.html` in the phone's browser.)
5. **Passenger phones**: **Live** tab → `138` appears under *Live now* → tap it.
   The bus moves on the map with speed, distance and ETA. When the bus taps **Stop**,
   passengers see that it stopped sharing.

## Builds on GitHub Actions

### Android APK – `.github/workflows/mobile-android.yml`

Runs on every push to `main` that changes `apps/mobile/`, or by hand
(**Actions → Mobile · Android APK → Run workflow**).
Download the APK from the run's **Artifacts** and install it on a phone
(allow "install unknown apps"). It is signed with the debug key: fine for testing,
not for Google Play.

Optional repository variable (Settings → Secrets and variables → Actions → Variables):

| Variable | Example |
|---|---|
| `SERVER_URL` | `https://smart-go.lumi.lk` |

### iPhone – TestFlight – `.github/workflows/mobile-ios-testflight.yml`

Runs by hand or when you push a tag such as `mobile-v0.1.0`. It builds on a macOS
runner, signs automatically with an App Store Connect API key and uploads the build
to TestFlight.

**One-time setup in Apple's sites**

1. developer.apple.com → Certificates, Identifiers & Profiles → **Identifiers** → add an
   App ID with the bundle id `lk.lumi.smartgo` (or set your own in the `IOS_BUNDLE_ID` variable).
2. appstoreconnect.apple.com → **Apps → +** → New App, choose that bundle id, name "Smart Go".
3. App Store Connect → **Users and Access → Integrations → App Store Connect API** →
   generate a **Team key** with the **Admin** role (needed so Xcode can create the
   distribution certificate in the cloud). Download the `.p8` file once.

**GitHub secrets** (Settings → Secrets and variables → Actions → Secrets)

| Secret | Where to find it |
|---|---|
| `APPLE_TEAM_ID` | developer.apple.com → Membership → Team ID (10 characters) |
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID shown next to the API key |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID shown above the keys list |
| `APP_STORE_CONNECT_API_KEY_P8` | Full text of the downloaded `AuthKey_XXXX.p8` file |

Then run **Actions → Mobile · iOS TestFlight → Run workflow**. When Apple has processed
the build (usually 5–30 minutes) it appears in TestFlight. Add yourself under
**TestFlight → Internal Testing** and install it with the TestFlight app on the iPhone.

The build number is the GitHub run number, so every upload is unique.
Change `version:` in `pubspec.yaml` for a new version.

## Before a public release

- Use a tile provider for the map that allows app traffic (the default OpenStreetMap
  tile servers do not allow heavy use).
- Point `SERVER_URL` to the production server.
- Android: add a release keystore and build an App Bundle for Google Play.
