-- ============================================================
-- CHECKTIVA - BASE DE DATOS SUPABASE NUEVA
-- Combo exacto para el index V23.
-- Pegar TODO esto en Supabase > SQL Editor > Run.
-- Se puede ejecutar otra vez sin borrar datos.
-- ============================================================

create extension if not exists pgcrypto;

-- Una sola tabla: aqui viajan eventos, cuentas y compras pendientes.
-- Cada cosa va en su propia fila:
--   status = 'eventos'          -> eventos del administrador
--   status = 'cuenta'           -> cada cuenta registrada
--   status = 'pendiente'        -> compra esperando validacion
--   status = 'pagado_confirmado'-> compra validada por el admin
create table if not exists public.orders (
  id uuid primary key,
  data jsonb not null default '{}'::jsonb,
  status text,
  updated_at timestamptz not null default now()
);

-- Por si la tabla ya existia con columnas faltantes
alter table public.orders add column if not exists data jsonb not null default '{}'::jsonb;
alter table public.orders add column if not exists status text;
alter table public.orders add column if not exists updated_at timestamptz not null default now();

-- Indices para que baje rapido: eventos directo, cuentas y pendientes
create index if not exists orders_status_updated_idx
  on public.orders (status, updated_at desc);
create index if not exists orders_updated_idx
  on public.orders (updated_at desc);
create index if not exists orders_data_gin_idx
  on public.orders using gin (data);

-- updated_at automatico en cada cambio
create or replace function public.checktiva_set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists checktiva_orders_updated_at on public.orders;
create trigger checktiva_orders_updated_at
before insert or update on public.orders
for each row execute function public.checktiva_set_updated_at();

-- Permisos: la pagina usa la clave publishable, sin login de Supabase.
-- Por eso anon puede leer, crear y actualizar filas.
-- No se da permiso de borrar.
grant usage on schema public to anon, authenticated;
grant select, insert, update on table public.orders to anon, authenticated;

alter table public.orders enable row level security;

drop policy if exists "checktiva leer" on public.orders;
create policy "checktiva leer"
on public.orders
for select
to anon, authenticated
using (true);

drop policy if exists "checktiva crear" on public.orders;
create policy "checktiva crear"
on public.orders
for insert
to anon, authenticated
with check (true);

drop policy if exists "checktiva actualizar" on public.orders;
create policy "checktiva actualizar"
on public.orders
for update
to anon, authenticated
using (true)
with check (true);

-- Tiempo real: que el pendiente y el evento lleguen sin esperar
alter table public.orders replica identity full;

do $$
begin
  alter publication supabase_realtime add table public.orders;
exception
  when duplicate_object then null;
  when undefined_object then null;
end $$;

-- Verificacion final: debe salir la tabla orders con sus politicas
select
  'orders' as tabla,
  count(*) as filas
from public.orders;

select policyname, cmd, roles
from pg_policies
where schemaname = 'public'
  and tablename = 'orders'
order by policyname;
