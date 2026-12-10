-- GME PROJECT | Modelo de datos v2
-- Arquitectura relacional inspirada en flujos de costos y presupuestos tipo S10.
-- No reproduce ni presupone el esquema interno propietario de S10.
-- PostgreSQL / Supabase. Ejecutar en una base NUEVA o revisar migraciones antes de aplicar.
begin;

create extension if not exists pgcrypto;

-- 1. ORGANIZACIONES, USUARIOS Y PROYECTOS
create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  tax_id text,
  created_at timestamptz not null default now()
);
create table if not exists public.organization_members (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('owner','admin','engineer','budgeter','resident','viewer')),
  created_at timestamptz not null default now(),
  primary key (organization_id,user_id)
);
create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  code text,
  name text not null,
  client_name text,
  client_tax_id text,
  location_department text,
  location_province text,
  location_district text,
  location_detail text,
  cui text,
  contract_number text,
  contract_type text,
  execution_modality text,
  project_type text,
  currency_code char(3) not null default 'PEN',
  status text not null default 'draft' check(status in ('draft','formulation','approved','contracted','in_progress','suspended','completed','archived')),
  start_date date,
  finish_date date,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(organization_id,code)
);

-- 2. CATÁLOGOS MAESTROS COMPARTIDOS POR ORGANIZACIÓN
create table if not exists public.units (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid references public.organizations(id) on delete cascade,
  code text not null,
  name text not null,
  symbol text not null,
  dimension text,
  is_system boolean not null default false,
  is_active boolean not null default true,
  unique nulls not distinct (organization_id,code)
);
create table if not exists public.resource_catalog (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  code text not null,
  description text not null,
  resource_type text not null check(resource_type in ('labor','material','equipment','subcontract','service','tool','other')),
  family text,
  unit_id uuid references public.units(id),
  iu_code text,
  brand_or_spec text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(organization_id,code)
);
create table if not exists public.resource_prices (
  id uuid primary key default gen_random_uuid(),
  resource_id uuid not null references public.resource_catalog(id) on delete cascade,
  price numeric(20,8) not null check(price >= 0),
  currency_code char(3) not null default 'PEN',
  valid_from date not null default current_date,
  source text,
  source_reference text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  unique(resource_id,valid_from,source_reference)
);
create table if not exists public.iu_catalog (
  code text primary key,
  description text not null,
  is_active boolean not null default true
);
create table if not exists public.iu_indices (
  id uuid primary key default gen_random_uuid(),
  iu_code text not null references public.iu_catalog(code),
  period date not null,
  base_period text,
  index_value numeric(20,8) not null check(index_value > 0),
  publication_reference text,
  created_at timestamptz not null default now(),
  unique(iu_code,period,base_period)
);
create table if not exists public.title_catalog (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  code text,
  description text not null,
  category text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.item_catalog (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  code text,
  description text not null,
  unit_id uuid references public.units(id),
  specialty text,
  performance_reference numeric(20,8),
  notes text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.item_catalog_components (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.item_catalog(id) on delete cascade,
  component_type text not null check(component_type in ('resource','subitem')),
  resource_id uuid references public.resource_catalog(id),
  subitem_id uuid references public.item_catalog(id),
  unit_id uuid references public.units(id),
  quantity_per_unit numeric(20,10) not null default 0 check(quantity_per_unit >= 0),
  waste_factor numeric(12,8) not null default 0 check(waste_factor >= 0),
  crew_quantity numeric(20,8),
  performance numeric(20,8),
  sort_order integer not null default 0,
  check ((component_type='resource' and resource_id is not null and subitem_id is null)
      or (component_type='subitem' and subitem_id is not null and resource_id is null))
);

-- 3. PRESUPUESTOS Y SUBPRESUPUESTOS
create table if not exists public.project_budgets (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  code text not null,
  name text not null,
  budget_kind text not null default 'base' check(budget_kind in ('base','contractual','target','meta','additional','deductive','reformulated')),
  version integer not null default 1,
  currency_code char(3) not null default 'PEN',
  status text not null default 'draft' check(status in ('draft','processed','approved','locked','superseded')),
  base_date date,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  unique(project_id,code,version)
);
create table if not exists public.subbudgets (
  id uuid primary key default gen_random_uuid(),
  budget_id uuid not null references public.project_budgets(id) on delete cascade,
  code text not null,
  name text not null,
  specialty text,
  sort_order integer not null default 0,
  unique(budget_id,code)
);
-- El árbol almacena títulos/subtítulos/partidas en orden. La partida real vive en budget_items.
create table if not exists public.budget_tree (
  id uuid primary key default gen_random_uuid(),
  subbudget_id uuid not null references public.subbudgets(id) on delete cascade,
  parent_id uuid references public.budget_tree(id) on delete cascade,
  node_type text not null check(node_type in ('title','subtitle','item')),
  code text,
  description text not null,
  budget_item_id uuid,
  sort_order integer not null default 0,
  is_collapsed boolean not null default false,
  created_at timestamptz not null default now(),
  check ((node_type='item' and budget_item_id is not null) or (node_type<>'item' and budget_item_id is null))
);
create table if not exists public.budget_items (
  id uuid primary key default gen_random_uuid(),
  budget_id uuid not null references public.project_budgets(id) on delete cascade,
  catalog_item_id uuid references public.item_catalog(id),
  code text not null,
  description text not null,
  unit_id uuid references public.units(id),
  unit_symbol_snapshot text,
  quantity numeric(22,8) not null default 0 check(quantity >= 0),
  unit_price numeric(22,8) not null default 0 check(unit_price >= 0),
  direct_cost numeric(22,8) generated always as (quantity * unit_price) stored,
  price_source text not null default 'manual' check(price_source in ('manual','apu','catalog','import')),
  apu_version integer not null default 1,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.budget_tree drop constraint if exists budget_tree_budget_item_id_fkey;
alter table public.budget_tree add constraint budget_tree_budget_item_id_fkey
  foreign key (budget_item_id) references public.budget_items(id) on delete cascade;

-- 4. APU DE PRESUPUESTO: COPIA CONGELADA DE RECURSOS Y PRECIOS USADOS
create table if not exists public.budget_item_apu (
  id uuid primary key default gen_random_uuid(),
  budget_item_id uuid not null references public.budget_items(id) on delete cascade,
  source_component_id uuid references public.item_catalog_components(id) on delete set null,
  component_type text not null check(component_type in ('labor','material','equipment','subcontract','service','tool','other','subitem')),
  resource_id uuid references public.resource_catalog(id) on delete set null,
  subitem_budget_item_id uuid references public.budget_items(id) on delete set null,
  resource_code_snapshot text,
  description_snapshot text not null,
  unit_symbol_snapshot text,
  iu_code_snapshot text,
  quantity_per_unit numeric(22,10) not null default 0 check(quantity_per_unit >= 0),
  price_snapshot numeric(22,8) not null default 0 check(price_snapshot >= 0),
  waste_factor numeric(12,8) not null default 0 check(waste_factor >= 0),
  partial_per_unit numeric(22,8) not null default 0,
  sort_order integer not null default 0
);

-- 5. GASTOS GENERALES Y DISEÑO DEL PIE DEL PRESUPUESTO
create table if not exists public.overhead_groups (
  id uuid primary key default gen_random_uuid(),
  budget_id uuid not null references public.project_budgets(id) on delete cascade,
  code text,
  description text not null,
  calculation_type text not null default 'percentage' check(calculation_type in ('percentage','fixed','monthly')),
  percentage numeric(12,8) not null default 0,
  amount numeric(22,8) not null default 0,
  sort_order integer not null default 0
);
create table if not exists public.budget_footer_lines (
  id uuid primary key default gen_random_uuid(),
  budget_id uuid not null references public.project_budgets(id) on delete cascade,
  code text,
  description text not null,
  line_type text not null check(line_type in ('direct_cost','overhead','profit','subtotal','tax','deduction','addition','total','custom')),
  calculation_base text,
  percentage numeric(12,8),
  fixed_amount numeric(22,8),
  sign smallint not null default 1 check(sign in (-1,1)),
  sort_order integer not null default 0,
  is_visible boolean not null default true
);

-- 6. METRADOS VINCULADOS A PARTIDAS
create table if not exists public.takeoff_sheets (
  id uuid primary key default gen_random_uuid(),
  budget_id uuid not null references public.project_budgets(id) on delete cascade,
  code text,
  name text not null,
  specialty text,
  version integer not null default 1,
  created_at timestamptz not null default now()
);
create table if not exists public.takeoff_lines (
  id uuid primary key default gen_random_uuid(),
  sheet_id uuid not null references public.takeoff_sheets(id) on delete cascade,
  budget_item_id uuid references public.budget_items(id) on delete set null,
  item_code_snapshot text,
  description text not null,
  unit_symbol_snapshot text,
  quantity_formula text,
  length numeric(22,8) not null default 1,
  width numeric(22,8) not null default 1,
  height numeric(22,8) not null default 1,
  number_factor numeric(22,8) not null default 1,
  subtotal numeric(22,8) not null default 0,
  sort_order integer not null default 0,
  reference text
);

-- 7. FÓRMULA POLINÓMICA E HISTÓRICO DE ÍNDICES
create table if not exists public.polynomial_formulas (
  id uuid primary key default gen_random_uuid(),
  budget_id uuid not null references public.project_budgets(id) on delete cascade,
  subbudget_id uuid references public.subbudgets(id) on delete cascade,
  code text not null,
  name text not null,
  base_period date not null,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  unique(budget_id,code)
);
create table if not exists public.polynomial_monomials (
  id uuid primary key default gen_random_uuid(),
  formula_id uuid not null references public.polynomial_formulas(id) on delete cascade,
  symbol text not null,
  description text not null,
  coefficient numeric(8,5) not null check(coefficient >= 0.05 and coefficient <= 1),
  iu_codes text[] not null default '{}',
  base_index numeric(20,8),
  current_index numeric(20,8),
  sort_order integer not null default 0,
  check(cardinality(iu_codes) between 1 and 3),
  unique(formula_id,symbol)
);

-- 8. PROGRAMACIÓN, VALORIZACIONES Y CONTROL DE OBRA
create table if not exists public.work_calendars (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  name text not null,
  hours_per_day numeric(8,3) not null default 8,
  workdays smallint[] not null default '{1,2,3,4,5,6}',
  holidays date[] not null default '{}'
);
create table if not exists public.schedule_tasks (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  budget_item_id uuid references public.budget_items(id) on delete set null,
  parent_id uuid references public.schedule_tasks(id) on delete cascade,
  wbs_code text,
  name text not null,
  duration_days numeric(14,4) not null default 1,
  start_date date,
  finish_date date,
  baseline_start date,
  baseline_finish date,
  actual_start date,
  actual_finish date,
  progress numeric(8,4) not null default 0 check(progress between 0 and 100),
  calendar_id uuid references public.work_calendars(id),
  sort_order integer not null default 0
);
create table if not exists public.task_dependencies (
  predecessor_id uuid not null references public.schedule_tasks(id) on delete cascade,
  successor_id uuid not null references public.schedule_tasks(id) on delete cascade,
  relationship text not null default 'FS' check(relationship in ('FS','SS','FF','SF')),
  lag_days numeric(14,4) not null default 0,
  primary key(predecessor_id,successor_id),
  check(predecessor_id<>successor_id)
);
create table if not exists public.valuations (
  id uuid primary key default gen_random_uuid(),
  budget_id uuid not null references public.project_budgets(id) on delete cascade,
  number integer not null,
  period_start date not null,
  period_end date not null,
  status text not null default 'draft' check(status in ('draft','submitted','approved','rejected','paid')),
  previous_amount numeric(22,8) not null default 0,
  current_amount numeric(22,8) not null default 0,
  cumulative_amount numeric(22,8) not null default 0,
  physical_progress numeric(9,6) not null default 0,
  notes text,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  unique(budget_id,number),
  check(period_end>=period_start)
);
create table if not exists public.valuation_details (
  id uuid primary key default gen_random_uuid(),
  valuation_id uuid not null references public.valuations(id) on delete cascade,
  budget_item_id uuid not null references public.budget_items(id),
  previous_quantity numeric(22,8) not null default 0,
  current_quantity numeric(22,8) not null default 0,
  cumulative_quantity numeric(22,8) not null default 0,
  unit_price_snapshot numeric(22,8) not null default 0,
  current_amount numeric(22,8) not null default 0,
  cumulative_amount numeric(22,8) not null default 0,
  unique(valuation_id,budget_item_id)
);
create table if not exists public.valuation_adjustments (
  id uuid primary key default gen_random_uuid(),
  valuation_id uuid not null references public.valuations(id) on delete cascade,
  adjustment_type text not null check(adjustment_type in ('polynomial_adjustment','advance_amortization','retention','deduction','additional','tax','other')),
  description text not null,
  reference_code text,
  amount numeric(22,8) not null default 0,
  sort_order integer not null default 0
);
create table if not exists public.project_cost_entries (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  entry_date date not null,
  description text not null,
  amount numeric(22,8) not null,
  cost_type text,
  source_reference text
);
create table if not exists public.project_snapshots (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  snapshot_date date not null,
  planned_value numeric(22,8) not null default 0,
  earned_value numeric(22,8) not null default 0,
  actual_cost numeric(22,8) not null default 0,
  planned_progress numeric(9,6) not null default 0,
  actual_progress numeric(9,6) not null default 0,
  unique(project_id,snapshot_date)
);

-- 9. VERSIONES, IMPORTACIONES, EXPORTACIONES Y AUDITORÍA
create table if not exists public.budget_revisions (
  id uuid primary key default gen_random_uuid(),
  budget_id uuid not null references public.project_budgets(id) on delete cascade,
  revision_number integer not null,
  description text,
  snapshot jsonb not null,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  unique(budget_id,revision_number)
);
create table if not exists public.data_transfers (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  project_id uuid references public.projects(id) on delete set null,
  transfer_type text not null check(transfer_type in ('import','export','backup','restore')),
  file_name text,
  format text,
  status text not null default 'pending',
  row_count integer,
  error_report jsonb,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create table if not exists public.audit_log (
  id bigint generated always as identity primary key,
  organization_id uuid references public.organizations(id) on delete cascade,
  user_id uuid references auth.users(id),
  table_name text not null,
  record_id uuid,
  action text not null check(action in ('insert','update','delete')),
  before_data jsonb,
  after_data jsonb,
  created_at timestamptz not null default now()
);

-- 10. ÍNDICES PARA CONSULTAS HABITUALES
create index if not exists projects_org_idx on public.projects(organization_id);
create index if not exists resources_org_type_idx on public.resource_catalog(organization_id,resource_type,is_active);
create index if not exists resource_prices_resource_date_idx on public.resource_prices(resource_id,valid_from desc);
create index if not exists budgets_project_idx on public.project_budgets(project_id,status);
create index if not exists subbudgets_budget_idx on public.subbudgets(budget_id,sort_order);
create index if not exists budget_tree_subbudget_order_idx on public.budget_tree(subbudget_id,sort_order);
create index if not exists budget_items_budget_idx on public.budget_items(budget_id,code);
create index if not exists apu_budget_item_idx on public.budget_item_apu(budget_item_id,sort_order);
create index if not exists valuations_budget_period_idx on public.valuations(budget_id,period_start,period_end);
create index if not exists schedule_project_order_idx on public.schedule_tasks(project_id,sort_order);

-- 11. CONTROL DE ACCESO MULTIORGANIZACIÓN
create or replace function public.gme_is_org_member(target_org uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.organization_members m where m.organization_id=target_org and m.user_id=auth.uid()) $$;
create or replace function public.gme_can_access_project(target_project uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.projects p join public.organization_members m on m.organization_id=p.organization_id where p.id=target_project and m.user_id=auth.uid()) $$;

alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.projects enable row level security;
alter table public.units enable row level security;
alter table public.resource_catalog enable row level security;
alter table public.resource_prices enable row level security;
alter table public.iu_catalog enable row level security;
alter table public.iu_indices enable row level security;
alter table public.title_catalog enable row level security;
alter table public.item_catalog enable row level security;
alter table public.item_catalog_components enable row level security;
alter table public.project_budgets enable row level security;
alter table public.subbudgets enable row level security;
alter table public.budget_tree enable row level security;
alter table public.budget_items enable row level security;
alter table public.budget_item_apu enable row level security;
alter table public.overhead_groups enable row level security;
alter table public.budget_footer_lines enable row level security;
alter table public.takeoff_sheets enable row level security;
alter table public.takeoff_lines enable row level security;
alter table public.polynomial_formulas enable row level security;
alter table public.polynomial_monomials enable row level security;
alter table public.work_calendars enable row level security;
alter table public.schedule_tasks enable row level security;
alter table public.task_dependencies enable row level security;
alter table public.valuations enable row level security;
alter table public.valuation_details enable row level security;
alter table public.valuation_adjustments enable row level security;
alter table public.project_cost_entries enable row level security;
alter table public.project_snapshots enable row level security;
alter table public.budget_revisions enable row level security;
alter table public.data_transfers enable row level security;
alter table public.audit_log enable row level security;

-- Políticas de lectura/escritura: cada miembro opera solo dentro de su organización.
drop policy if exists org_members_read on public.organizations;
create policy org_members_read on public.organizations for select using(public.gme_is_org_member(id));
drop policy if exists org_members_manage on public.organizations;
create policy org_members_manage on public.organizations for update using(exists(select 1 from public.organization_members m where m.organization_id=id and m.user_id=auth.uid() and m.role in ('owner','admin')));
drop policy if exists membership_read on public.organization_members;
create policy membership_read on public.organization_members for select using(public.gme_is_org_member(organization_id));
create or replace function public.gme_can_edit_org(target_org uuid)
returns boolean language sql stable security definer set search_path=public
as $ select exists(select 1 from public.organization_members m where m.organization_id=target_org and m.user_id=auth.uid() and m.role <> 'viewer') $;
create or replace function public.gme_can_edit_project(target_project uuid)
returns boolean language sql stable security definer set search_path=public
as $ select exists(select 1 from public.projects p join public.organization_members m on m.organization_id=p.organization_id where p.id=target_project and m.user_id=auth.uid() and m.role <> 'viewer') $;
create or replace function public.gme_is_org_admin(target_org uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.organization_members m where m.organization_id=target_org and m.user_id=auth.uid() and m.role in ('owner','admin')) $$;
drop policy if exists membership_admin_insert on public.organization_members;
create policy membership_admin_insert on public.organization_members for insert with check(public.gme_is_org_admin(organization_id));
drop policy if exists membership_admin_update on public.organization_members;
create policy membership_admin_update on public.organization_members for update using(public.gme_is_org_admin(organization_id)) with check(public.gme_is_org_admin(organization_id));
drop policy if exists membership_admin_delete on public.organization_members;
create policy membership_admin_delete on public.organization_members for delete using(public.gme_is_org_admin(organization_id));
drop policy if exists projects_member_all on public.projects;
drop policy if exists projects_member_read on public.projects;
drop policy if exists projects_member_manage on public.projects;
create policy projects_member_read on public.projects for select using(public.gme_is_org_member(organization_id));
create policy projects_member_manage on public.projects for all using(public.gme_can_edit_org(organization_id)) with check(public.gme_can_edit_org(organization_id));
drop policy if exists units_member_all on public.units;
drop policy if exists units_member_read on public.units;
drop policy if exists units_org_manage on public.units;
create policy units_member_read on public.units for select using(organization_id is null or public.gme_is_org_member(organization_id));
create policy units_org_manage on public.units for all using(organization_id is not null and public.gme_can_edit_org(organization_id)) with check(organization_id is not null and public.gme_can_edit_org(organization_id));
drop policy if exists resources_member_all on public.resource_catalog;
drop policy if exists resources_member_read on public.resource_catalog;
drop policy if exists resources_member_manage on public.resource_catalog;
create policy resources_member_read on public.resource_catalog for select using(public.gme_is_org_member(organization_id));
create policy resources_member_manage on public.resource_catalog for all using(public.gme_can_edit_org(organization_id)) with check(public.gme_can_edit_org(organization_id));
drop policy if exists resource_prices_member_all on public.resource_prices;
drop policy if exists resource_prices_member_read on public.resource_prices;
drop policy if exists resource_prices_member_manage on public.resource_prices;
create policy resource_prices_member_read on public.resource_prices for select using(exists(select 1 from public.resource_catalog r where r.id=resource_id and public.gme_is_org_member(r.organization_id)));
create policy resource_prices_member_manage on public.resource_prices for all using(exists(select 1 from public.resource_catalog r where r.id=resource_id and public.gme_can_edit_org(r.organization_id))) with check(exists(select 1 from public.resource_catalog r where r.id=resource_id and public.gme_can_edit_org(r.organization_id)));
drop policy if exists iu_catalog_member_read on public.iu_catalog;
create policy iu_catalog_member_read on public.iu_catalog for select using(auth.uid() is not null);
drop policy if exists iu_indices_member_read on public.iu_indices;
create policy iu_indices_member_read on public.iu_indices for select using(auth.uid() is not null);
drop policy if exists title_catalog_member_all on public.title_catalog;
drop policy if exists title_catalog_member_read on public.title_catalog;
drop policy if exists title_catalog_member_manage on public.title_catalog;
create policy title_catalog_member_read on public.title_catalog for select using(public.gme_is_org_member(organization_id));
create policy title_catalog_member_manage on public.title_catalog for all using(public.gme_can_edit_org(organization_id)) with check(public.gme_can_edit_org(organization_id));
drop policy if exists item_catalog_member_all on public.item_catalog;
drop policy if exists item_catalog_member_read on public.item_catalog;
drop policy if exists item_catalog_member_manage on public.item_catalog;
create policy item_catalog_member_read on public.item_catalog for select using(public.gme_is_org_member(organization_id));
create policy item_catalog_member_manage on public.item_catalog for all using(public.gme_can_edit_org(organization_id)) with check(public.gme_can_edit_org(organization_id));
drop policy if exists item_components_member_all on public.item_catalog_components;
drop policy if exists item_components_member_read on public.item_catalog_components;
drop policy if exists item_components_member_manage on public.item_catalog_components;
create policy item_components_member_read on public.item_catalog_components for select using(exists(select 1 from public.item_catalog i where i.id=item_id and public.gme_is_org_member(i.organization_id)));
create policy item_components_member_manage on public.item_catalog_components for all using(exists(select 1 from public.item_catalog i where i.id=item_id and public.gme_can_edit_org(i.organization_id))) with check(exists(select 1 from public.item_catalog i where i.id=item_id and public.gme_can_edit_org(i.organization_id)));

-- Tablas que dependen de presupuesto: se valida la organización a través del proyecto.
do $policies$
declare t text; project_expr text;
begin
 foreach t in array array['project_budgets','subbudgets','budget_tree','budget_items','budget_item_apu','overhead_groups','budget_footer_lines','takeoff_sheets','takeoff_lines','polynomial_formulas','polynomial_monomials','valuations','valuation_details','valuation_adjustments','budget_revisions'] loop
   execute format('drop policy if exists %I on public.%I',t||'_member_all',t);
   if t='project_budgets' then project_expr := 'project_id';
   elsif t in ('subbudgets','budget_tree','budget_items','budget_item_apu','overhead_groups','budget_footer_lines','takeoff_sheets','polynomial_formulas','valuations','budget_revisions') then
     project_expr := case t
       when 'subbudgets' then '(select b.project_id from public.project_budgets b join public.subbudgets s on s.budget_id=b.id where s.id=subbudgets.id)'
       when 'budget_tree' then '(select b.project_id from public.subbudgets s join public.project_budgets b on b.id=s.budget_id where s.id=subbudget_id)'
       when 'budget_items' then '(select project_id from public.project_budgets where id=budget_id)'
       when 'budget_item_apu' then '(select b.project_id from public.budget_items i join public.project_budgets b on b.id=i.budget_id where i.id=budget_item_id)'
       when 'overhead_groups' then '(select project_id from public.project_budgets where id=budget_id)'
       when 'budget_footer_lines' then '(select project_id from public.project_budgets where id=budget_id)'
       when 'takeoff_sheets' then '(select project_id from public.project_budgets where id=budget_id)'
       when 'polynomial_formulas' then '(select project_id from public.project_budgets where id=budget_id)'
       when 'valuations' then '(select project_id from public.project_budgets where id=budget_id)'
       when 'budget_revisions' then '(select project_id from public.project_budgets where id=budget_id)'
     end;
   elsif t='takeoff_lines' then project_expr := '(select b.project_id from public.takeoff_sheets s join public.project_budgets b on b.id=s.budget_id where s.id=sheet_id)';
   elsif t='polynomial_monomials' then project_expr := '(select b.project_id from public.polynomial_formulas f join public.project_budgets b on b.id=f.budget_id where f.id=formula_id)';
   elsif t='valuation_details' then project_expr := '(select b.project_id from public.valuations v join public.project_budgets b on b.id=v.budget_id where v.id=valuation_id)';
   elsif t='valuation_adjustments' then project_expr := '(select b.project_id from public.valuations v join public.project_budgets b on b.id=v.budget_id where v.id=valuation_id)';
   end if;
   execute format('drop policy if exists %I on public.%I',t||'_member_read',t);
   execute format('drop policy if exists %I on public.%I',t||'_member_manage',t);
   execute format('create policy %I on public.%I for select using (public.gme_can_access_project(%s))',t||'_member_read',t,project_expr);
   execute format('create policy %I on public.%I for all using (public.gme_can_edit_project(%s)) with check (public.gme_can_edit_project(%s))',t||'_member_manage',t,project_expr,project_expr);
 end loop;
end $policies$;

drop policy if exists calendars_member_all on public.work_calendars;
drop policy if exists calendars_member_read on public.work_calendars;
drop policy if exists calendars_member_manage on public.work_calendars;
create policy calendars_member_read on public.work_calendars for select using(public.gme_can_access_project(project_id));
create policy calendars_member_manage on public.work_calendars for all using(public.gme_can_edit_project(project_id)) with check(public.gme_can_edit_project(project_id));
drop policy if exists tasks_member_all on public.schedule_tasks;
drop policy if exists tasks_member_read on public.schedule_tasks;
drop policy if exists tasks_member_manage on public.schedule_tasks;
create policy tasks_member_read on public.schedule_tasks for select using(public.gme_can_access_project(project_id));
create policy tasks_member_manage on public.schedule_tasks for all using(public.gme_can_edit_project(project_id)) with check(public.gme_can_edit_project(project_id));
drop policy if exists dependencies_member_all on public.task_dependencies;
drop policy if exists dependencies_member_read on public.task_dependencies;
drop policy if exists dependencies_member_manage on public.task_dependencies;
create policy dependencies_member_read on public.task_dependencies for select using(exists(select 1 from public.schedule_tasks t where t.id=predecessor_id and public.gme_can_access_project(t.project_id)));
create policy dependencies_member_manage on public.task_dependencies for all using(exists(select 1 from public.schedule_tasks t where t.id=predecessor_id and public.gme_can_edit_project(t.project_id))) with check(exists(select 1 from public.schedule_tasks t where t.id=predecessor_id and public.gme_can_edit_project(t.project_id)) and exists(select 1 from public.schedule_tasks t where t.id=successor_id and public.gme_can_edit_project(t.project_id)));
drop policy if exists cost_entries_member_all on public.project_cost_entries;
drop policy if exists cost_entries_member_read on public.project_cost_entries;
drop policy if exists cost_entries_member_manage on public.project_cost_entries;
create policy cost_entries_member_read on public.project_cost_entries for select using(public.gme_can_access_project(project_id));
create policy cost_entries_member_manage on public.project_cost_entries for all using(public.gme_can_edit_project(project_id)) with check(public.gme_can_edit_project(project_id));
drop policy if exists snapshots_member_all on public.project_snapshots;
drop policy if exists snapshots_member_read on public.project_snapshots;
drop policy if exists snapshots_member_manage on public.project_snapshots;
create policy snapshots_member_read on public.project_snapshots for select using(public.gme_can_access_project(project_id));
create policy snapshots_member_manage on public.project_snapshots for all using(public.gme_can_edit_project(project_id)) with check(public.gme_can_edit_project(project_id));
drop policy if exists transfers_member_all on public.data_transfers;
drop policy if exists transfers_member_read on public.data_transfers;
drop policy if exists transfers_member_manage on public.data_transfers;
create policy transfers_member_read on public.data_transfers for select using(public.gme_is_org_member(organization_id));
create policy transfers_member_manage on public.data_transfers for all using(public.gme_can_edit_org(organization_id)) with check(public.gme_can_edit_org(organization_id));
drop policy if exists audit_member_read on public.audit_log;
create policy audit_member_read on public.audit_log for select using(public.gme_is_org_member(organization_id));

-- Alta inicial de organización: el usuario autenticado crea la organización
-- y queda asignado como owner en una única transacción.
create or replace function public.gme_create_organization(org_name text, org_tax_id text default null)
returns uuid language plpgsql security definer set search_path=public
as $$
declare new_org uuid;
begin
 if auth.uid() is null then raise exception 'Se requiere autenticación'; end if;
 if nullif(trim(org_name),'') is null then raise exception 'El nombre de la organización es obligatorio'; end if;
 insert into public.organizations(name,tax_id) values(trim(org_name),nullif(trim(org_tax_id),'')) returning id into new_org;
 insert into public.organization_members(organization_id,user_id,role) values(new_org,auth.uid(),'owner');
 return new_org;
end $$;
revoke all on function public.gme_create_organization(text,text) from public;
grant execute on function public.gme_create_organization(text,text) to authenticated;

-- Un ítem presupuestal solo puede aparecer una vez en el árbol de su versión.
create unique index if not exists budget_tree_item_once_uq
 on public.budget_tree(budget_item_id) where budget_item_id is not null;

-- Impide enlazar nodos padre de otro subpresupuesto.
create or replace function public.gme_validate_budget_tree_parent()
returns trigger language plpgsql set search_path=public
as $$
declare parent_subbudget uuid;
begin
 if new.parent_id is not null then
   select subbudget_id into parent_subbudget from public.budget_tree where id=new.parent_id;
   if parent_subbudget is null or parent_subbudget<>new.subbudget_id then
     raise exception 'El nodo padre debe pertenecer al mismo subpresupuesto';
   end if;
 end if;
 return new;
end $$;
drop trigger if exists budget_tree_parent_guard on public.budget_tree;
create trigger budget_tree_parent_guard before insert or update of parent_id,subbudget_id
 on public.budget_tree for each row execute function public.gme_validate_budget_tree_parent();


-- 12. INTEGRIDAD ENTRE ORGANIZACIONES, PRESUPUESTOS Y REFERENCIAS
-- Las FK garantizan existencia; estos triggers garantizan que las referencias
-- pertenezcan al mismo ámbito lógico (organización, presupuesto o proyecto).
create or replace function public.gme_guard_item_component_scope()
returns trigger language plpgsql set search_path=public
as $$1declare owner_org uuid; ref_org uuid;
begin
 select organization_id into owner_org from public.item_catalog where id=new.item_id;
 if owner_org is null then raise exception 'Partida de catálogo inexistente'; end if;
 if new.resource_id is not null then
  select organization_id into ref_org from public.resource_catalog where id=new.resource_id;
  if ref_org is distinct from owner_org then raise exception 'El recurso debe pertenecer a la misma organización que la partida'; end if;
 end if;
 if new.subitem_id is not null then
  select organization_id into ref_org from public.item_catalog where id=new.subitem_id;
  if ref_org is distinct from owner_org then raise exception 'La subpartida debe pertenecer a la misma organización'; end if;
 end if;
 return new;
end $$1
drop trigger if exists item_component_scope_guard on public.item_catalog_components;
create trigger item_component_scope_guard before insert or update on public.item_catalog_components
for each row execute function public.gme_guard_item_component_scope();

create or replace function public.gme_guard_budget_item_scope()
returns trigger language plpgsql set search_path=public
as $$1declare budget_org uuid; catalog_org uuid;
begin
 select p.organization_id into budget_org from public.project_budgets b join public.projects p on p.id=b.project_id where b.id=new.budget_id;
 if budget_org is null then raise exception 'Presupuesto inexistente'; end if;
 if new.catalog_item_id is not null then
  select organization_id into catalog_org from public.item_catalog where id=new.catalog_item_id;
  if catalog_org is distinct from budget_org then raise exception 'La partida de catálogo pertenece a otra organización'; end if;
 end if;
 return new;
end $$1
drop trigger if exists budget_item_scope_guard on public.budget_items;
create trigger budget_item_scope_guard before insert or update on public.budget_items
for each row execute function public.gme_guard_budget_item_scope();

create or replace function public.gme_guard_budget_apu_scope()
returns trigger language plpgsql set search_path=public
as $$1declare parent_budget uuid; parent_org uuid; ref_org uuid; parent_catalog uuid; component_item uuid; sub_budget uuid;
begin
 select b.id,p.organization_id,i.catalog_item_id into parent_budget,parent_org,parent_catalog
 from public.budget_items i join public.project_budgets b on b.id=i.budget_id join public.projects p on p.id=b.project_id
 where i.id=new.budget_item_id;
 if parent_budget is null then raise exception 'Partida presupuestal inexistente'; end if;
 if new.resource_id is not null then
  select organization_id into ref_org from public.resource_catalog where id=new.resource_id;
  if ref_org is distinct from parent_org then raise exception 'El recurso APU pertenece a otra organización'; end if;
 end if;
 if new.subitem_budget_item_id is not null then
  select budget_id into sub_budget from public.budget_items where id=new.subitem_budget_item_id;
  if sub_budget is distinct from parent_budget then raise exception 'La subpartida APU debe pertenecer al mismo presupuesto'; end if;
 end if;
 if new.source_component_id is not null then
  select item_id into component_item from public.item_catalog_components where id=new.source_component_id;
  if parent_catalog is null or component_item is distinct from parent_catalog then
   raise exception 'El componente de origen no corresponde a la partida de catálogo seleccionada';
  end if;
 end if;
 return new;
end $$1
drop trigger if exists budget_apu_scope_guard on public.budget_item_apu;
create trigger budget_apu_scope_guard before insert or update on public.budget_item_apu
for each row execute function public.gme_guard_budget_apu_scope();

create or replace function public.gme_guard_budget_tree_scope()
returns trigger language plpgsql set search_path=public
as $$1declare tree_budget uuid; item_budget uuid;
begin
 select budget_id into tree_budget from public.subbudgets where id=new.subbudget_id;
 if tree_budget is null then raise exception 'Subpresupuesto inexistente'; end if;
 if new.budget_item_id is not null then
  select budget_id into item_budget from public.budget_items where id=new.budget_item_id;
  if item_budget is distinct from tree_budget then raise exception 'La partida debe pertenecer al mismo presupuesto del árbol'; end if;
 end if;
 return new;
end $$1
drop trigger if exists budget_tree_scope_guard on public.budget_tree;
create trigger budget_tree_scope_guard before insert or update on public.budget_tree
for each row execute function public.gme_guard_budget_tree_scope();

create or replace function public.gme_guard_valuation_detail_scope()
returns trigger language plpgsql set search_path=public
as $$1declare valuation_budget uuid; item_budget uuid;
begin
 select budget_id into valuation_budget from public.valuations where id=new.valuation_id;
 select budget_id into item_budget from public.budget_items where id=new.budget_item_id;
 if valuation_budget is null or item_budget is distinct from valuation_budget then
  raise exception 'El detalle de valorización debe usar una partida del mismo presupuesto';
 end if;
 return new;
end $$1
drop trigger if exists valuation_detail_scope_guard on public.valuation_details;
create trigger valuation_detail_scope_guard before insert or update on public.valuation_details
for each row execute function public.gme_guard_valuation_detail_scope();

create or replace function public.gme_guard_task_dependency_scope()
returns trigger language plpgsql set search_path=public
as $$1declare pred_project uuid; succ_project uuid;
begin
 select project_id into pred_project from public.schedule_tasks where id=new.predecessor_id;
 select project_id into succ_project from public.schedule_tasks where id=new.successor_id;
 if pred_project is null or succ_project is distinct from pred_project then
  raise exception 'Las actividades relacionadas deben pertenecer al mismo proyecto';
 end if;
 return new;
end $$1
drop trigger if exists task_dependency_scope_guard on public.task_dependencies;
create trigger task_dependency_scope_guard before insert or update on public.task_dependencies
for each row execute function public.gme_guard_task_dependency_scope();

commit;

-- NOTAS DE IMPLEMENTACIÓN:
-- A) La app aún debe implementar transacciones CRUD y autenticación Supabase antes de usar este modelo.
-- B) Los precios y descripciones de APU se guardan como snapshots para conservar la historia del presupuesto.
-- C) No cargar índices INEI inventados: poblar iu_catalog e iu_indices desde publicaciones oficiales verificadas.
-- D) Validar reglas peruanas de pie, GG, IGV, reajuste y valorizaciones según el contrato y expediente.
-- E) Las políticas RLS son una base de aislamiento por organización; revisar y probar permisos por rol antes de producción.
