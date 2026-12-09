'use client';

import { Pencil, Plus } from 'lucide-react';
import { Modal } from '@/components/modal';
import { ActionForm } from '@/components/action-form';
import { Field } from '@/components/ui';
import { saveRoute } from './actions';

export type DepotGroup = { district: string; depots: { id: number; name: string; operator: 'CTB' | 'PRIVATE' }[] };
export type RouteRow = {
  id: number; number: string; origin: string; destination: string; distanceKm: number | null;
  isExpressway: boolean; isActive: boolean; depotIds: number[];
};

export function RouteFormModal({ route, depotGroups }: { route?: RouteRow; depotGroups: DepotGroup[] }) {
  return (
    <Modal
      title={route ? `Edit route ${route.number}` : 'Add a route'}
      triggerVariant={route ? 'secondary' : 'primary'}
      trigger={route ? <><Pencil size={15} /> Edit</> : <><Plus size={18} /> Add route</>}
    >
      {(close) => (
        <ActionForm action={saveRoute} onDone={close} submitLabel={route ? 'Save changes' : 'Add route'}>
          {route && <input type="hidden" name="id" value={route.id} />}
          <div className="grid gap-4 sm:grid-cols-3">
            <Field label="Route number"><input name="number" defaultValue={route?.number} className="field" placeholder="138" required /></Field>
            <Field label="From"><input name="origin" defaultValue={route?.origin} className="field" placeholder="Maharagama" required /></Field>
            <Field label="To"><input name="destination" defaultValue={route?.destination} className="field" placeholder="Pettah" required /></Field>
          </div>
          <div className="grid gap-4 sm:grid-cols-3">
            <Field label="Distance (km)"><input name="distanceKm" type="number" step="0.1" min="0" defaultValue={route?.distanceKm ?? ''} className="field" /></Field>
            <label className="flex items-center gap-2 self-end pb-3 text-sm font-semibold">
              <input type="checkbox" name="isExpressway" defaultChecked={route?.isExpressway} className="h-5 w-5 accent-[var(--brand)]" /> Expressway
            </label>
            <label className="flex items-center gap-2 self-end pb-3 text-sm font-semibold">
              <input type="hidden" name="isActive" value="off" />
              <input type="checkbox" name="isActive" value="on" defaultChecked={route?.isActive ?? true} className="h-5 w-5 accent-[var(--brand)]" /> Active
            </label>
          </div>
          <fieldset>
            <legend className="mb-2 text-sm font-semibold">Depots that run this route</legend>
            <div className="max-h-56 space-y-3 overflow-y-auto rounded-2xl border border-line p-3">
              {depotGroups.map((g) => (
                <div key={g.district}>
                  <p className="mb-1 text-xs font-semibold text-muted">{g.district}</p>
                  <div className="grid gap-1 sm:grid-cols-2">
                    {g.depots.map((d) => (
                      <label key={d.id} className="flex items-center gap-2 rounded-xl px-2 py-1.5 text-sm hover:bg-soft">
                        <input type="checkbox" name="depotIds" value={d.id} defaultChecked={route?.depotIds.includes(d.id)} className="h-4 w-4 accent-[var(--brand)]" />
                        {d.name} <span className="text-xs text-muted">{d.operator === 'CTB' ? 'CTB' : 'Private'}</span>
                      </label>
                    ))}
                  </div>
                </div>
              ))}
            </div>
          </fieldset>
        </ActionForm>
      )}
    </Modal>
  );
}
