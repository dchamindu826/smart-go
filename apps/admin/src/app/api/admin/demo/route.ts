import { z } from 'zod';
import { getSession } from '@/lib/auth';
import { WEB_ROLES } from '@/lib/jwt';
import { error, json } from '@/lib/api';
import { demoState, startDemo, stopDemo } from '@/lib/demo-runner';

export const dynamic = 'force-dynamic';

async function webUser() {
  const session = await getSession();
  return session && WEB_ROLES.includes(session.role) ? session : null;
}

/** The demo's state. ?scene=1 adds the route and rail lines (sent once, when the map opens). */
export async function GET(req: Request) {
  if (!(await webUser())) return error('Sign in first.', 401);
  const withScene = new URL(req.url).searchParams.get('scene') === '1';
  return json(demoState(withScene));
}

const action = z.object({
  action: z.enum(['start', 'stop', 'speed']),
  speed: z.number().refine((n) => [1, 5, 20].includes(n)).optional(),
});

/** Start or stop the demo, or change its speed. System admins only. */
export async function POST(req: Request) {
  const session = await webUser();
  if (!session) return error('Sign in first.', 401);
  if (session.role !== 'SYSTEM_ADMIN') return error('Only a system admin can start or stop the demo.', 403);
  const parsed = action.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return error('Unknown action.');
  const { action: what, speed } = parsed.data;
  try {
    if (what === 'stop') await stopDemo();
    else await startDemo(speed ?? 1);
  } catch (e) {
    return error('Could not start the demo: ' + (e instanceof Error ? e.message : 'unknown error'), 500);
  }
  return json(demoState(what === 'start'));
}
