'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useState } from 'react';
import clsx from 'clsx';
import { Building2, Bus, LayoutDashboard, LogOut, Map, Menu, MessageSquareWarning, Route, Users, X } from 'lucide-react';
import { Logo } from './brand';
import { ThemeToggle } from './theme';

const NAV = [
  { href: '/dashboard', label: 'Dashboard', icon: LayoutDashboard },
  { href: '/live', label: 'Live map', icon: Map },
  { href: '/buses', label: 'Buses', icon: Bus },
  { href: '/routes', label: 'Routes', icon: Route },
  { href: '/depots', label: 'Depots & districts', icon: Building2 },
  { href: '/staff', label: 'Staff', icon: Users },
  { href: '/feedback', label: 'Feedback', icon: MessageSquareWarning },
];

export function Sidebar({ user, logout }: { user: { name: string; roleLabel: string; depot: string | null }; logout: () => Promise<void> }) {
  const pathname = usePathname();
  const [open, setOpen] = useState(false);

  const nav = (
    <nav className="flex flex-col gap-1" aria-label="Main">
      {NAV.map(({ href, label, icon: Icon }) => {
        const active = pathname === href || pathname.startsWith(href + '/');
        return (
          <Link
            key={href}
            href={href}
            onClick={() => setOpen(false)}
            aria-current={active ? 'page' : undefined}
            className={clsx(
              'flex h-11 items-center gap-3 rounded-2xl px-3 text-sm font-semibold transition-colors',
              active ? 'bg-brand text-brand-ink' : 'text-muted hover:bg-soft hover:text-ink',
            )}
          >
            <Icon size={18} /> {label}
          </Link>
        );
      })}
    </nav>
  );

  const footer = (
    <div className="mt-auto flex flex-col gap-3">
      <div className="rounded-2xl bg-soft p-3">
        <p className="truncate text-sm font-bold">{user.name}</p>
        <p className="truncate text-xs text-muted">{user.roleLabel}{user.depot ? ' · ' + user.depot : ''}</p>
      </div>
      <div className="flex gap-2">
        <ThemeToggle />
        <form action={logout} className="flex-1">
          <button className="inline-flex h-11 w-full items-center justify-center gap-2 rounded-2xl border border-line bg-card text-sm font-semibold hover:bg-soft">
            <LogOut size={16} /> Sign out
          </button>
        </form>
      </div>
    </div>
  );

  return (
    <>
      {/* Mobile top bar */}
      <div className="sticky top-0 z-30 flex items-center justify-between border-b border-line bg-card/90 px-4 py-3 backdrop-blur lg:hidden">
        <Logo />
        <button type="button" onClick={() => setOpen(true)} aria-label="Open menu" className="rounded-xl p-2 hover:bg-soft"><Menu /></button>
      </div>

      {open && (
        <div className="fixed inset-0 z-40 bg-black/50 lg:hidden" onClick={() => setOpen(false)}>
          <aside className="flex h-full w-72 flex-col gap-6 bg-card p-4" onClick={(e) => e.stopPropagation()}>
            <div className="flex items-center justify-between">
              <Logo />
              <button type="button" onClick={() => setOpen(false)} aria-label="Close menu" className="rounded-xl p-2 hover:bg-soft"><X /></button>
            </div>
            {nav}
            {footer}
          </aside>
        </div>
      )}

      <aside className="sticky top-4 hidden h-[calc(100dvh-2rem)] w-64 shrink-0 flex-col gap-8 rounded-[1.75rem] border border-line bg-card p-4 lg:flex">
        <div className="px-1 pt-1"><Logo /></div>
        {nav}
        {footer}
      </aside>
    </>
  );
}
