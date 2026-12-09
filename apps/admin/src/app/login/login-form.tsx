'use client';

import { useActionState } from 'react';
import { login, type LoginState } from './actions';
import { Button, Field } from '@/components/ui';

export function LoginForm() {
  const [state, action, pending] = useActionState<LoginState, FormData>(login, {});
  return (
    <form action={action} className="flex flex-col gap-4">
      <Field label="Phone number">
        <input name="phone" type="tel" inputMode="tel" autoComplete="username" className="field" placeholder="07X XXX XXXX" required />
      </Field>
      <Field label="Password">
        <input name="password" type="password" autoComplete="current-password" className="field" required />
      </Field>
      {state.error && <p role="alert" className="tone-red rounded-xl px-3 py-2 text-sm font-semibold">{state.error}</p>}
      <Button type="submit" disabled={pending} className="mt-2 h-12 text-base">{pending ? 'Signing in…' : 'Sign in'}</Button>
    </form>
  );
}
