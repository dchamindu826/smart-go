'use client';

import { Pencil, UserPlus } from 'lucide-react';
import { Modal } from '@/components/modal';
import { ActionForm } from '@/components/action-form';
import { Field } from '@/components/ui';
import { ROLE_LABEL } from '@/lib/labels';
import type { Role } from '@/db/schema';
import { saveStaff } from './actions';

export type StaffRow = {
  id: number; name: string; phone: string; email: string | null; role: Role;
  depotId: number | null; employeeNo: string | null; isActive: boolean;
};

export function StaffFormModal({ person, roles, depots, lockDepot }: {
  person?: StaffRow; roles: Role[]; depots: { id: number; name: string }[]; lockDepot: boolean;
}) {
  return (
    <Modal
      title={person ? `Edit ${person.name}` : 'Add staff'}
      triggerVariant={person ? 'ghost' : 'primary'}
      trigger={person ? <><Pencil size={15} /><span className="sr-only">Edit {person.name}</span></> : <><UserPlus size={18} /> Add staff</>}
    >
      {(close) => (
        <ActionForm action={saveStaff} onDone={close} submitLabel={person ? 'Save changes' : 'Create account'}>
          {person && <input type="hidden" name="id" value={person.id} />}
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Full name"><input name="name" defaultValue={person?.name} className="field" required /></Field>
            <Field label="Phone number" hint="Used to sign in"><input name="phone" type="tel" defaultValue={person?.phone} className="field" placeholder="0771234567" required /></Field>
            <Field label="Role">
              <select name="role" defaultValue={person?.role ?? roles[roles.length - 1]} className="field">
                {roles.map((r) => <option key={r} value={r}>{ROLE_LABEL[r]}</option>)}
              </select>
            </Field>
            <Field label="Depot" hint={lockDepot ? 'Staff are added to your depot.' : 'Leave empty for admins who see all depots.'}>
              <select name="depotId" defaultValue={person?.depotId ?? ''} className="field" disabled={lockDepot}>
                <option value="">No depot</option>
                {depots.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}
              </select>
            </Field>
            <Field label="Employee number"><input name="employeeNo" defaultValue={person?.employeeNo ?? ''} className="field" /></Field>
            <Field label="Email"><input name="email" type="email" defaultValue={person?.email ?? ''} className="field" /></Field>
            <Field label={person ? 'New password' : 'Password'} hint={person ? 'Leave empty to keep the current password.' : 'At least 8 characters.'}>
              <input name="password" type="password" autoComplete="new-password" className="field" required={!person} />
            </Field>
            <label className="flex items-center gap-2 self-end pb-3 text-sm font-semibold">
              <input type="hidden" name="isActive" value="off" />
              <input type="checkbox" name="isActive" value="on" defaultChecked={person?.isActive ?? true} className="h-5 w-5 accent-[var(--brand)]" /> Account active
            </label>
          </div>
        </ActionForm>
      )}
    </Modal>
  );
}
