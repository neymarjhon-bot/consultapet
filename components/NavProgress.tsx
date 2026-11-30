'use client';
import { useEffect, useState } from 'react';
import { usePathname, useSearchParams } from 'next/navigation';

/**
 * Indicador de navegación: al pulsar un enlace interno muestra una barra de progreso
 * en la parte superior y el aviso «Cargando…» hasta que la nueva pantalla está lista.
 */
export default function NavProgress() {
  const pathname = usePathname();
  const params = useSearchParams();
  const [loading, setLoading] = useState(false);

  // la navegación terminó: ocultar el indicador
  useEffect(() => { setLoading(false); }, [pathname, params]);

  useEffect(() => {
    const onClick = (e: MouseEvent) => {
      if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
      const a = (e.target as HTMLElement).closest('a');
      if (!a || a.target === '_blank' || a.hasAttribute('download')) return;
      const url = new URL(a.href, location.href);
      if (url.origin !== location.origin || url.pathname.includes('/export')) return;
      if (url.pathname === location.pathname && url.search === location.search) return;
      setLoading(true);
    };
    document.addEventListener('click', onClick, true);
    return () => document.removeEventListener('click', onClick, true);
  }, []);

  if (!loading) return null;
  return (
    <>
      <div className="navbar" aria-hidden="true" />
      <div className="navchip" role="status"><span className="spin" aria-hidden="true" />Cargando…</div>
    </>
  );
}
