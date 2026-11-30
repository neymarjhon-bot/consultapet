'use client';
import { useEffect, useRef } from 'react';
import { useFormStatus } from 'react-dom';

/**
 * Botón de envío con estado de carga.
 * Mientras el servidor procesa el formulario: muestra un círculo de carga y un texto,
 * se deshabilita y bloquea el formulario completo, para evitar envíos repetidos.
 */
export default function SubmitButton({
  children, pendingText = 'Guardando…', className = 'btn', confirm, ariaLabel,
}: { children: React.ReactNode; pendingText?: string; className?: string; confirm?: string; ariaLabel?: string }) {
  const { pending } = useFormStatus();
  const ref = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    const form = ref.current?.form;
    if (!form) return;
    form.inert = pending;                       // bloquea campos y la tecla Enter mientras se guarda
    form.setAttribute('aria-busy', pending ? 'true' : 'false');
  }, [pending]);

  return (
    <button
      ref={ref}
      type="submit"
      className={className}
      disabled={pending}
      aria-disabled={pending}
      aria-label={pending ? pendingText : ariaLabel}
      onClick={(e) => { if (confirm && !window.confirm(confirm)) e.preventDefault(); }}
    >
      {pending ? (<><span className="spin" aria-hidden="true" />{pendingText}</>) : children}
    </button>
  );
}
