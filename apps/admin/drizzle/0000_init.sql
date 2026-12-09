CREATE TYPE "public"."bus_status" AS ENUM('ACTIVE', 'MAINTENANCE', 'INACTIVE');--> statement-breakpoint
CREATE TYPE "public"."crowd_level" AS ENUM('SEATS', 'STANDING', 'FULL');--> statement-breakpoint
CREATE TYPE "public"."direction" AS ENUM('OUTBOUND', 'INBOUND');--> statement-breakpoint
CREATE TYPE "public"."feedback_status" AS ENUM('NEW', 'IN_REVIEW', 'RESOLVED');--> statement-breakpoint
CREATE TYPE "public"."feedback_type" AS ENUM('RATING', 'COMPLAINT', 'INCIDENT', 'STOP_MISSED', 'OTHER');--> statement-breakpoint
CREATE TYPE "public"."operator" AS ENUM('CTB', 'PRIVATE');--> statement-breakpoint
CREATE TYPE "public"."report_source" AS ENUM('PASSENGER', 'CONDUCTOR', 'DEVICE');--> statement-breakpoint
CREATE TYPE "public"."role" AS ENUM('SYSTEM_ADMIN', 'ADMIN', 'DRIVER', 'CONDUCTOR');--> statement-breakpoint
CREATE TYPE "public"."service_class" AS ENUM('NORMAL', 'SEMI_LUXURY', 'AC');--> statement-breakpoint
CREATE TYPE "public"."stop_source" AS ENUM('MANUAL', 'AUTO_DETECTED', 'CROWD');--> statement-breakpoint
CREATE TYPE "public"."trip_status" AS ENUM('RUNNING', 'COMPLETED', 'CANCELLED');--> statement-breakpoint
CREATE TABLE "buses" (
	"id" serial PRIMARY KEY NOT NULL,
	"reg_no" varchar(20) NOT NULL,
	"fleet_no" varchar(20),
	"operator" "operator" NOT NULL,
	"service_class" "service_class" DEFAULT 'NORMAL' NOT NULL,
	"seats" smallint DEFAULT 54 NOT NULL,
	"status" "bus_status" DEFAULT 'ACTIVE' NOT NULL,
	"depot_id" integer,
	"route_id" integer,
	"owner_name" varchar(120),
	"permit_no" varchar(40),
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "buses_reg_no_unique" UNIQUE("reg_no")
);
--> statement-breakpoint
CREATE TABLE "crowd_reports" (
	"id" serial PRIMARY KEY NOT NULL,
	"bus_id" integer NOT NULL,
	"trip_id" integer,
	"level" "crowd_level" NOT NULL,
	"source" "report_source" NOT NULL,
	"device_id" uuid,
	"user_id" integer,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "depots" (
	"id" serial PRIMARY KEY NOT NULL,
	"name" varchar(120) NOT NULL,
	"code" varchar(20) NOT NULL,
	"district_id" integer NOT NULL,
	"operator" "operator" DEFAULT 'CTB' NOT NULL,
	"address" text,
	"phone" varchar(20),
	"lat" double precision,
	"lng" double precision,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "depots_code_unique" UNIQUE("code")
);
--> statement-breakpoint
CREATE TABLE "devices" (
	"id" serial PRIMARY KEY NOT NULL,
	"imei" varchar(20) NOT NULL,
	"model" varchar(60),
	"sim_number" varchar(20),
	"api_key" varchar(64) NOT NULL,
	"bus_id" integer,
	"last_seen_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "devices_imei_unique" UNIQUE("imei"),
	CONSTRAINT "devices_api_key_unique" UNIQUE("api_key"),
	CONSTRAINT "devices_bus_id_unique" UNIQUE("bus_id")
);
--> statement-breakpoint
CREATE TABLE "districts" (
	"id" serial PRIMARY KEY NOT NULL,
	"name" varchar(60) NOT NULL,
	"province" varchar(60) NOT NULL,
	CONSTRAINT "districts_name_unique" UNIQUE("name")
);
--> statement-breakpoint
CREATE TABLE "feedback" (
	"id" serial PRIMARY KEY NOT NULL,
	"type" "feedback_type" NOT NULL,
	"bus_id" integer,
	"route_id" integer,
	"rating" smallint,
	"message" text,
	"device_id" uuid,
	"status" "feedback_status" DEFAULT 'NEW' NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "positions" (
	"id" bigserial PRIMARY KEY NOT NULL,
	"bus_id" integer NOT NULL,
	"trip_id" integer,
	"lat" double precision NOT NULL,
	"lng" double precision NOT NULL,
	"speed" double precision,
	"heading" double precision,
	"recorded_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "route_depots" (
	"route_id" integer NOT NULL,
	"depot_id" integer NOT NULL,
	CONSTRAINT "route_depots_route_id_depot_id_pk" PRIMARY KEY("route_id","depot_id")
);
--> statement-breakpoint
CREATE TABLE "route_stops" (
	"route_id" integer NOT NULL,
	"stop_id" integer NOT NULL,
	"direction" "direction" NOT NULL,
	"sequence" smallint NOT NULL,
	CONSTRAINT "route_stops_route_id_direction_sequence_pk" PRIMARY KEY("route_id","direction","sequence")
);
--> statement-breakpoint
CREATE TABLE "routes" (
	"id" serial PRIMARY KEY NOT NULL,
	"number" varchar(20) NOT NULL,
	"name" varchar(160) NOT NULL,
	"origin" varchar(80) NOT NULL,
	"destination" varchar(80) NOT NULL,
	"distance_km" double precision,
	"is_expressway" boolean DEFAULT false NOT NULL,
	"is_active" boolean DEFAULT true NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "stops" (
	"id" serial PRIMARY KEY NOT NULL,
	"name" varchar(120) NOT NULL,
	"lat" double precision NOT NULL,
	"lng" double precision NOT NULL,
	"district_id" integer,
	"source" "stop_source" DEFAULT 'MANUAL' NOT NULL,
	"verified" boolean DEFAULT true NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "trips" (
	"id" serial PRIMARY KEY NOT NULL,
	"bus_id" integer NOT NULL,
	"route_id" integer NOT NULL,
	"driver_id" integer,
	"conductor_id" integer,
	"direction" "direction" DEFAULT 'OUTBOUND' NOT NULL,
	"status" "trip_status" DEFAULT 'RUNNING' NOT NULL,
	"started_at" timestamp with time zone DEFAULT now() NOT NULL,
	"ended_at" timestamp with time zone
);
--> statement-breakpoint
CREATE TABLE "users" (
	"id" serial PRIMARY KEY NOT NULL,
	"name" varchar(120) NOT NULL,
	"phone" varchar(20) NOT NULL,
	"email" varchar(160),
	"password_hash" text NOT NULL,
	"role" "role" NOT NULL,
	"depot_id" integer,
	"employee_no" varchar(30),
	"is_active" boolean DEFAULT true NOT NULL,
	"last_login_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "users_phone_unique" UNIQUE("phone"),
	CONSTRAINT "users_email_unique" UNIQUE("email")
);
--> statement-breakpoint
ALTER TABLE "buses" ADD CONSTRAINT "buses_depot_id_depots_id_fk" FOREIGN KEY ("depot_id") REFERENCES "public"."depots"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "buses" ADD CONSTRAINT "buses_route_id_routes_id_fk" FOREIGN KEY ("route_id") REFERENCES "public"."routes"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "crowd_reports" ADD CONSTRAINT "crowd_reports_bus_id_buses_id_fk" FOREIGN KEY ("bus_id") REFERENCES "public"."buses"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "crowd_reports" ADD CONSTRAINT "crowd_reports_trip_id_trips_id_fk" FOREIGN KEY ("trip_id") REFERENCES "public"."trips"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "crowd_reports" ADD CONSTRAINT "crowd_reports_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "depots" ADD CONSTRAINT "depots_district_id_districts_id_fk" FOREIGN KEY ("district_id") REFERENCES "public"."districts"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "devices" ADD CONSTRAINT "devices_bus_id_buses_id_fk" FOREIGN KEY ("bus_id") REFERENCES "public"."buses"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "feedback" ADD CONSTRAINT "feedback_bus_id_buses_id_fk" FOREIGN KEY ("bus_id") REFERENCES "public"."buses"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "feedback" ADD CONSTRAINT "feedback_route_id_routes_id_fk" FOREIGN KEY ("route_id") REFERENCES "public"."routes"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "positions" ADD CONSTRAINT "positions_bus_id_buses_id_fk" FOREIGN KEY ("bus_id") REFERENCES "public"."buses"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "positions" ADD CONSTRAINT "positions_trip_id_trips_id_fk" FOREIGN KEY ("trip_id") REFERENCES "public"."trips"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "route_depots" ADD CONSTRAINT "route_depots_route_id_routes_id_fk" FOREIGN KEY ("route_id") REFERENCES "public"."routes"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "route_depots" ADD CONSTRAINT "route_depots_depot_id_depots_id_fk" FOREIGN KEY ("depot_id") REFERENCES "public"."depots"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "route_stops" ADD CONSTRAINT "route_stops_route_id_routes_id_fk" FOREIGN KEY ("route_id") REFERENCES "public"."routes"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "route_stops" ADD CONSTRAINT "route_stops_stop_id_stops_id_fk" FOREIGN KEY ("stop_id") REFERENCES "public"."stops"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "stops" ADD CONSTRAINT "stops_district_id_districts_id_fk" FOREIGN KEY ("district_id") REFERENCES "public"."districts"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "trips" ADD CONSTRAINT "trips_bus_id_buses_id_fk" FOREIGN KEY ("bus_id") REFERENCES "public"."buses"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "trips" ADD CONSTRAINT "trips_route_id_routes_id_fk" FOREIGN KEY ("route_id") REFERENCES "public"."routes"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "trips" ADD CONSTRAINT "trips_driver_id_users_id_fk" FOREIGN KEY ("driver_id") REFERENCES "public"."users"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "trips" ADD CONSTRAINT "trips_conductor_id_users_id_fk" FOREIGN KEY ("conductor_id") REFERENCES "public"."users"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "users" ADD CONSTRAINT "users_depot_id_depots_id_fk" FOREIGN KEY ("depot_id") REFERENCES "public"."depots"("id") ON DELETE no action ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "buses_depot_idx" ON "buses" USING btree ("depot_id");--> statement-breakpoint
CREATE INDEX "buses_route_idx" ON "buses" USING btree ("route_id");--> statement-breakpoint
CREATE INDEX "crowd_bus_time_idx" ON "crowd_reports" USING btree ("bus_id","created_at");--> statement-breakpoint
CREATE INDEX "depots_district_idx" ON "depots" USING btree ("district_id");--> statement-breakpoint
CREATE INDEX "positions_bus_time_idx" ON "positions" USING btree ("bus_id","recorded_at");--> statement-breakpoint
CREATE UNIQUE INDEX "routes_number_name_idx" ON "routes" USING btree ("number","name");--> statement-breakpoint
CREATE INDEX "trips_bus_status_idx" ON "trips" USING btree ("bus_id","status");--> statement-breakpoint
CREATE INDEX "users_role_idx" ON "users" USING btree ("role");--> statement-breakpoint
CREATE INDEX "users_depot_idx" ON "users" USING btree ("depot_id");