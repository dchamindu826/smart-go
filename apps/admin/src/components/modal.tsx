'use client';

import { useRef, type ReactNode } from 'react';
import { X } from 'lucide-react';
import { Button } from './ui';

/** Native <dialog> with a trigger button. Children get a close() helper. */
export function Modal({ trigger, title, children, triggerVariant = 'primary' }: {
  trigger: ReactNode;
  title: string;
  children: (close: () => void) => ReactNode;
  triggerVariant?: 'primary' | 'secondary' | 'ghost';
}) {
  const ref = useRef<HTMLDialogElement>(null);
  const close = () => ref.current?.close();
  return (
    <>
      <Button type="button" variant={triggerVariant} onClick={() => ref.current?.showModal()}>{trigger}</Button>
      <dialog ref={ref} className="m-auto w-[min(560px,calc(100vw-2rem))] rounded-3xl border border-line bg-card p-0 text-ink shadow-2xl">
        <div className="flex items-center justify-between border-b border-line px-6 py-4">
          <h2 className="text-lg font-bold">{title}</h2>
          <button type="button" onClick={close} aria-label="Close" className="rounded-xl p-2 text-muted hover:bg-soft">
            <X size={18} />
          </button>
        </div>
        <div className="p-6">{children(close)}</div>
      </dialog>
    </>
  );
}
