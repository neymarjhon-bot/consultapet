/** Pantalla de carga que Next.js muestra mientras prepara la página siguiente. */
export default function LoadingScreen({ text = 'Cargando información…' }: { text?: string }) {
  return (
    <div className="loading" role="status" aria-live="polite">
      <span className="spin lg" aria-hidden="true" />
      <p>{text}</p>
      <div className="skeleton" aria-hidden="true">
        <span /><span /><span />
      </div>
    </div>
  );
}
