import { eq } from 'drizzle-orm';
import { requireAdmin } from '@/lib/auth';
import { db, schema } from '@/db';
import { ROLE_LABEL } from '@/lib/labels';
import { Sidebar } from '@/components/sidebar';
import { logout } from '../login/actions';

export default async function AdminLayout({ children }: { children: React.ReactNode }) {
  const session = await requireAdmin();
  const depot = session.depotId
    ? await db.query.depots.findFirst({ where: eq(schema.depots.id, session.depotId), columns: { name: true } })
    : null;

  return (
    <div className="lg:flex lg:gap-4 lg:p-4">
      <Sidebar user={{ name: session.name, roleLabel: ROLE_LABEL[session.role], depot: depot?.name ?? null }} logout={logout} />
      <main className="min-w-0 flex-1 p-4 lg:p-4 lg:pt-6">{children}</main>
    </div>
  );
}
