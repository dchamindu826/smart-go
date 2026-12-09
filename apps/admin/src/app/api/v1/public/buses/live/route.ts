import { latestPositions } from '@/lib/queries';
import { json } from '@/lib/api';

export const dynamic = 'force-dynamic';

/** Latest bus positions. Optional ?route=138. No login needed. */
export async function GET(req: Request) {
  const route = new URL(req.url).searchParams.get('route');
  const buses = await latestPositions({ routeNumber: route ? route.slice(0, 20) : null });
  return json({ buses, at: new Date().toISOString() });
}
