-- =====================================================================
--  ConsultaPet 360 — Script completo de la base de datos
--  Motor: PostgreSQL 17 (Supabase) · Proyecto: petmanager
--  Autor: Brayan Monje Garrido · Proyecto de Título, Iplacex
--
--  Estructura vigente al 29-11-2026, obtenida directamente de Supabase.
--  Crea: 4 tipos enumerados, 16 tablas, 1 vista, 16 funciones,
--  15 triggers, seguridad por fila (RLS) en las 16 tablas,
--  2 buckets de archivos y los catálogos iniciales (razas y vacunas).
--
--  Se ejecuta en el SQL Editor de un proyecto Supabase nuevo.
--  Depende de los esquemas que Supabase ya trae: auth (usuarios)
--  y storage (archivos).
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Extensiones
-- ---------------------------------------------------------------------
create extension if not exists pgcrypto    with schema extensions;
create extension if not exists "uuid-ossp" with schema extensions;


-- ---------------------------------------------------------------------
-- 2. Tipos enumerados
-- ---------------------------------------------------------------------
create type public.user_role       as enum ('owner', 'vet', 'admin');          -- dueño, veterinario, administrador
create type public.pet_sex         as enum ('male', 'female', 'unknown');
create type public.life_stage      as enum ('puppy', 'adult', 'senior');
create type public.intensity_level as enum ('low', 'medium', 'high');


-- ---------------------------------------------------------------------
-- 3. Tablas
-- ---------------------------------------------------------------------

-- Perfil de cada usuario (1 a 1 con auth.users) y su rol
create table public.profiles (
  id                   uuid not null,
  email                text,
  role                 user_role default 'owner'::user_role not null,
  full_name            text default ''::text not null,
  phone                text,
  address_line         text,
  city                 text,
  region               text,
  created_at           timestamp with time zone default now() not null,
  updated_at           timestamp with time zone default now() not null
);

-- Catálogo de razas
create table public.breeds (
  id                   serial not null,
  name                 text not null,
  size                 text,
  active               boolean default true not null,
  species              text default 'dog'::text not null
);

-- Catálogo de vacunas (interval_days = días hasta la próxima dosis)
create table public.vaccine_types (
  id                   serial not null,
  name                 text not null,
  description          text,
  interval_days        integer,
  active               boolean default true not null,
  species              text default 'all'::text not null
);

-- Mascota: entidad central del modelo
create table public.pets (
  id                   uuid default gen_random_uuid() not null,
  owner_id             uuid not null,
  name                 text not null,
  breed_id             integer,
  breed_other          text,
  sex                  pet_sex default 'unknown'::pet_sex not null,
  birth_date           date,
  birth_place          text,
  microchip            text,
  color                text,
  photo_path           text,
  origin_type          text,
  notes                text,
  deleted_at           timestamp with time zone,
  created_at           timestamp with time zone default now() not null,
  updated_at           timestamp with time zone default now() not null,
  species              text default 'dog'::text not null
);

-- Veterinarios asignados a cada mascota (relación N:M)
create table public.pet_vets (
  pet_id               uuid not null,
  vet_id               uuid not null,
  granted_at           timestamp with time zone default now() not null
);

-- Atenciones clínicas
create table public.medical_records (
  id                   uuid default gen_random_uuid() not null,
  pet_id               uuid not null,
  visit_date           date not null,
  vet_id               uuid,
  clinic               text,
  reason               text,
  diagnosis            text,
  treatment            text,
  notes                text,
  created_by           uuid default auth.uid(),
  created_at           timestamp with time zone default now() not null,
  updated_at           timestamp with time zone default now() not null,
  next_control_date    date
);

-- Medicamentos indicados
create table public.medications (
  id                   uuid default gen_random_uuid() not null,
  pet_id               uuid not null,
  medical_record_id    uuid,
  name                 text not null,
  dose                 text,
  frequency            text,
  start_date           date,
  end_date             date,
  notes                text
);

