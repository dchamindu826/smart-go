import { eq } from 'drizzle-orm';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { db, schema } from '@/db';
import { signToken } from '@/lib/jwt';
import { error, json } from '@/lib/api';

const body = z.object({ phone: z.string().min(9).max(20), password: z.string().min(1).max(200) });

/** Login for the Flutter apps (drivers, conductors, admins). Returns a Bearer token. */
export async function POST(req: Request) {
  const parsed = body.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return error('Phone and password are required.');
  const user = await db.query.users.findFirst({ where: eq(schema.users.phone, parsed.data.phone.trim()) });
  if (!user || !user.isActive || !(await bcrypt.compare(parsed.data.password, user.passwordHash))) {
    return error('Phone number or password is wrong.', 401);
  }
  await db.update(schema.users).set({ lastLoginAt: new Date() }).where(eq(schema.users.id, user.id));
  const token = await signToken({ sub: user.id, name: user.name, role: user.role, depotId: user.depotId }, '30d');
  return json({ token, user: { id: user.id, name: user.name, role: user.role, depotId: user.depotId } });
}
