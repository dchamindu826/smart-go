import { Smartphone } from 'lucide-react';
import { logout } from '../login/actions';
import { Button } from '@/components/ui';

export default function AppOnly() {
  return (
    <main className="grid min-h-dvh place-items-center p-4">
      <div className="card max-w-md p-8 text-center">
        <span className="tone-blue mx-auto flex h-14 w-14 items-center justify-center rounded-2xl"><Smartphone /></span>
        <h1 className="mt-4 text-2xl font-extrabold">Please use the mobile app</h1>
        <p className="mt-2 text-muted">Drivers and conductors start trips and send updates from the LUMI Transit app. The web console is for admins.</p>
        <form action={logout} className="mt-6"><Button variant="secondary">Sign out</Button></form>
      </div>
    </main>
  );
}