-- Vacunas programadas y aplicadas
create table public.vaccinations (
  id                   uuid default gen_random_uuid() not null,
  pet_id               uuid not null,
  vaccine_type_id      integer not null,
  scheduled_date       date not null,
  applied_date         date,
  vet_id               uuid,
  vet_name_text        text,
  batch_number         text,
  observations         text,
  created_by           uuid default auth.uid(),
  created_at           timestamp with time zone default now() not null,
  updated_at           timestamp with time zone default now() not null
);

-- Control de peso
create table public.weight_logs (
  id                   uuid default gen_random_uuid() not null,
  pet_id               uuid not null,
  measured_on          date not null,
  weight_kg            numeric(5,2) not null,
  notes                text,
  medical_record_id    uuid
);

-- Planes de alimentación
create table public.feeding_plans (
  id                   uuid default gen_random_uuid() not null,
  pet_id               uuid not null,
  stage                life_stage not null,
  food_type            text,
  brand                text,
  daily_grams          numeric(7,1),
  meals_per_day        smallint,
  schedule             text,
  start_date           date,
  end_date             date,
  notes                text
);

-- Registro de ejercicio
create table public.exercise_logs (
  id                   uuid default gen_random_uuid() not null,
  pet_id               uuid not null,
  performed_on         date not null,
  exercise_type        text not null,
  duration_min         integer not null,
  intensity            intensity_level default 'medium'::intensity_level not null,
  notes                text
);

-- Alergias
create table public.allergies (
  id                   uuid default gen_random_uuid() not null,
  pet_id               uuid not null,
  allergen             text not null,
  reaction             text,
  severity             text,
  detected_on          date,
  notes                text
);

-- Preferencias y restricciones de comida
create table public.food_preferences (
  id                   uuid default gen_random_uuid() not null,
  pet_id               uuid not null,
  kind                 text not null,
  description          text not null
);

-- Preferencias de aviso de cada dueño
create table public.notification_preferences (
  owner_id             uuid not null,
  email_enabled        boolean default true not null,
  remind_7d            boolean default true not null,
  remind_1d            boolean default true not null,
  consent_at           timestamp with time zone,
  updated_at           timestamp with time zone default now() not null
);

-- Cola de correos de aviso
create table public.notifications (
  id                   uuid default gen_random_uuid() not null,
  owner_id             uuid not null,
  vaccination_id       uuid,
  medical_record_id    uuid,
  kind                 character varying(20) not null,
  to_email             character varying(255) not null,
  status               character varying(10) default 'pending'::character varying not null,
  attempts             smallint default 0 not null,
  last_error           character varying(255),
  scheduled_for        timestamp with time zone default now() not null,
  sent_at              timestamp with time zone,
  created_at           timestamp with time zone default now() not null
);

-- Auditoría de cambios (la llenan los triggers)
create table public.audit_log (
  id                   bigserial not null,
  table_name           text not null,
  row_id               uuid,
  action               text not null,
  old_data             jsonb,
  new_data             jsonb,
  actor_id             uuid,
  created_at           timestamp with time zone default now() not null
);


-- ---------------------------------------------------------------------
-- 4. Claves primarias
-- ---------------------------------------------------------------------
alter table public.allergies add constraint allergies_pkey PRIMARY KEY (id);
alter table public.audit_log add constraint audit_log_pkey PRIMARY KEY (id);
alter table public.breeds add constraint breeds_pkey PRIMARY KEY (id);
alter table public.exercise_logs add constraint exercise_logs_pkey PRIMARY KEY (id);
alter table public.feeding_plans add constraint feeding_plans_pkey PRIMARY KEY (id);
alter table public.food_preferences add constraint food_preferences_pkey PRIMARY KEY (id);
alter table public.medical_records add constraint medical_records_pkey PRIMARY KEY (id);
alter table public.medications add constraint medications_pkey PRIMARY KEY (id);
alter table public.notification_preferences add constraint notification_preferences_pkey PRIMARY KEY (owner_id);
alter table public.notifications add constraint notifications_pkey PRIMARY KEY (id);
alter table public.pet_vets add constraint pet_vets_pkey PRIMARY KEY (pet_id, vet_id);
alter table public.pets add constraint pets_pkey PRIMARY KEY (id);
alter table public.profiles add constraint profiles_pkey PRIMARY KEY (id);
alter table public.vaccinations add constraint vaccinations_pkey PRIMARY KEY (id);
alter table public.vaccine_types add constraint vaccine_types_pkey PRIMARY KEY (id);
alter table public.weight_logs add constraint weight_logs_pkey PRIMARY KEY (id);


