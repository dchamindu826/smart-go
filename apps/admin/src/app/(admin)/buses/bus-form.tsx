'use client';

import { useState } from 'react';
import { Pencil, Plus } from 'lucide-react';
import { Modal } from '@/components/modal';
import { ActionForm } from '@/components/action-form';
import { Field } from '@/components/ui';
import { saveBus } from './actions';

type Option = { id: number; label: string };
export type BusRow = {
  id: number; regNo: string; fleetNo: string | null; operator: 'CTB' | 'PRIVATE';
  serviceClass: 'NORMAL' | 'SEMI_LUXURY' | 'AC'; seats: number; status: 'ACTIVE' | 'MAINTENANCE' | 'INACTIVE';
  depotId: number | null; routeId: number | null; ownerName: string | null; permitNo: string | null;
};

export function BusFormModal({ bus, depots, routes, lockDepot }: { bus?: BusRow; depots: Option[]; routes: Option[]; lockDepot: boolean }) {
  const [operator, setOperator] = useState(bus?.operator ?? 'CTB');
  return (
    <Modal
      title={bus ? `Edit ${bus.regNo}` : 'Add a bus'}
      triggerVariant={bus ? 'ghost' : 'primary'}
      trigger={bus ? <><Pencil size={16} /><span className="sr-only">Edit {bus.regNo}</span></> : <><Plus size={18} /> Add bus</>}
    >
      {(close) => (
        <ActionForm action={saveBus} onDone={close} submitLabel={bus ? 'Save changes' : 'Add bus'}>
          {bus && <input type="hidden" name="id" value={bus.id} />}
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Registration number"><input name="regNo" defaultValue={bus?.regNo} className="field uppercase" placeholder="NB-1234" required /></Field>
            <Field label="Fleet number"><input name="fleetNo" defaultValue={bus?.fleetNo ?? ''} className="field" placeholder="F101" /></Field>
            <Field label="Operator">
              <select name="operator" value={operator} onChange={(e) => setOperator(e.target.value as 'CTB' | 'PRIVATE')} className="field">
                <option value="CTB">CTB</option>
                <option value="PRIVATE">Private</option>
              </select>
            </Field>
            <Field label="Service class">
              <select name="serviceClass" defaultValue={bus?.serviceClass ?? 'NORMAL'} className="field">
                <option value="NORMAL">Normal</option>
                <option value="SEMI_LUXURY">Semi-luxury</option>
                <option value="AC">AC</option>
              </select>
            </Field>
            <Field label="Seats"><input name="seats" type="number" min={10} max={90} defaultValue={bus?.seats ?? 54} className="field" /></Field>
            <Field label="Status">
              <select name="status" defaultValue={bus?.status ?? 'ACTIVE'} className="field">
                <option value="ACTIVE">Active</option>
                <option value="MAINTENANCE">Maintenance</option>
                <option value="INACTIVE">Inactive</option>
              </select>
            </Field>
            <Field label="Depot" hint={lockDepot ? 'Buses are added to your depot.' : undefined}>
              <select name="depotId" defaultValue={bus?.depotId ?? ''} className="field" disabled={lockDepot}>
                <option value="">Not assigned</option>
                {depots.map((d) => <option key={d.id} value={d.id}>{d.label}</option>)}
              </select>
            </Field>
            <Field label="Route">
              <select name="routeId" defaultValue={bus?.routeId ?? ''} className="field">
                <option value="">Not assigned</option>
                {routes.map((r) => <option key={r.id} value={r.id}>{r.label}</option>)}
              </select>
            </Field>
            {operator === 'PRIVATE' && (
              <>
                <Field label="Owner name"><input name="ownerName" defaultValue={bus?.ownerName ?? ''} className="field" /></Field>
                <Field label="NTC permit number"><input name="permitNo" defaultValue={bus?.permitNo ?? ''} className="field" /></Field>
              </>
            )}
          </div>
        </ActionForm>
      )}
    </Modal>
  );
}
