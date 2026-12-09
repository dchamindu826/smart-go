import { redirect } from 'next/navigation';
import { getSession } from '@/lib/auth';
import { Logo } from '@/components/brand';
import { ThemeToggle } from '@/components/theme';
import { LoginForm } from './login-form';

export const metadata = { title: 'Sign in – LUMI Transit' };

export default async function LoginPage() {
  if (await getSession()) redirect('/dashboard');
  return (
    <main className="grid min-h-dvh gap-4 p-4 lg:grid-cols-[1.1fr_1fr]">
      <section className="relative hidden overflow-hidden rounded-[2rem] bg-[#2453e6] p-10 text-white lg:flex lg:flex-col lg:justify-between">
        <p className="text-sm font-semibold opacity-90">LUMI AI Solutions</p>
        <svg viewBox="0 0 400 260" className="w-full max-w-lg self-center" aria-hidden="true">
          <path d="M10 220 C 90 140, 170 200, 230 120 S 350 40, 390 30" fill="none" stroke="rgba(255,255,255,0.35)" strokeWidth="14" strokeLinecap="round" />
          <path d="M10 220 C 90 140, 170 200, 230 120" fill="none" stroke="#fff" strokeWidth="6" strokeLinecap="round" strokeDasharray="2 14" />
          {[[10, 220], [118, 168], [230, 120], [390, 30]].map(([x, y]) => (
            <circle key={x} cx={x} cy={y} r="9" fill="#fff" />
          ))}
          <g transform="translate(205 88)">
            <rect width="54" height="40" rx="10" fill="#fff" />
            <rect x="7" y="8" width="40" height="12" rx="3" fill="#2453e6" />
            <circle cx="14" cy="40" r="6" fill="#0f172a" />
            <circle cx="40" cy="40" r="6" fill="#0f172a" />
          </g>
        </svg>
        <div>
          <h1 className="text-4xl font-extrabold leading-tight tracking-tight">Every bus. Every route.<br />Live.</h1>
          <p className="mt-3 max-w-md opacity-90">Manage CTB and private fleets, routes, depots and crews from one console.</p>
        </div>
      </section>

      <section className="flex flex-col rounded-[2rem] bg-card p-6 sm:p-10">
        <div className="flex items-center justify-between">
          <Logo />
          <ThemeToggle />
        </div>
        <div className="mx-auto flex w-full max-w-sm flex-1 flex-col justify-center py-10">
          <h2 className="text-3xl font-extrabold tracking-tight">Sign in</h2>
          <p className="mb-8 mt-2 text-muted">For system admins and depot admins. Drivers and conductors use the mobile app.</p>
          <LoginForm />
        </div>
        <p className="text-center text-xs text-muted">Powered by LUMI AI</p>
      </section>
    </main>
  );
}
