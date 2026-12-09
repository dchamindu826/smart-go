'use client';

import { Pencil, Plus } from 'lucide-react';
import { Modal } from '@/components/modal';
import { ActionForm } from '@/components/action-form';
import { Field } from '@/components/ui';
import { saveDepot } from './actions';

export type DepotRow = {
  id: number; name: string; code: string; districtId: number; operator: 'CTB' | 'PRIVATE';
  phone: string | null; address: string | null; lat: number | null; lng: number | null;
};

export function DepotFormModal({ depot, districts }: { depot?: DepotRow; districts: { id: number; name: string; province: string }[] }) {
  const provinces = [...new Set(districts.map((d) => d.province))];
  return (
    <Modal
      title={depot ? `Edit ${depot.name}` : 'Add a depot'}
      triggerVariant={depot ? 'ghost' : 'primary'}
      trigger={depot ? <><Pencil size={15} /><span className="sr-only">Edit {depot.name}</span></> : <><Plus size={18} /> Add depot</>}
    >
      {(close) => (
        <ActionForm action={saveDepot} onDone={close} submitLabel={depot ? 'Save changes' : 'Add depot'}>
          {depot && <input type="hidden" name="id" value={depot.id} />}
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Depot name"><input name="name" defaultValue={depot?.name} className="field" placeholder="Maharagama Depot" required /></Field>
            <Field label="Code"><input name="code" defaultValue={depot?.code} className="field uppercase" placeholder="CTB-MHR" required /></Field>
            <Field label="District">
              <select name="districtId" defaultValue={depot?.districtId ?? ''} className="field" required>
                <option value="" disabled>Choose a district</option>
                {provinces.map((p) => (
                  <optgroup key={p} label={p + ' Province'}>
                    {districts.filter((d) => d.province === p).map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}
                  </optgroup>
                ))}
              </select>
            </Field>
            <Field label="Operator">
              <select name="operator" defaultValue={depot?.operator ?? 'CTB'} className="field">
                <option value="CTB">CTB depot</option>
                <option value="PRIVATE">Private bus stand / operator</option>
              </select>
            </Field>
            <Field label="Phone"><input name="phone" type="tel" defaultValue={depot?.phone ?? ''} className="field" /></Field>
            <Field label="Address"><input name="address" defaultValue={depot?.address ?? ''} className="field" /></Field>
            <Field label="Latitude" hint="Optional, e.g. 6.8480"><input name="lat" type="number" step="any" defaultValue={depot?.lat ?? ''} className="field" /></Field>
            <Field label="Longitude" hint="Optional, e.g. 79.9265"><input name="lng" type="number" step="any" defaultValue={depot?.lng ?? ''} className="field" /></Field>
          </div>
        </ActionForm>
      )}
    </Modal>
  );
}
