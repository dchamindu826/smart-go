import { Bus } from 'lucide-react';

export function Logo() {
  return (
    <div className="flex items-center gap-2.5">
      <span className="flex h-10 w-10 items-center justify-center rounded-2xl bg-brand text-brand-ink"><Bus size={20} /></span>
      <span className="leading-tight">
        <span className="block text-base font-extrabold tracking-tight">LUMI Transit</span>
        <span className="block text-xs text-muted">Bus &amp; train tracking</span>
      </span>
    </div>
  );
}
