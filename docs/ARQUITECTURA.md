# ConsultaPet 360 — Arquitectura y diseño

## 1. Arquitectura en capas

| Capa | Tecnología | Función |
|---|---|---|
| Presentación | Next.js 15 (App Router) y React 19 | Interfaz responsiva y formularios con estados de carga |
| Lógica de negocio | Server Components y Server Actions de Next.js | Validan y procesan cada operación en el servidor |
| Autenticación | Supabase Auth (correo y contraseña cifrada con bcrypt) y `@supabase/ssr` | Sesión por cookies; `middleware.ts` protege las rutas privadas |
| Datos y seguridad | Supabase con PostgreSQL 17 y Row Level Security (RLS) | El control de acceso real vive en la base de datos |
| Notificaciones | Nodemailer con Gmail y Vercel Cron | Avisos de vacunas por correo |
| Publicación | GitHub → Vercel | Cada cambio en `main` se publica automáticamente |

Flujo: navegador → Next.js (consulta con la sesión del usuario) → Supabase (las políticas RLS filtran según `auth.uid()`).

La clave de servicio (`service_role`) solo la usa la tarea diaria de recordatorios (`/api/cron/recordatorios`), que corre en el servidor. Las pantallas de la aplicación nunca la usan, así que un error en la interfaz no puede saltarse la seguridad.

## 2. Modelo de datos (esquema `public`)

16 tablas, 1 vista, 16 funciones y 15 triggers. El script completo está en `supabase/ConsultaPet360_base_de_datos.sql`.

| Grupo | Tablas |
|---|---|
| Usuarios | `profiles` (1 a 1 con `auth.users`, guarda el rol: `owner`, `vet` o `admin`) |
| Mascotas | `pets` (entidad central), `pet_vets` (veterinarios asignados a cada mascota) |
| Catálogos | `breeds` (razas), `vaccine_types` (vacunas con su intervalo en días) |
| Clínico | `medical_records`, `medications`, `vaccinations`, `allergies`, `weight_logs` |
| Cuidados | `feeding_plans`, `food_preferences`, `exercise_logs` |
| Avisos | `notification_preferences`, `notifications` |
| Auditoría | `audit_log` |

Relaciones principales: `profiles 1—N pets`; `pets 1—N` vacunas, atenciones, medicamentos, alergias, pesos, planes de alimentación, preferencias y ejercicio; `pets N—M profiles` (veterinarios) a través de `pet_vets`.

Vista `vaccination_status`: calcula el estado de cada vacuna (aplicada, vencida, por vencer en 14 días o menos, programada).

Reglas automáticas (triggers):
- Al registrarse un usuario se crea su perfil como dueño.
- Al aplicar una vacuna se programa sola la próxima dosis según su intervalo.
- Solo se pueden asignar usuarios con rol veterinario a una mascota.
- Solo un administrador puede cambiar roles.
- Los cambios en datos clínicos, mascotas y perfiles quedan en `audit_log`.

## 3. Perfiles y permisos

| Acción | Dueño | Veterinario | Administrador |
|---|---|---|---|
| Registrar y archivar mascotas | ✔ (solo las suyas) | ✘ | ✔ (de cualquier dueño) |
| Ver historial clínico | ✔ (sus mascotas) | ✔ (sus pacientes) | ✔ (todas) |
| Registrar vacunas, atenciones, medicamentos, alergias, peso, alimentación y ejercicio | ✘ (solo lectura) | ✔ (solo sus pacientes) | ✔ (todas) |
| Asignar veterinarios a mascotas | ✘ | ✘ | ✔ |
| Usuarios, roles, catálogos, correos y auditoría | ✘ | ✘ | ✔ |

Estos permisos se aplican con políticas RLS en las 16 tablas, no solo ocultando botones en la interfaz.

## 4. Pantallas y navegación

- `/login`: ingreso y registro de dueños.
- `/`: mascotas del usuario con alertas de vacunas (el administrador ve todas, con buscador).
- `/pets/new`: registro de una mascota.
- `/pets/[id]`: ficha con pestañas Resumen, Vacunas, Salud, Alimentación, Peso (con gráfico) y Ejercicio.
- `/pets/[id]/print`: historial completo para imprimir o guardar en PDF.
- `/pets/[id]/export`: descarga del historial en CSV.
- `/profile`: datos personales y preferencias de aviso.
- `/admin`: Usuarios, Catálogos, Correos y Auditoría.

## 5. Operaciones (CRUD)

Se usan Server Actions (`app/actions.ts`) sobre la API de Supabase, siempre protegidas por RLS.

| Recurso | Crear | Leer | Actualizar | Eliminar |
|---|---|---|---|---|
| Mascotas | `createPet` | `/`, `/pets/[id]` | — | `archivePet` (borrado lógico) |
| Registros clínicos y de cuidado | `addRow` | pestañas de la ficha | `markApplied` (vacunas) | `deleteRow` |
| Veterinarios asignados | `assignVet` | pestaña Resumen | — | `removeVet` |
| Perfil | automático (trigger `handle_new_user`) | `/profile` | `updateProfile` | — |
| Roles | — | `/admin` | `setRole` | — |
| Catálogos | `addBreed`, `addVaccineType` | `/admin` | `toggleCatalog` (activar o desactivar) | — |
| Exportación | — | `GET /pets/[id]/export` | — | — |

## 6. Avisos por correo

1. Al agendar una vacuna se avisa al dueño.
2. Al aplicar una vacuna se programa la próxima dosis y se avisa al dueño.
3. Una tarea diaria (Vercel Cron, `vercel.json`) avisa 7 días y 1 día antes de cada vacuna.

Cada envío queda registrado en `notifications` y el administrador lo ve en Administración > Correos.

## 7. Alcance

**Implementado:** autenticación, tres perfiles con permisos por fila, mascotas, vacunas con próxima dosis automática, historial clínico, alimentación, peso con gráfico, ejercicio, asignación de veterinarios, avisos por correo, panel de administración (usuarios, catálogos, correos y auditoría), impresión, exportación CSV y estados de carga.

**Pendiente:** panel de analítica e indicadores, reintentos automáticos de correos fallidos y fotos de mascotas (los espacios de almacenamiento ya están creados).
