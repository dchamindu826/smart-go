import Link from 'next/link';
import { and, asc, eq, type SQL } from 'drizzle-orm';
import clsx from 'clsx';
import { db, schema } from '@/db';
import { depotScope, requireAdmin } from '@/lib/auth';
import { ROLE_LABEL, ROLE_TONE } from '@/lib/labels';
import { timeAgo } from '@/lib/queries';
import { Badge, Empty, PageHeader, Table, Td } from '@/components/ui';
import type { Role } from '@/db/schema';
import { StaffFormModal } from './staff-form';

export const dynamic = 'force-dynamic';
const { users, depots } = schema;

const TABS: { key: string; label: string; role?: Role }[] = [
  { key: 'all', label: 'Everyone' },
  { key: 'DRIVER', label: 'Drivers', role: 'DRIVER' },
  { key: 'CONDUCTOR', label: 'Conductors', role: 'CONDUCTOR' },
  { key: 'ADMIN', label: 'Admins', role: 'ADMIN' },
  { key: 'SYSTEM_ADMIN', label: 'System admins', role: 'SYSTEM_ADMIN' },
];

export default async function StaffPage({ searchParams }: { searchParams: Promise<{ role?: string }> }) {
  const session = await requireAdmin();
  const scope = depotScope(session);
  const { role } = await searchParams;
  const tab = TABS.find((t) => t.key === role) ?? TABS[0];
  const roles: Role[] = session.role === 'SYSTEM_ADMIN' ? ['SYSTEM_ADMIN', 'ADMIN', 'DRIVER', 'CONDUCTOR'] : ['DRIVER', 'CONDUCTOR'];

  const where: SQL[] = [];
  if (scope) where.push(eq(users.depotId, scope));
  if (tab.role) where.push(eq(users.role, tab.role));

  const [rows, depotList] = await Promise.all([
    db.select({ user: users, depot: depots.name }).from(users).leftJoin(depots, eq(users.depotId, depots.id))
      .where(where.length ? and(...where) : undefined).orderBy(asc(users.role), asc(users.name)),
    db.select({ id: depots.id, name: depots.name }).from(depots).orderBy(asc(depots.name)),
  ]);

  return (
    <>
      <PageHeader
        title="Staff"
        subtitle="Drivers and conductors sign in on the mobile app; admins use this console"
        action={<StaffFormModal roles={roles} depots={depotList} lockDepot={!!scope} />}
      />
      <nav className="mb-4 flex gap-2 overflow-x-auto pb-1" aria-label="Filter by role">
        {TABS.filter((t) => !scope || !t.role || roles.includes(t.role)).map((t) => (
          <Link
            key={t.key}
            href={t.key === 'all' ? '/staff' : `/staff?role=${t.key}`}
            aria-current={t.key === tab.key ? 'page' : undefined}
            className={clsx('h-10 shrink-0 rounded-2xl px-4 text-sm font-semibold leading-10',
              t.key === tab.key ? 'bg-ink text-bg' : 'border border-line bg-card text-muted hover:text-ink')}
          >
            {t.label}
          </Link>
        ))}
      </nav>

      {rows.length === 0 ? <Empty>No staff in this group yet.</Empty> : (
        <Table head={['Name', 'Role', 'Phone', 'Depot', 'Last sign-in', 'Status', '']}>
          {rows.map(({ user, depot }) => (
            <tr key={user.id}>
              <Td>
                <span className="flex items-center gap-3">
                  <span className={`tone-${ROLE_TONE[user.role]} flex h-9 w-9 shrink-0 items-center justify-center rounded-xl text-sm font-bold`}>
                    {user.name.split(' ').map((p) => p[0]).slice(0, 2).join('')}
                  </span>
                  <span>
                    <span className="block font-bold">{user.name}</span>
                    <span className="text-xs text-muted">{user.employeeNo ?? user.email ?? '—'}</span>
                  </span>
                </span>
              </Td>
              <Td><Badge tone={ROLE_TONE[user.role]}>{ROLE_LABEL[user.role]}</Badge></Td>
              <Td className="font-mono text-xs">{user.phone}</Td>
              <Td>{depot ?? <span className="text-muted">All depots</span>}</Td>
              <Td className="text-muted">{user.lastLoginAt ? timeAgo(user.lastLoginAt) : 'Never'}</Td>
              <Td><Badge tone={user.isActive ? 'green' : 'gray'}>{user.isActive ? 'Active' : 'Disabled'}</Badge></Td>
              <Td className="text-right">
                {roles.includes(user.role) && <StaffFormModal person={user} roles={roles} depots={depotList} lockDepot={!!scope} />}
              </Td>
            </tr>
          ))}
        </Table>
      )}
    </>
  );
}