-- ---------------------------------------------------------------------
-- 5. Restricciones de unicidad y de validación (CHECK)
-- ---------------------------------------------------------------------
alter table public.breeds add constraint breeds_name_species_key UNIQUE (name, species);
alter table public.pets add constraint pets_microchip_key UNIQUE (microchip);
alter table public.profiles add constraint profiles_email_key UNIQUE (email);
alter table public.vaccine_types add constraint vaccine_types_name_key UNIQUE (name);
alter table public.weight_logs add constraint weight_logs_pet_id_measured_on_key UNIQUE (pet_id, measured_on);

alter table public.breeds add constraint breeds_species_check CHECK ((species = ANY (ARRAY['dog'::text, 'cat'::text, 'other'::text])));
alter table public.exercise_logs add constraint exercise_logs_duration_min_check CHECK ((duration_min > 0));
alter table public.food_preferences add constraint food_preferences_kind_check CHECK ((kind = ANY (ARRAY['favorite'::text, 'restriction'::text])));
alter table public.notifications add constraint notifications_attempts_check CHECK (((attempts >= 0) AND (attempts <= 3)));
alter table public.notifications add constraint notifications_kind_check CHECK (((kind)::text = ANY ((ARRAY['vaccine_scheduled'::character varying, 'next_dose'::character varying, 'vaccine_7d'::character varying, 'vaccine_1d'::character varying, 'vaccine_overdue'::character varying, 'visit_summary'::character varying])::text[])));
alter table public.notifications add constraint notifications_status_check CHECK (((status)::text = ANY ((ARRAY['pending'::character varying, 'sent'::character varying, 'failed'::character varying])::text[])));
alter table public.pets add constraint pets_microchip_format CHECK (((microchip IS NULL) OR (microchip ~ '^[0-9]{15}$'::text)));
alter table public.pets add constraint pets_species_check CHECK ((species = ANY (ARRAY['dog'::text, 'cat'::text, 'other'::text])));
alter table public.vaccine_types add constraint vaccine_types_species_check CHECK ((species = ANY (ARRAY['dog'::text, 'cat'::text, 'all'::text])));
alter table public.weight_logs add constraint weight_logs_weight_kg_check CHECK ((weight_kg > (0)::numeric));


-- ---------------------------------------------------------------------
-- 6. Claves foráneas (relaciones)
-- ---------------------------------------------------------------------
alter table public.profiles add constraint profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.pets add constraint pets_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES profiles(id);
alter table public.pets add constraint pets_breed_id_fkey FOREIGN KEY (breed_id) REFERENCES breeds(id);
alter table public.pet_vets add constraint pet_vets_pet_id_fkey FOREIGN KEY (pet_id) REFERENCES pets(id) ON DELETE CASCADE;
alter table public.pet_vets add constraint pet_vets_vet_id_fkey FOREIGN KEY (vet_id) REFERENCES profiles(id) ON DELETE CASCADE;
alter table public.medical_records add constraint medical_records_pet_id_fkey FOREIGN KEY (pet_id) REFERENCES pets(id) ON DELETE CASCADE;
alter table public.medical_records add constraint medical_records_vet_id_fkey FOREIGN KEY (vet_id) REFERENCES profiles(id);
alter table public.medications add constraint medications_pet_id_fkey FOREIGN KEY (pet_id) REFERENCES pets(id) ON DELETE CASCADE;
alter table public.medications add constraint medications_medical_record_id_fkey FOREIGN KEY (medical_record_id) REFERENCES medical_records(id) ON DELETE SET NULL;
alter table public.vaccinations add constraint vaccinations_pet_id_fkey FOREIGN KEY (pet_id) REFERENCES pets(id) ON DELETE CASCADE;
alter table public.vaccinations add constraint vaccinations_vaccine_type_id_fkey FOREIGN KEY (vaccine_type_id) REFERENCES vaccine_types(id);
alter table public.vaccinations add constraint vaccinations_vet_id_fkey FOREIGN KEY (vet_id) REFERENCES profiles(id);
alter table public.weight_logs add constraint weight_logs_pet_id_fkey FOREIGN KEY (pet_id) REFERENCES pets(id) ON DELETE CASCADE;
alter table public.weight_logs add constraint weight_logs_medical_record_id_fkey FOREIGN KEY (medical_record_id) REFERENCES medical_records(id) ON DELETE SET NULL;
alter table public.feeding_plans add constraint feeding_plans_pet_id_fkey FOREIGN KEY (pet_id) REFERENCES pets(id) ON DELETE CASCADE;
alter table public.exercise_logs add constraint exercise_logs_pet_id_fkey FOREIGN KEY (pet_id) REFERENCES pets(id) ON DELETE CASCADE;
alter table public.allergies add constraint allergies_pet_id_fkey FOREIGN KEY (pet_id) REFERENCES pets(id) ON DELETE CASCADE;
alter table public.food_preferences add constraint food_preferences_pet_id_fkey FOREIGN KEY (pet_id) REFERENCES pets(id) ON DELETE CASCADE;
alter table public.notification_preferences add constraint notification_preferences_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES profiles(id) ON DELETE CASCADE;
alter table public.notifications add constraint notifications_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES profiles(id) ON DELETE CASCADE;
alter table public.notifications add constraint notifications_vaccination_id_fkey FOREIGN KEY (vaccination_id) REFERENCES vaccinations(id) ON DELETE CASCADE;
alter table public.notifications add constraint notifications_medical_record_id_fkey FOREIGN KEY (medical_record_id) REFERENCES medical_records(id) ON DELETE CASCADE;


