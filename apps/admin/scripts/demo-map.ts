// Downloads the demo's road and rail shapes and saves them to data/demo-geometry.json,
// so the demo never depends on the public map servers. Run once from apps/admin on any
// computer with internet, then commit the file:
//   npm run demo:map
import { REPO_FILE, loadGeometry, read, save, toPts } from '../src/lib/demo-geometry';

async function main() {
  console.log('Downloading road and rail shapes (this can take a minute)...');
  const { roads, rails, railError } = await loadGeometry(true);
  // Shapes already in the file stay when a download fails this time.
  const geometry = await read(REPO_FILE);
  for (const { r, line, onRoad } of roads) {
    console.log(`  road  ${r.number.padEnd(8)} ${onRoad ? 'ok' : 'NOT FOUND (straight lines)'}`);
    if (onRoad) geometry.roads[r.number] = toPts(line);
  }
  for (const { rail, line } of rails) {
    console.log(`  rail  ${rail.name.padEnd(16)} ${line ? `ok (${(line.total / 1000).toFixed(1)} km of track)` : 'NOT FOUND'}`);
    if (line) geometry.rails[rail.name] = toPts(line);
  }
  if (railError) console.log('  rail servers: ' + railError);
  await save(REPO_FILE, geometry);
  const missing = roads.filter((x) => !x.onRoad).length + rails.filter((x) => !x.line).length;
  console.log(`Saved ${REPO_FILE}` + (missing ? ` (${missing} missing: run again in a few minutes)` : ''));
  process.exit(missing ? 1 : 0);
}

void main();
