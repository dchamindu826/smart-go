import {
  pgTable, pgEnum, serial, integer, bigserial, text, varchar, boolean, doublePrecision,
  timestamp, primaryKey, index, uniqueIndex, smallint, uuid,
} from 'drizzle-orm/pg-core';
import { relations } from 'drizzle-orm';

// ---------- Enums ----------
export const roleEnum = pgEnum('role', ['SYSTEM_ADMIN', 'ADMIN', 'DRIVER', 'CONDUCTOR']);
export const operatorEnum = pgEnum('operator', ['CTB', 'PRIVATE']);
export const serviceClassEnum = pgEnum('service_class', ['NORMAL', 'SEMI_LUXURY', 'AC']);
export const busStatusEnum = pgEnum('bus_status', ['ACTIVE', 'MAINTENANCE', 'INACTIVE']);
export const directionEnum = pgEnum('direction', ['OUTBOUND', 'INBOUND']);
export const tripStatusEnum = pgEnum('trip_status', ['RUNNING', 'COMPLETED', 'CANCELLED']);
export const stopSourceEnum = pgEnum('stop_source', ['MANUAL', 'AUTO_DETECTED', 'CROWD']);
export const crowdLevelEnum = pgEnum('crowd_level', ['SEATS', 'STANDING', 'FULL']);
export const reportSourceEnum = pgEnum('report_source', ['PASSENGER', 'CONDUCTOR', 'DEVICE']);
export const feedbackTypeEnum = pgEnum('feedback_type', ['RATING', 'COMPLAINT', 'INCIDENT', 'STOP_MISSED', 'OTHER']);
export const feedbackStatusEnum = pgEnum('feedback_status', ['NEW', 'IN_REVIEW', 'RESOLVED']);

const createdAt = () => timestamp('created_at', { withTimezone: true }).defaultNow().notNull();

// ---------- Places ----------
export const districts = pgTable('districts', {
  id: serial('id').primaryKey(),
  name: varchar('name', { length: 60 }).notNull().unique(),
  province: varchar('province', { length: 60 }).notNull(),
});

export const depots = pgTable('depots', {
  id: serial('id').primaryKey(),
  name: varchar('name', { length: 120 }).notNull(),
  code: varchar('code', { length: 20 }).notNull().unique(),
  districtId: integer('district_id').notNull().references(() => districts.id),
  operator: operatorEnum('operator').notNull().default('CTB'),
  address: text('address'),
  phone: varchar('phone', { length: 20 }),
  lat: doublePrecision('lat'),
  lng: doublePrecision('lng'),
  createdAt: createdAt(),
}, (t) => [index('depots_district_idx').on(t.districtId)]);

// ---------- Routes and stops ----------
export const routes = pgTable('routes', {
  id: serial('id').primaryKey(),
  number: varchar('number', { length: 20 }).notNull(),
  name: varchar('name', { length: 160 }).notNull(),
  origin: varchar('origin', { length: 80 }).notNull(),
  destination: varchar('destination', { length: 80 }).notNull(),
  distanceKm: doublePrecision('distance_km'),
  isExpressway: boolean('is_expressway').notNull().default(false),
  isActive: boolean('is_active').notNull().default(true),
  createdAt: createdAt(),
}, (t) => [uniqueIndex('routes_number_name_idx').on(t.number, t.name)]);

export const routeDepots = pgTable('route_depots', {
  routeId: integer('route_id').notNull().references(() => routes.id, { onDelete: 'cascade' }),
  depotId: integer('depot_id').notNull().references(() => depots.id, { onDelete: 'cascade' }),
}, (t) => [primaryKey({ columns: [t.routeId, t.depotId] })]);

export const stops = pgTable('stops', {
  id: serial('id').primaryKey(),
  name: varchar('name', { length: 120 }).notNull(),
  lat: doublePrecision('lat').notNull(),
  lng: doublePrecision('lng').notNull(),
  districtId: integer('district_id').references(() => districts.id),
  source: stopSourceEnum('source').notNull().default('MANUAL'),
  verified: boolean('verified').notNull().default(true),
  createdAt: createdAt(),
});

export const routeStops = pgTable('route_stops', {
  routeId: integer('route_id').notNull().references(() => routes.id, { onDelete: 'cascade' }),
  stopId: integer('stop_id').notNull().references(() => stops.id, { onDelete: 'cascade' }),
  direction: directionEnum('direction').notNull(),
  sequence: smallint('sequence').notNull(),
}, (t) => [primaryKey({ columns: [t.routeId, t.direction, t.sequence] })]);

// ---------- Fleet ----------
export const buses = pgTable('buses', {
  id: serial('id').primaryKey(),
  regNo: varchar('reg_no', { length: 20 }).notNull().unique(),
  fleetNo: varchar('fleet_no', { length: 20 }),
  operator: operatorEnum('operator').notNull(),
  serviceClass: serviceClassEnum('service_class').notNull().default('NORMAL'),
  seats: smallint('seats').notNull().default(54),
  status: busStatusEnum('status').notNull().default('ACTIVE'),
  depotId: integer('depot_id').references(() => depots.id),
  routeId: integer('route_id').references(() => routes.id),
  ownerName: varchar('owner_name', { length: 120 }),
  permitNo: varchar('permit_no', { length: 40 }),
  createdAt: createdAt(),
}, (t) => [index('buses_depot_idx').on(t.depotId), index('buses_route_idx').on(t.routeId)]);

