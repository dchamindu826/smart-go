// Sample data for development. Run: npm run db:seed
// Depots, routes, buses, people and positions below are SAMPLE data, not official records.
import 'dotenv/config';
import { randomBytes } from 'crypto';
import bcrypt from 'bcryptjs';
import { sql } from 'drizzle-orm';
import { db } from './index';
import * as s from './schema';

const DISTRICTS: [string, string][] = [
  ['Colombo', 'Western'], ['Gampaha', 'Western'], ['Kalutara', 'Western'],
  ['Kandy', 'Central'], ['Matale', 'Central'], ['Nuwara Eliya', 'Central'],
  ['Galle', 'Southern'], ['Matara', 'Southern'], ['Hambantota', 'Southern'],
  ['Jaffna', 'Northern'], ['Kilinochchi', 'Northern'], ['Mannar', 'Northern'],
  ['Vavuniya', 'Northern'], ['Mullaitivu', 'Northern'],
  ['Batticaloa', 'Eastern'], ['Ampara', 'Eastern'], ['Trincomalee', 'Eastern'],
  ['Kurunegala', 'North Western'], ['Puttalam', 'North Western'],
  ['Anuradhapura', 'North Central'], ['Polonnaruwa', 'North Central'],
  ['Badulla', 'Uva'], ['Monaragala', 'Uva'],
  ['Ratnapura', 'Sabaragamuwa'], ['Kegalle', 'Sabaragamuwa'],
];

