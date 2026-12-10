-- GME PROJECT | Esquema inicial Supabase (PostgreSQL)
-- Aplicar en Supabase SQL Editor. Revisar y adaptar clasificadores y reglas contractuales.
create extension if not exists pgcrypto;
create table if not exists public.organizations (
 id uuid primary key default gen_random_uuid(), name text not null,
 created_at timestamptz not null default now()
);
create table if not exists public.organization_members (
 organization_id uuid references public.organizations(id) on delete cascade,
 user_id uuid references auth.users(id) on delete cascade,
 role text not null default 'viewer' check (role in ('owner','admin','engineer','budgeter','resident','viewer')),
 primary key (organization_id,user_id)
);
create table if not exists public.projects (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 code text, name text not null, client text, contract_number text,
 start_date date, finish_date date, base_budget numeric(18,2) not null default 0,
 status text not null default 'formulation',
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.resources (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 code text, name text not null, unit text, resource_type text not null,
 price numeric(18,6) not null default 0, price_date date, created_at timestamptz default now()
);
create table if not exists public.budget_items (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 parent_id uuid references public.budget_items(id) on delete cascade,
 code text not null, description text not null, unit text, quantity numeric(20,6) not null default 0,
 unit_price numeric(18,6) not null default 0, sort_order integer not null default 0,
 created_at timestamptz default now()
);
create table if not exists public.apu_resources (
 id uuid primary key default gen_random_uuid(), budget_item_id uuid not null references public.budget_items(id) on delete cascade,
 resource_id uuid references public.resources(id), description text, unit text,
 quantity_per_unit numeric(20,8) not null default 0, price numeric(18,6) not null default 0,
 resource_type text
);
create table if not exists public.takeoff_sheets (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 code text, title text not null, specialty text, version integer not null default 1,
 created_at timestamptz default now()
);
create table if not exists public.takeoff_lines (
 id uuid primary key default gen_random_uuid(), sheet_id uuid not null references public.takeoff_sheets(id) on delete cascade,
 budget_item_id uuid references public.budget_items(id), description text not null,
 length numeric(20,6) default 1, width numeric(20,6) default 1, height numeric(20,6) default 1,
 factor numeric(20,6) default 1, quantity numeric(20,6) not null default 0, unit text, reference text, sort_order integer default 0
);
create table if not exists public.schedule_tasks (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 wbs_code text, name text not null, duration_days numeric(12,3) not null default 1,
 start_date date, finish_date date, progress numeric(6,3) not null default 0,
 calendar_id uuid, baseline_start date, baseline_finish date, sort_order integer default 0
);
create table if not exists public.task_dependencies (
 predecessor_id uuid not null references public.schedule_tasks(id) on delete cascade,
 successor_id uuid not null references public.schedule_tasks(id) on delete cascade,
 relationship text not null default 'FS' check (relationship in ('FS','SS','FF','SF')),
 lag_days numeric(12,3) not null default 0,
 primary key(predecessor_id,successor_id),
 check(predecessor_id <> successor_id)
);
create table if not exists public.analytical_budget_lines (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 classifier_code text, classifier_description text not null, component text, amount numeric(18,2) not null default 0,
 funding_source text, cost_center text
);
create table if not exists public.valuations (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 valuation_number integer not null, period_start date, period_end date, status text not null default 'draft',
 previous_amount numeric(18,2) default 0, current_amount numeric(18,2) default 0,
 cumulative_amount numeric(18,2) default 0, physical_progress numeric(8,4) default 0,
 approved_at timestamptz, created_at timestamptz default now(), unique(project_id,valuation_number)
);
create table if not exists public.valuation_details (
 id uuid primary key default gen_random_uuid(), valuation_id uuid not null references public.valuations(id) on delete cascade,
 budget_item_id uuid not null references public.budget_items(id), previous_quantity numeric(20,6) default 0,
 current_quantity numeric(20,6) default 0, cumulative_quantity numeric(20,6) default 0,
 unit_price numeric(18,6) default 0, amount numeric(18,2) default 0
);
create table if not exists public.project_cost_entries (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 entry_date date not null, description text, amount numeric(18,2) not null default 0,
 cost_type text, source_reference text
);
create table if not exists public.project_snapshots (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 snapshot_date date not null, planned_value numeric(18,2) default 0, earned_value numeric(18,2) default 0,
 actual_cost numeric(18,2) default 0, planned_progress numeric(8,4) default 0, actual_progress numeric(8,4) default 0,
 unique(project_id,snapshot_date)
);
-- RLS: habilitar políticas después de definir el flujo de creación de organización y membresías.
-- No se exponen datos mediante políticas abiertas. Las tablas deben protegerse por organización
-- verificando organization_members y la relación project_id -> projects.organization_id.
alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.projects enable row level security;
alter table public.resources enable row level security;
alter table public.budget_items enable row level security;
alter table public.apu_resources enable row level security;
alter table public.takeoff_sheets enable row level security;
alter table public.takeoff_lines enable row level security;
alter table public.schedule_tasks enable row level security;
alter table public.task_dependencies enable row level security;
alter table public.analytical_budget_lines enable row level security;
alter table public.valuations enable row level security;
alter table public.valuation_details enable row level security;
alter table public.project_cost_entries enable row level security;
alter table public.project_snapshots enable row level security;
-- IMPORTANTE: RLS sin políticas implica acceso denegado a usuarios API no privilegiados.
-- Crear políticas específicas por organización antes de conectar el frontend.


-- Clasificación ampliada de recursos para APU y fórmula polinómica.
alter table public.resources
 add column if not exists internal_code text,
 add column if not exists resource_family text,
 add column if not exists iu_code text,
 add column if not exists is_active boolean not null default true;
create unique index if not exists resources_org_internal_code_uq
 on public.resources(organization_id, internal_code)
 where internal_code is not null and internal_code <> '';

-- Una fórmula por cada parte homogénea del presupuesto; una obra puede requerir varias.
create table if not exists public.polynomial_formulas (
 id uuid primary key default gen_random_uuid(),
 project_id uuid not null references public.projects(id) on delete cascade,
 code text not null,
 name text not null,
 budget_component text,
 base_month date,
 sort_order integer not null default 0,
 work_group text not null default 'obra-principal',
 created_at timestamptz not null default now(),
 unique(project_id, code)
);
alter table public.polynomial_formulas add column if not exists work_group text not null default 'obra-principal';
create table if not exists public.polynomial_monomials (
 id uuid primary key default gen_random_uuid(),
 formula_id uuid not null references public.polynomial_formulas(id) on delete cascade,
 code text not null,
 description text not null,
 component_type text not null check (component_type in ('labor','materials','equipment','various','overheads_profit')),
 coefficient numeric(6,3) not null check (coefficient >= 0.050 and coefficient <= 1.000),
 iu_codes text[] not null default '{}',
 base_index numeric(14,6),
 current_index numeric(14,6),
 sort_order integer not null default 0,
 check (cardinality(iu_codes) <= 3),
 unique(formula_id, code)
);
create index if not exists polynomial_formulas_project_idx on public.polynomial_formulas(project_id);
create index if not exists polynomial_monomials_formula_idx on public.polynomial_monomials(formula_id);

-- Límites de estructura del D.S. 011-79-VC: hasta 8 monomios por fórmula
-- y hasta 4 fórmulas por obra (validación adicional de la aplicación).
create or replace function public.gme_check_polynomial_limits()
returns trigger language plpgsql as $$
declare
 target_formula uuid;
 target_project uuid;
 target_work_group text;
 item_count integer;
begin
 if tg_table_name = 'polynomial_monomials' then
   target_formula := new.formula_id;
   select count(*) into item_count from public.polynomial_monomials
    where formula_id = target_formula;
   if item_count >= 8 then
     raise exception 'Una fórmula polinómica no puede exceder 8 monomios';
   end if;
 else
   target_project := new.project_id;
   target_work_group := coalesce(new.work_group, 'obra-principal');
   select count(*) into item_count from public.polynomial_formulas
    where project_id = target_project;
   if item_count >= 8 then
     raise exception 'Un contrato no puede exceder 8 fórmulas en esta configuración';
   end if;
   select count(*) into item_count from public.polynomial_formulas
    where project_id = target_project and work_group = target_work_group;
   if item_count >= 4 then
     raise exception 'Una obra no puede exceder 4 fórmulas polinómicas';
   end if;
 end if;
 return new;
end $$;
drop trigger if exists polynomial_monomials_limit on public.polynomial_monomials;
create trigger polynomial_monomials_limit before insert on public.polynomial_monomials
 for each row execute function public.gme_check_polynomial_limits();
drop trigger if exists polynomial_formulas_limit on public.polynomial_formulas;
create trigger polynomial_formulas_limit before insert on public.polynomial_formulas
 for each row execute function public.gme_check_polynomial_limits();

alter table public.polynomial_formulas enable row level security;
alter table public.polynomial_monomials enable row level security;
