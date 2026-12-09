// Production setup: adds the 25 districts and the first system admin. Adds no sample data.
// Safe to run again: existing districts are kept, and an existing phone number is not changed.
//
//   npm run db:setup -- --name "Your Name" --phone 0771234567 --password "a long password"
import 'dotenv/config';
import bcrypt from 'bcryptjs';
import { eq } from 'drizzle-orm';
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

function arg(name: string): string | undefined {
  const i = process.argv.indexOf(`--${name}`);
  return i >= 0 ? process.argv[i + 1] : undefined;
}

async function main() {
  const added = await db.insert(s.districts)
    .values(DISTRICTS.map(([name, province]) => ({ name, province })))
    .onConflictDoNothing()
    .returning();
  console.log(`Districts: ${added.length} added, ${DISTRICTS.length - added.length} already there.`);

  const name = arg('name');
  const phone = arg('phone');
  const password = arg('password');
  if (!name || !phone || !password) {
    console.log('No admin given. To add the first system admin:');
    console.log('  npm run db:setup -- --name "Your Name" --phone 0771234567 --password "a long password"');
    return;
  }
  if (!/^0\d{9}$/.test(phone)) throw new Error('Phone must be 10 digits starting with 0, e.g. 0771234567');
  if (password.length < 10) throw new Error('Use a password of at least 10 characters');

  const existing = await db.select({ id: s.users.id }).from(s.users).where(eq(s.users.phone, phone));
  if (existing.length > 0) {
    console.log(`A user with phone ${phone} already exists; not changed.`);
    return;
  }
  await db.insert(s.users).values({
    name,
    phone,
    passwordHash: await bcrypt.hash(password, 10),
    role: 'SYSTEM_ADMIN',
  });
  console.log(`System admin ${name} (${phone}) added. Sign in at /login.`);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error instanceof Error ? error.message : error);
    process.exit(1);
  });
