import { desc, eq } from 'drizzle-orm';
import { Star } from 'lucide-react';
import { db, schema } from '@/db';
import { requireAdmin } from '@/lib/auth';
import { timeAgo } from '@/lib/queries';
import { Badge, Button, Card, Empty, PageHeader, type Tone } from '@/components/ui';
import { setFeedbackStatus } from './actions';

export const dynamic = 'force-dynamic';

const TYPE: Record<string, { label: string; tone: Tone }> = {
  RATING: { label: 'Rating', tone: 'green' }, COMPLAINT: { label: 'Complaint', tone: 'red' },
  INCIDENT: { label: 'Incident', tone: 'amber' }, STOP_MISSED: { label: 'Stop missed', tone: 'violet' }, OTHER: { label: 'Other', tone: 'gray' },
};
const STATUS: Record<string, { label: string; tone: Tone; next?: string; action?: string }> = {
  NEW: { label: 'New', tone: 'blue', next: 'IN_REVIEW', action: 'Start review' },
  IN_REVIEW: { label: 'In review', tone: 'amber', next: 'RESOLVED', action: 'Mark resolved' },
  RESOLVED: { label: 'Resolved', tone: 'green' },
};

export default async function FeedbackPage() {
  await requireAdmin();
  const rows = await db.select({ f: schema.feedback, regNo: schema.buses.regNo, route: schema.routes.number })
    .from(schema.feedback)
    .leftJoin(schema.buses, eq(schema.feedback.busId, schema.buses.id))
    .leftJoin(schema.routes, eq(schema.feedback.routeId, schema.routes.id))
    .orderBy(desc(schema.feedback.createdAt)).limit(100);

  return (
    <>
      <PageHeader title="Feedback" subtitle="Ratings, complaints and incidents from passengers" />
      {rows.length === 0 ? <Empty>No feedback yet.</Empty> : (
        <div className="grid gap-4 md:grid-cols-2">
          {rows.map(({ f, regNo, route }) => (
            <Card key={f.id} className="flex flex-col gap-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div className="flex gap-1.5"><Badge tone={TYPE[f.type].tone}>{TYPE[f.type].label}</Badge><Badge tone={STATUS[f.status].tone}>{STATUS[f.status].label}</Badge></div>
                <span className="text-xs text-muted">{timeAgo(f.createdAt)}</span>
              </div>
              <p className="font-semibold">{f.message ?? 'No message'}</p>
              {f.rating != null && (
                <span className="flex gap-0.5" role="img" aria-label={`${f.rating} out of 5`}>
                  {[1, 2, 3, 4, 5].map((i) => <Star key={i} size={16} className={i <= f.rating! ? 'fill-[var(--amber-fg)] text-[var(--amber-fg)]' : 'text-line'} />)}
                </span>
              )}
              <div className="mt-auto flex items-center justify-between gap-2 border-t border-line pt-3">
                <span className="text-sm text-muted">{route ? `Route ${route}` : 'No route'} · {regNo ?? 'No bus'}</span>
                {STATUS[f.status].next && (
                  <form action={setFeedbackStatus}>
                    <input type="hidden" name="id" value={f.id} />
                    <input type="hidden" name="status" value={STATUS[f.status].next} />
                    <Button variant="secondary" className="h-9">{STATUS[f.status].action}</Button>
                  </form>
                )}
              </div>
            </Card>
          ))}
        </div>
      )}
    </>
  );
}