-- ---------------------------------------------------------------------
-- 7. Índices
-- ---------------------------------------------------------------------
CREATE INDEX exercise_logs_pet_id_performed_on_idx ON public.exercise_logs USING btree (pet_id, performed_on DESC);
CREATE INDEX medical_records_pet_id_visit_date_idx ON public.medical_records USING btree (pet_id, visit_date DESC);
CREATE INDEX notifications_status_idx ON public.notifications USING btree (status, scheduled_for);
CREATE UNIQUE INDEX notifications_vacc_kind_uk ON public.notifications USING btree (vaccination_id, kind) WHERE (vaccination_id IS NOT NULL);
CREATE INDEX pets_owner_id_idx ON public.pets USING btree (owner_id) WHERE (deleted_at IS NULL);
CREATE INDEX vaccinations_pet_id_scheduled_date_idx ON public.vaccinations USING btree (pet_id, scheduled_date);


-- ---------------------------------------------------------------------
-- 8. Funciones
-- ---------------------------------------------------------------------

-- 8.1 Funciones de apoyo para permisos (las usan las políticas RLS)
CREATE OR REPLACE FUNCTION public.current_role_name()
 RETURNS user_role
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select role from profiles where id = auth.uid() $function$
;

CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select coalesce(current_role_name() = 'admin', false) $function$
;

CREATE OR REPLACE FUNCTION public.is_vet()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select coalesce(current_role_name() = 'vet', false) $function$
;

CREATE OR REPLACE FUNCTION public.is_staff()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select coalesce(current_role_name() in ('vet', 'admin'), false) $function$
;

