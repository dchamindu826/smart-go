'use client';

import dynamic from 'next/dynamic';

// Leaflet needs the browser, so load the map only on the client.
export const LiveMapClient = dynamic(() => import('./live-map'), {
  ssr: false,
  loading: () => <div className="grid h-full min-h-64 place-items-center rounded-[1.25rem] bg-soft text-sm text-muted">Loading map…</div>,
});
