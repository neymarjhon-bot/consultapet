'use client';
import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';

export default function SignOut() {
  const router = useRouter();
  const [busy, setBusy] = useState(false);
  return (
    <button disabled={busy} aria-busy={busy} onClick={async () => {
      setBusy(true);
      await createClient().auth.signOut(); router.replace('/login'); router.refresh();
    }}>
      {busy ? (<><span className="spin" aria-hidden="true" />Cerrando sesión…</>) : 'Cerrar sesión'}
    </button>
  );
}