async function main() {
  // The seed wipes every table. Never let it run on the live server by accident.
  if (process.env.NODE_ENV === 'production' && !process.argv.includes('--yes-wipe-everything')) {
    throw new Error('db:seed deletes all data and adds sample records. On the live server use db:setup instead.');
  }
  console.log('Clearing tables…');
  await db.execute(sql`TRUNCATE feedback, crowd_reports, positions, trips, devices, users, buses,
    route_stops, stops, route_depots, routes, depots, districts RESTART IDENTITY CASCADE`);

  const districtRows = await db.insert(s.districts)
    .values(DISTRICTS.map(([name, province]) => ({ name, province }))).returning();
  const d = Object.fromEntries(districtRows.map((r) => [r.name, r.id]));

  const depotRows = await db.insert(s.depots).values([
    { name: 'Maharagama Depot', code: 'CTB-MHR', districtId: d.Colombo, operator: 'CTB', lat: 6.848, lng: 79.9265 },
    { name: 'Moratuwa Depot', code: 'CTB-MRT', districtId: d.Colombo, operator: 'CTB', lat: 6.773, lng: 79.882 },
    { name: 'Kadawatha Depot', code: 'CTB-KDW', districtId: d.Gampaha, operator: 'CTB', lat: 7.001, lng: 79.953 },
    { name: 'Panadura Depot', code: 'CTB-PND', districtId: d.Kalutara, operator: 'CTB', lat: 6.713, lng: 79.907 },
    { name: 'Kandy South Depot', code: 'CTB-KDS', districtId: d.Kandy, operator: 'CTB', lat: 7.284, lng: 80.633 },
    { name: 'Galle Depot', code: 'CTB-GAL', districtId: d.Galle, operator: 'CTB', lat: 6.033, lng: 80.215 },
    { name: 'Kurunegala Depot', code: 'CTB-KUR', districtId: d.Kurunegala, operator: 'CTB', lat: 7.487, lng: 80.364 },
    { name: 'Pettah Private Bus Stand', code: 'PVT-PET', districtId: d.Colombo, operator: 'PRIVATE', lat: 6.935, lng: 79.853 },
    { name: 'Kandy Goods Shed Stand', code: 'PVT-KGS', districtId: d.Kandy, operator: 'PRIVATE', lat: 7.291, lng: 80.629 },
  ]).returning();
  const dep = Object.fromEntries(depotRows.map((r) => [r.code, r.id]));

  const routeRows = await db.insert(s.routes).values([
    { number: '138', name: 'Maharagama – Pettah', origin: 'Maharagama', destination: 'Pettah', distanceKm: 14 },
    { number: '100', name: 'Panadura – Pettah', origin: 'Panadura', destination: 'Pettah', distanceKm: 27 },
    { number: '120', name: 'Horana – Pettah', origin: 'Horana', destination: 'Pettah', distanceKm: 36 },
    { number: '01', name: 'Colombo – Kandy', origin: 'Colombo', destination: 'Kandy', distanceKm: 116 },
    { number: '02', name: 'Colombo – Matara', origin: 'Colombo', destination: 'Matara', distanceKm: 160 },
    { number: '05', name: 'Colombo – Kurunegala', origin: 'Colombo', destination: 'Kurunegala', distanceKm: 94 },
    { number: 'EX1-1', name: 'Makumbura – Galle (Expressway)', origin: 'Makumbura', destination: 'Galle', distanceKm: 110, isExpressway: true },
  ]).returning();
  const r = Object.fromEntries(routeRows.map((x) => [x.number, x.id]));

  await db.insert(s.routeDepots).values([
    { routeId: r['138'], depotId: dep['CTB-MHR'] }, { routeId: r['138'], depotId: dep['PVT-PET'] },
    { routeId: r['100'], depotId: dep['CTB-PND'] }, { routeId: r['100'], depotId: dep['CTB-MRT'] },
    { routeId: r['120'], depotId: dep['CTB-MHR'] }, { routeId: r['120'], depotId: dep['PVT-PET'] },
    { routeId: r['01'], depotId: dep['CTB-KDS'] }, { routeId: r['01'], depotId: dep['PVT-KGS'] },
    { routeId: r['02'], depotId: dep['CTB-GAL'] }, { routeId: r['05'], depotId: dep['CTB-KUR'] },
    { routeId: r['EX1-1'], depotId: dep['CTB-GAL'] }, { routeId: r['EX1-1'], depotId: dep['CTB-MHR'] },
  ]);

  // Stops along route 138 (outbound: Maharagama → Pettah).
  const stopRows = await db.insert(s.stops).values([
    { name: 'Maharagama', lat: 6.848, lng: 79.9265, districtId: d.Colombo },
    { name: 'Navinna', lat: 6.8535, lng: 79.9175, districtId: d.Colombo },
    { name: 'Delkanda', lat: 6.8625, lng: 79.9035, districtId: d.Colombo },
    { name: 'Nugegoda', lat: 6.8721, lng: 79.889, districtId: d.Colombo },
    { name: 'Kirulapone', lat: 6.879, lng: 79.877, districtId: d.Colombo },
    { name: 'Pettah', lat: 6.9355, lng: 79.85, districtId: d.Colombo },
  ]).returning();
  await db.insert(s.routeStops).values(stopRows.map((st, i) => ({
    routeId: r['138'], stopId: st.id, direction: 'OUTBOUND' as const, sequence: i + 1,
  })));

  // Buses: a mix of CTB, private, AC and normal.
  type BusSeed = [string, 'CTB' | 'PRIVATE', 'NORMAL' | 'SEMI_LUXURY' | 'AC', 'ACTIVE' | 'MAINTENANCE' | 'INACTIVE', string, string];
  const busSeeds: BusSeed[] = [
    ['NB-4521', 'CTB', 'NORMAL', 'ACTIVE', 'CTB-MHR', '138'],
    ['NB-4522', 'CTB', 'NORMAL', 'ACTIVE', 'CTB-MHR', '138'],
    ['NB-4610', 'CTB', 'AC', 'ACTIVE', 'CTB-MHR', 'EX1-1'],
    ['NB-4611', 'CTB', 'AC', 'MAINTENANCE', 'CTB-MHR', 'EX1-1'],
    ['NC-2210', 'PRIVATE', 'NORMAL', 'ACTIVE', 'PVT-PET', '138'],
    ['NC-2211', 'PRIVATE', 'SEMI_LUXURY', 'ACTIVE', 'PVT-PET', '120'],
    ['NC-3301', 'PRIVATE', 'AC', 'ACTIVE', 'PVT-PET', '120'],
    ['NB-5101', 'CTB', 'NORMAL', 'ACTIVE', 'CTB-PND', '100'],
    ['NB-5102', 'CTB', 'NORMAL', 'ACTIVE', 'CTB-MRT', '100'],
    ['NB-5103', 'CTB', 'NORMAL', 'INACTIVE', 'CTB-MRT', '100'],
    ['NB-6001', 'CTB', 'NORMAL', 'ACTIVE', 'CTB-KDS', '01'],
    ['NB-6002', 'CTB', 'AC', 'ACTIVE', 'CTB-KDS', '01'],
    ['CP-7710', 'PRIVATE', 'AC', 'ACTIVE', 'PVT-KGS', '01'],
    ['CP-7711', 'PRIVATE', 'NORMAL', 'MAINTENANCE', 'PVT-KGS', '01'],
    ['NB-6501', 'CTB', 'NORMAL', 'ACTIVE', 'CTB-GAL', '02'],
    ['NB-6502', 'CTB', 'AC', 'ACTIVE', 'CTB-GAL', 'EX1-1'],
    ['NB-6900', 'CTB', 'NORMAL', 'ACTIVE', 'CTB-KUR', '05'],
    ['NB-6901', 'CTB', 'NORMAL', 'ACTIVE', 'CTB-KUR', '05'],
    ['NB-4530', 'CTB', 'NORMAL', 'ACTIVE', 'CTB-MHR', '120'],
    ['NC-2290', 'PRIVATE', 'NORMAL', 'INACTIVE', 'PVT-PET', '138'],
  ];
  const busRows = await db.insert(s.buses).values(busSeeds.map(([regNo, operator, serviceClass, status, depotCode, routeNo], i) => ({
    regNo, operator, serviceClass, status,
    fleetNo: (operator === 'CTB' ? 'F' : 'P') + String(101 + i),
    seats: serviceClass === 'AC' ? 45 : 54,
    depotId: dep[depotCode], routeId: r[routeNo],
    ownerName: operator === 'PRIVATE' ? 'Sample Owner ' + (i + 1) : null,
    permitNo: operator === 'PRIVATE' ? 'NTC/' + (5000 + i) : null,
  }))).returning();

  await db.insert(s.devices).values(busRows.slice(0, 16).map((b, i) => ({
    imei: '35' + String(1000000000000 + i * 7919).slice(0, 13),
    model: 'Teltonika 4G',
    simNumber: '07' + String(70000000 + i),
    apiKey: randomBytes(24).toString('hex'),
    busId: b.id,
    lastSeenAt: new Date(),
  })));

  const hash = await bcrypt.hash('Admin@123', 10);
  const staffHash = await bcrypt.hash('Staff@123', 10);
  const userRows = await db.insert(s.users).values([
    { name: 'System Admin', phone: '0770000000', email: 'sysadmin@lumi.lk', passwordHash: hash, role: 'SYSTEM_ADMIN' },
    { name: 'Nimal Perera', phone: '0771111111', email: 'admin.mhr@lumi.lk', passwordHash: hash, role: 'ADMIN', depotId: dep['CTB-MHR'] },
    { name: 'Kasun Silva', phone: '0712000001', passwordHash: staffHash, role: 'DRIVER', depotId: dep['CTB-MHR'], employeeNo: 'D-1001' },
    { name: 'Ruwan Jayasinghe', phone: '0712000002', passwordHash: staffHash, role: 'DRIVER', depotId: dep['CTB-MHR'], employeeNo: 'D-1002' },
    { name: 'Sunil Fernando', phone: '0712000003', passwordHash: staffHash, role: 'DRIVER', depotId: dep['CTB-KDS'], employeeNo: 'D-2001' },
    { name: 'Chaminda Rathnayake', phone: '0712000004', passwordHash: staffHash, role: 'DRIVER', depotId: dep['CTB-GAL'], employeeNo: 'D-3001' },
    { name: 'Amila Bandara', phone: '0713000001', passwordHash: staffHash, role: 'CONDUCTOR', depotId: dep['CTB-MHR'], employeeNo: 'C-1001' },
    { name: 'Tharindu Wickrama', phone: '0713000002', passwordHash: staffHash, role: 'CONDUCTOR', depotId: dep['CTB-MHR'], employeeNo: 'C-1002' },
    { name: 'Saman Kumara', phone: '0713000003', passwordHash: staffHash, role: 'CONDUCTOR', depotId: dep['CTB-KDS'], employeeNo: 'C-2001' },
    { name: 'Pradeep Lakmal', phone: '0713000004', passwordHash: staffHash, role: 'CONDUCTOR', depotId: dep['CTB-GAL'], employeeNo: 'C-3001' },
  ]).returning();

  // Running trips and recent positions for the active buses that have a tracker.
  const centres: Record<string, [number, number]> = {
    '138': [6.866, 79.898], '120': [6.83, 79.93], '100': [6.8, 79.88], '01': [7.1, 80.25],
    '02': [6.4, 80.0], '05': [7.25, 80.15], 'EX1-1': [6.45, 80.05],
  };
  const tracked = busRows.slice(0, 16).filter((b) => b.status === 'ACTIVE');
  const now = Date.now();
  for (const [i, bus] of tracked.entries()) {
    const routeNo = busSeeds[busRows.indexOf(bus)][5];
    const [trip] = await db.insert(s.trips).values({
      busId: bus.id, routeId: bus.routeId!,
      driverId: userRows[2 + (i % 4)].id, conductorId: userRows[6 + (i % 4)].id,
      startedAt: new Date(now - (20 + i * 3) * 60000),
    }).returning();
    const [lat, lng] = centres[routeNo];
    const jitter = (k: number) => ((Math.sin((i + 1) * 12.9898 + k) * 43758.5453) % 1) * 0.03;
    await db.insert(s.positions).values([0, 1, 2].map((k) => ({
      busId: bus.id, tripId: trip.id,
      lat: lat + jitter(1) + k * 0.0004, lng: lng + jitter(2) - k * 0.0004,
      speed: 4 + (i % 5) * 2.5, heading: (i * 47) % 360,
      recordedAt: new Date(now - (2 - k) * 4000 - i * 1500),
    })));
  }

  const levels = ['SEATS', 'STANDING', 'FULL'] as const;
  await db.insert(s.crowdReports).values(tracked.slice(0, 10).map((b, i) => ({
    busId: b.id, level: levels[i % 3], source: i % 2 ? 'PASSENGER' as const : 'CONDUCTOR' as const,
    createdAt: new Date(now - i * 4 * 60000),
  })));

  await db.insert(s.feedback).values([
    { type: 'COMPLAINT', busId: busRows[0].id, routeId: r['138'], message: 'Bus did not stop at Delkanda.' },
    { type: 'RATING', busId: busRows[2].id, routeId: r['EX1-1'], rating: 5, message: 'Clean and on time.' },
    { type: 'INCIDENT', busId: busRows[10].id, routeId: r['01'], message: 'Breakdown near Kadugannawa.' },
    { type: 'STOP_MISSED', busId: busRows[4].id, routeId: r['138'], message: 'Skipped Navinna stop.', status: 'IN_REVIEW' },
  ]);

  console.log('Seed complete.');
  console.log('System admin login: 0770000000 / Admin@123');
  console.log('Depot admin login:  0771111111 / Admin@123');
  process.exit(0);
}

main().catch((e) => { console.error(e); process.exit(1); });