export const devices = pgTable('devices', {
  id: serial('id').primaryKey(),
  imei: varchar('imei', { length: 20 }).notNull().unique(),
  model: varchar('model', { length: 60 }),
  simNumber: varchar('sim_number', { length: 20 }),
  apiKey: varchar('api_key', { length: 64 }).notNull().unique(),
  busId: integer('bus_id').unique().references(() => buses.id, { onDelete: 'set null' }),
  lastSeenAt: timestamp('last_seen_at', { withTimezone: true }),
  createdAt: createdAt(),
});

// ---------- People ----------
export const users = pgTable('users', {
  id: serial('id').primaryKey(),
  name: varchar('name', { length: 120 }).notNull(),
  phone: varchar('phone', { length: 20 }).notNull().unique(),
  email: varchar('email', { length: 160 }).unique(),
  passwordHash: text('password_hash').notNull(),
  role: roleEnum('role').notNull(),
  depotId: integer('depot_id').references(() => depots.id),
  employeeNo: varchar('employee_no', { length: 30 }),
  isActive: boolean('is_active').notNull().default(true),
  lastLoginAt: timestamp('last_login_at', { withTimezone: true }),
  createdAt: createdAt(),
}, (t) => [index('users_role_idx').on(t.role), index('users_depot_idx').on(t.depotId)]);

// ---------- Operations ----------
export const trips = pgTable('trips', {
  id: serial('id').primaryKey(),
  busId: integer('bus_id').notNull().references(() => buses.id),
  routeId: integer('route_id').notNull().references(() => routes.id),
  driverId: integer('driver_id').references(() => users.id),
  conductorId: integer('conductor_id').references(() => users.id),
  direction: directionEnum('direction').notNull().default('OUTBOUND'),
  status: tripStatusEnum('status').notNull().default('RUNNING'),
  startedAt: timestamp('started_at', { withTimezone: true }).defaultNow().notNull(),
  endedAt: timestamp('ended_at', { withTimezone: true }),
}, (t) => [index('trips_bus_status_idx').on(t.busId, t.status)]);

export const positions = pgTable('positions', {
  id: bigserial('id', { mode: 'number' }).primaryKey(),
  busId: integer('bus_id').notNull().references(() => buses.id, { onDelete: 'cascade' }),
  tripId: integer('trip_id').references(() => trips.id),
  lat: doublePrecision('lat').notNull(),
  lng: doublePrecision('lng').notNull(),
  speed: doublePrecision('speed'),     // metres per second
  heading: doublePrecision('heading'), // degrees
  recordedAt: timestamp('recorded_at', { withTimezone: true }).defaultNow().notNull(),
}, (t) => [index('positions_bus_time_idx').on(t.busId, t.recordedAt)]);

export const crowdReports = pgTable('crowd_reports', {
  id: serial('id').primaryKey(),
  busId: integer('bus_id').notNull().references(() => buses.id, { onDelete: 'cascade' }),
  tripId: integer('trip_id').references(() => trips.id),
  level: crowdLevelEnum('level').notNull(),
  source: reportSourceEnum('source').notNull(),
  deviceId: uuid('device_id'),
  userId: integer('user_id').references(() => users.id),
  createdAt: createdAt(),
}, (t) => [index('crowd_bus_time_idx').on(t.busId, t.createdAt)]);

export const feedback = pgTable('feedback', {
  id: serial('id').primaryKey(),
  type: feedbackTypeEnum('type').notNull(),
  busId: integer('bus_id').references(() => buses.id, { onDelete: 'set null' }),
  routeId: integer('route_id').references(() => routes.id, { onDelete: 'set null' }),
  rating: smallint('rating'),
  message: text('message'),
  deviceId: uuid('device_id'),
  status: feedbackStatusEnum('status').notNull().default('NEW'),
  createdAt: createdAt(),
});

// ---------- Relations ----------
export const districtsRelations = relations(districts, ({ many }) => ({ depots: many(depots) }));
export const depotsRelations = relations(depots, ({ one, many }) => ({
  district: one(districts, { fields: [depots.districtId], references: [districts.id] }),
  buses: many(buses),
  routeDepots: many(routeDepots),
}));
export const routesRelations = relations(routes, ({ many }) => ({ routeDepots: many(routeDepots), buses: many(buses) }));
export const routeDepotsRelations = relations(routeDepots, ({ one }) => ({
  route: one(routes, { fields: [routeDepots.routeId], references: [routes.id] }),
  depot: one(depots, { fields: [routeDepots.depotId], references: [depots.id] }),
}));
export const busesRelations = relations(buses, ({ one }) => ({
  depot: one(depots, { fields: [buses.depotId], references: [depots.id] }),
  route: one(routes, { fields: [buses.routeId], references: [routes.id] }),
  device: one(devices, { fields: [buses.id], references: [devices.busId] }),
}));
export const devicesRelations = relations(devices, ({ one }) => ({
  bus: one(buses, { fields: [devices.busId], references: [buses.id] }),
}));
export const usersRelations = relations(users, ({ one }) => ({
  depot: one(depots, { fields: [users.depotId], references: [depots.id] }),
}));

export type Role = (typeof roleEnum.enumValues)[number];
