-- Additive warehouse capability; no grants or user/driver/job modifications.
-- A grant is deliberately distinct from the console profile and its roles.
begin;
create table public.warehouse_driver_grants (
  user_id uuid primary key references auth.users(id) on delete cascade,
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  driver_id uuid not null references public.drivers(id) on delete cascade,
  granted_at timestamptz not null default now(),
  revoked_at timestamptz
);
alter table public.warehouse_driver_grants enable row level security;
revoke all on public.warehouse_driver_grants from public, anon, authenticated, service_role;
grant select on public.warehouse_driver_grants to service_role;
-- No client policies, no service-role write privileges, no grant rows seeded.
-- A database administrator must explicitly verify and assign a single grant.
commit;
