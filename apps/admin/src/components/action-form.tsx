'use client';

import { useActionState, useEffect, type ReactNode } from 'react';
import type { FormState } from '@/lib/form';
import { Button } from './ui';

/** Form bound to a server action. Calls onDone after a successful save. */
export function ActionForm({ action, children, submitLabel = 'Save', onDone }: {
  action: (prev: FormState, form: FormData) => Promise<FormState>;
  children: ReactNode;
  submitLabel?: string;
  onDone?: () => void;
}) {
  const [state, formAction, pending] = useActionState(action, {});
  useEffect(() => {
    if (state.ok) onDone?.();
  }, [state, onDone]);
  return (
    <form action={formAction} className="flex flex-col gap-4">
      {children}
      {state.error && <p role="alert" className="tone-red rounded-xl px-3 py-2 text-sm font-semibold">{state.error}</p>}
      <div className="flex justify-end gap-2 pt-2">
        <Button type="submit" disabled={pending}>{pending ? 'Saving…' : submitLabel}</Button>
      </div>
    </form>
  );
}