CREATE OR REPLACE FUNCTION public.is_pet_owner(p uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (select 1 from pets where id = p and owner_id = auth.uid()) $function$
;

CREATE OR REPLACE FUNCTION public.is_pet_vet(p uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (select 1 from pet_vets where pet_id = p and vet_id = auth.uid()) $function$
;

CREATE OR REPLACE FUNCTION public.can_read_pet(p uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$ select is_admin() or is_pet_owner(p) or is_pet_vet(p) $function$
;

CREATE OR REPLACE FUNCTION public.can_vet_write_pet(p uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select is_admin() or (is_vet() and is_pet_vet(p)) $function$
;

-- 8.2 Funciones que llama la aplicación (RPC)
CREATE OR REPLACE FUNCTION public.grant_vet_access(p_pet uuid, p_email text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v uuid;
begin
  if not is_admin() then raise exception 'Solo el administrador puede asignar veterinarios'; end if;
  select id into v from profiles where lower(email) = lower(trim(p_email)) and role = 'vet';
  if v is null then raise exception 'No existe un veterinario registrado con ese correo'; end if;
  insert into pet_vets(pet_id, vet_id) values (p_pet, v) on conflict do nothing;
end $function$
;

CREATE OR REPLACE FUNCTION public.list_pet_vets(p_pet uuid)
 RETURNS TABLE(vet_id uuid, full_name text, email text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p.id, p.full_name, p.email
  from pet_vets pv join profiles p on p.id = pv.vet_id
  where pv.pet_id = p_pet and (is_pet_owner(p_pet) or is_admin() or is_pet_vet(p_pet))
$function$
;

-- 8.3 Funciones de trigger
CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into profiles (id, email, full_name)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'full_name',''));
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION public.set_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin new.updated_at = now(); return new; end $function$
;

CREATE OR REPLACE FUNCTION public.audit_row()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into audit_log(table_name,row_id,action,old_data,new_data,actor_id)
  values (tg_table_name,
          coalesce((to_jsonb(new)->>'id')::uuid,(to_jsonb(old)->>'id')::uuid),
          tg_op,
          case when tg_op <> 'INSERT' then to_jsonb(old) end,
          case when tg_op <> 'DELETE' then to_jsonb(new) end,
          auth.uid());
  return null;
end $function$
;

CREATE OR REPLACE FUNCTION public.check_pet_vet_role()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not exists (select 1 from profiles where id = new.vet_id and role = 'vet') then
    raise exception 'Solo se pueden asignar usuarios con rol veterinario';
  end if;
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION public.prevent_role_escalation()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.role is distinct from old.role
     and auth.uid() is not null
     and coalesce(public.current_role_name() <> 'admin', true) then
    raise exception 'Solo un administrador puede cambiar roles';
  end if;
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION public.programar_proxima_dosis()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare dias int;
begin
  if new.applied_date is null or (tg_op = 'UPDATE' and old.applied_date is not null) then
    return new;
  end if;
  select interval_days into dias from vaccine_types where id = new.vaccine_type_id;
  if dias is null or dias <= 0 then
    return new;
  end if;
  if exists (select 1 from vaccinations
             where pet_id = new.pet_id and vaccine_type_id = new.vaccine_type_id
               and applied_date is null and id <> new.id) then
    return new;
  end if;
  insert into vaccinations (pet_id, vaccine_type_id, scheduled_date, observations)
  values (new.pet_id, new.vaccine_type_id, new.applied_date + dias, 'Refuerzo programado automáticamente');
  return new;
end $function$
;

-- 8.4 Permisos de ejecución: las funciones internas no quedan expuestas
revoke execute on function public.audit_row()        from public, anon, authenticated;
revoke execute on function public.handle_new_user()  from public, anon, authenticated;
revoke execute on function public.current_role_name()               from public, anon;
revoke execute on function public.is_admin()                        from public, anon;
revoke execute on function public.is_vet()                          from public, anon;
revoke execute on function public.is_pet_owner(uuid)                from public, anon;
revoke execute on function public.is_pet_vet(uuid)                  from public, anon;
revoke execute on function public.grant_vet_access(uuid, text)      from public, anon;
revoke execute on function public.list_pet_vets(uuid)               from public, anon;
grant  execute on function public.current_role_name()               to authenticated;
grant  execute on function public.is_admin()                        to authenticated;
grant  execute on function public.is_vet()                          to authenticated;
grant  execute on function public.is_pet_owner(uuid)                to authenticated;
grant  execute on function public.is_pet_vet(uuid)                  to authenticated;
grant  execute on function public.grant_vet_access(uuid, text)      to authenticated;
grant  execute on function public.list_pet_vets(uuid)               to authenticated;


-- ---------------------------------------------------------------------
-- 9. Vista: estado de cada vacuna
--    applied = aplicada · overdue = vencida
--    due_soon = vence en 14 días o menos · scheduled = programada
-- ---------------------------------------------------------------------
create or replace view public.vaccination_status with (security_invoker=true) as
 SELECT v.id,
    v.pet_id,
    v.vaccine_type_id,
    v.scheduled_date,
    v.applied_date,
    v.vet_id,
    v.vet_name_text,
    v.batch_number,
    v.observations,
    v.created_by,
    v.created_at,
    v.updated_at,
    vt.name AS vaccine_name,
        CASE
            WHEN v.applied_date IS NOT NULL THEN 'applied'::text
            WHEN v.scheduled_date < CURRENT_DATE THEN 'overdue'::text
            WHEN v.scheduled_date <= (CURRENT_DATE + 14) THEN 'due_soon'::text
            ELSE 'scheduled'::text
        END AS status
   FROM vaccinations v
     JOIN vaccine_types vt ON vt.id = v.vaccine_type_id;


-- ---------------------------------------------------------------------
-- 10. Triggers
-- ---------------------------------------------------------------------

-- Crea el perfil automáticamente cuando se registra un usuario
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- Programa sola la próxima dosis al registrar una vacuna aplicada
CREATE TRIGGER trg_programar_proxima_dosis AFTER INSERT OR UPDATE OF applied_date ON public.vaccinations FOR EACH ROW EXECUTE FUNCTION programar_proxima_dosis();

-- Solo se pueden asignar usuarios con rol veterinario a una mascota
CREATE TRIGGER trg_pet_vets_role BEFORE INSERT OR UPDATE ON public.pet_vets FOR EACH ROW EXECUTE FUNCTION check_pet_vet_role();

-- Solo un administrador puede cambiar roles
CREATE TRIGGER trg_profiles_role_guard BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION prevent_role_escalation();

-- Fecha de última modificación
CREATE TRIGGER upd_profiles BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER upd_pets BEFORE UPDATE ON public.pets FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER upd_medical_records BEFORE UPDATE ON public.medical_records FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER upd_vaccinations BEFORE UPDATE ON public.vaccinations FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Auditoría de cambios
CREATE TRIGGER trg_profiles_audit AFTER INSERT OR DELETE OR UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION audit_row();
CREATE TRIGGER trg_pets_audit AFTER INSERT OR DELETE OR UPDATE ON public.pets FOR EACH ROW EXECUTE FUNCTION audit_row();
CREATE TRIGGER trg_pet_vets_audit AFTER INSERT OR DELETE OR UPDATE ON public.pet_vets FOR EACH ROW EXECUTE FUNCTION audit_row();
CREATE TRIGGER trg_medical_records_audit AFTER INSERT OR DELETE OR UPDATE ON public.medical_records FOR EACH ROW EXECUTE FUNCTION audit_row();
CREATE TRIGGER trg_medications_audit AFTER INSERT OR DELETE OR UPDATE ON public.medications FOR EACH ROW EXECUTE FUNCTION audit_row();
CREATE TRIGGER trg_vaccinations_audit AFTER INSERT OR DELETE OR UPDATE ON public.vaccinations FOR EACH ROW EXECUTE FUNCTION audit_row();
CREATE TRIGGER trg_allergies_audit AFTER INSERT OR DELETE OR UPDATE ON public.allergies FOR EACH ROW EXECUTE FUNCTION audit_row();


-- ---------------------------------------------------------------------
-- 11. Seguridad por fila (RLS) en las 16 tablas
-- ---------------------------------------------------------------------
alter table public.allergies enable row level security;
alter table public.audit_log enable row level security;
alter table public.breeds enable row level security;
alter table public.exercise_logs enable row level security;
alter table public.feeding_plans enable row level security;
alter table public.food_preferences enable row level security;
alter table public.medical_records enable row level security;
alter table public.medications enable row level security;
alter table public.notification_preferences enable row level security;
alter table public.notifications enable row level security;
alter table public.pet_vets enable row level security;
alter table public.pets enable row level security;
alter table public.profiles enable row level security;
alter table public.vaccinations enable row level security;
alter table public.vaccine_types enable row level security;
alter table public.weight_logs enable row level security;


-- ---------------------------------------------------------------------
-- 12. Políticas RLS
--     Regla general: el dueño lee lo de sus mascotas; el veterinario
--     lee y escribe solo en sus pacientes; el administrador ve todo.
-- ---------------------------------------------------------------------

-- Perfiles
create policy profiles_admin_all on public.profiles as PERMISSIVE for ALL to public
  using (is_admin())
  with check (is_admin());

create policy profiles_select on public.profiles as PERMISSIVE for SELECT to public
  using (((id = auth.uid()) OR is_admin() OR (EXISTS ( SELECT 1
   FROM (pets p
     JOIN pet_vets pv ON ((pv.pet_id = p.id)))
  WHERE ((p.owner_id = profiles.id) AND (pv.vet_id = auth.uid()))))));

create policy profiles_staff_read on public.profiles as PERMISSIVE for SELECT to authenticated
  using ((role = ANY (ARRAY['vet'::user_role, 'admin'::user_role])));

create policy profiles_update_self on public.profiles as PERMISSIVE for UPDATE to public
  using ((id = auth.uid()))
  with check (((id = auth.uid()) AND (role = current_role_name())));

-- Catálogos
create policy breeds_admin on public.breeds as PERMISSIVE for ALL to public
  using (is_admin())
  with check (is_admin());

create policy breeds_read on public.breeds as PERMISSIVE for SELECT to authenticated
  using (true);

create policy vtypes_admin on public.vaccine_types as PERMISSIVE for ALL to public
  using (is_admin())
  with check (is_admin());

create policy vtypes_read on public.vaccine_types as PERMISSIVE for SELECT to authenticated
  using (true);

-- Mascotas
create policy pets_insert on public.pets as PERMISSIVE for INSERT to public
  with check (((owner_id = auth.uid()) OR is_admin()));

create policy pets_select on public.pets as PERMISSIVE for SELECT to public
  using (((owner_id = auth.uid()) OR is_pet_vet(id) OR is_admin()));

create policy pets_update on public.pets as PERMISSIVE for UPDATE to public
  using (((owner_id = auth.uid()) OR is_admin()));

-- Asignación de veterinarios
create policy pet_vets_admin on public.pet_vets as PERMISSIVE for ALL to public
  using (is_admin())
  with check (is_admin());

create policy pet_vets_owner_read on public.pet_vets as PERMISSIVE for SELECT to public
  using (is_pet_owner(pet_id));

create policy pet_vets_self_read on public.pet_vets as PERMISSIVE for SELECT to public
  using ((vet_id = auth.uid()));

-- Datos clínicos: lectura según la mascota, escritura solo veterinario asignado o administrador
create policy medical_records_read on public.medical_records as PERMISSIVE for SELECT to public
  using (can_read_pet(pet_id));

create policy medical_records_write on public.medical_records as PERMISSIVE for ALL to public
  using (can_vet_write_pet(pet_id))
  with check (can_vet_write_pet(pet_id));

create policy medications_read on public.medications as PERMISSIVE for SELECT to public
  using (can_read_pet(pet_id));

create policy medications_write on public.medications as PERMISSIVE for ALL to public
  using (can_vet_write_pet(pet_id))
  with check (can_vet_write_pet(pet_id));

create policy vaccinations_read on public.vaccinations as PERMISSIVE for SELECT to public
  using (can_read_pet(pet_id));

create policy vaccinations_write on public.vaccinations as PERMISSIVE for ALL to public
  using (can_vet_write_pet(pet_id))
  with check (can_vet_write_pet(pet_id));

create policy weight_logs_read on public.weight_logs as PERMISSIVE for SELECT to public
  using (can_read_pet(pet_id));

create policy weight_logs_write on public.weight_logs as PERMISSIVE for ALL to public
  using (can_vet_write_pet(pet_id))
  with check (can_vet_write_pet(pet_id));

create policy feeding_plans_read on public.feeding_plans as PERMISSIVE for SELECT to public
  using (can_read_pet(pet_id));

create policy feeding_plans_write on public.feeding_plans as PERMISSIVE for ALL to public
  using (can_vet_write_pet(pet_id))
  with check (can_vet_write_pet(pet_id));

create policy exercise_logs_read on public.exercise_logs as PERMISSIVE for SELECT to public
  using (can_read_pet(pet_id));

create policy exercise_logs_write on public.exercise_logs as PERMISSIVE for ALL to public
  using (can_vet_write_pet(pet_id))
  with check (can_vet_write_pet(pet_id));

create policy allergies_read on public.allergies as PERMISSIVE for SELECT to public
  using (can_read_pet(pet_id));

create policy allergies_write on public.allergies as PERMISSIVE for ALL to public
  using (can_vet_write_pet(pet_id))
  with check (can_vet_write_pet(pet_id));

create policy food_preferences_read on public.food_preferences as PERMISSIVE for SELECT to public
  using (can_read_pet(pet_id));

create policy food_preferences_write on public.food_preferences as PERMISSIVE for ALL to public
  using (can_vet_write_pet(pet_id))
  with check (can_vet_write_pet(pet_id));

-- Avisos
create policy np_insert on public.notification_preferences as PERMISSIVE for INSERT to public
  with check ((owner_id = auth.uid()));

create policy np_select on public.notification_preferences as PERMISSIVE for SELECT to public
  using (((owner_id = auth.uid()) OR is_staff()));

create policy np_update on public.notification_preferences as PERMISSIVE for UPDATE to public
  using ((owner_id = auth.uid()))
  with check ((owner_id = auth.uid()));

create policy notifications_insert on public.notifications as PERMISSIVE for INSERT to public
  with check (is_staff());

create policy notifications_read on public.notifications as PERMISSIVE for SELECT to public
  using ((is_admin() OR (owner_id = auth.uid())));

-- Auditoría: solo el administrador la puede leer
create policy audit_admin_read on public.audit_log as PERMISSIVE for SELECT to public
  using (is_admin());


-- ---------------------------------------------------------------------
-- 13. Almacenamiento de archivos (fotos y documentos)
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public) values
  ('pet-photos', 'pet-photos', false),
  ('owner-docs', 'owner-docs', false)
on conflict (id) do nothing;

create policy storage_admin_read on storage.objects as PERMISSIVE for SELECT to public
  using (((bucket_id = ANY (ARRAY['pet-photos'::text, 'owner-docs'::text])) AND is_admin()));

create policy storage_own_files on storage.objects as PERMISSIVE for ALL to authenticated
  using (((bucket_id = ANY (ARRAY['pet-photos'::text, 'owner-docs'::text])) AND ((storage.foldername(name))[1] = (auth.uid())::text)))
  with check (((bucket_id = ANY (ARRAY['pet-photos'::text, 'owner-docs'::text])) AND ((storage.foldername(name))[1] = (auth.uid())::text)));


-- ---------------------------------------------------------------------
-- 14. Datos iniciales de los catálogos
-- ---------------------------------------------------------------------
insert into public.vaccine_types (name, description, interval_days, species) values
  ('Óctuple / Polivalente', 'Distemper, hepatitis, parvovirus, parainfluenza, leptospira', 365, 'dog'),
  ('Antirrábica', 'Rabia', 365, 'all'),
  ('Tos de las perreras (Bordetella)', 'Refuerzo anual', 365, 'dog'),
  ('Desparasitación interna', 'Control antiparasitario', 90, 'all'),
  ('Triple felina', 'Panleucopenia, rinotraqueítis y calicivirus', 365, 'cat'),
  ('Leucemia felina (FeLV)', 'Refuerzo anual', 365, 'cat');

insert into public.breeds (name, size, species) values
  ('Labrador Retriever', 'large', 'dog'),
  ('Border Collie', 'medium', 'dog'),
  ('Mestizo', 'medium', 'dog'),
  ('Pastor Alemán', 'large', 'dog'),
  ('Poodle', 'small', 'dog'),
  ('Golden Retriever', 'large', 'dog'),
  ('Bulldog Francés', 'small', 'dog'),
  ('Beagle', 'medium', 'dog'),
  ('Mestizo / Doméstico', 'medium', 'cat'),
  ('Siamés', 'medium', 'cat'),
  ('Persa', 'medium', 'cat'),
  ('Maine Coon', 'large', 'cat'),
  ('Angora', 'medium', 'cat'),
  ('Bengalí', 'medium', 'cat'),
  ('Ragdoll', 'large', 'cat'),
  ('Británico de pelo corto', 'medium', 'cat');

-- Fin del script
