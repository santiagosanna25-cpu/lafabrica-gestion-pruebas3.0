-- LA FÁBRICA 2.0 · 01 Esquema. No borra datos ni renombra columnas.
begin;
create extension if not exists pgcrypto;

create table if not exists public.profiles(user_id uuid primary key references auth.users(id), role text not null default 'familia', created_at timestamptz default now());
create table if not exists public.customers(id uuid primary key default gen_random_uuid(), name text not null, phone text, address text, notes text, active boolean default true, created_at timestamptz default now());
create table if not exists public.orders(id uuid primary key default gen_random_uuid(), order_number bigint, customer_id uuid references public.customers(id), customer_name text, status text default 'pendiente', notes text, total numeric default 0, created_by uuid, created_at timestamptz default now());
create table if not exists public.order_items(id uuid primary key default gen_random_uuid(), order_id uuid references public.orders(id) on delete cascade, product_name text, flavor text, quantity numeric, unit_price numeric, subtotal numeric);
create table if not exists public.production_days(id uuid primary key default gen_random_uuid(), production_date date not null, notes text, created_by uuid default auth.uid(), created_at timestamptz default now());
create table if not exists public.production_items(id uuid primary key default gen_random_uuid(), production_day_id uuid references public.production_days(id) on delete cascade, product_name text, category text, flavor text, quantity numeric, unit text);

create table if not exists public.categories(id uuid primary key default gen_random_uuid(), name text not null unique, sort int default 0, active boolean not null default true);
create table if not exists public.products(id uuid primary key default gen_random_uuid(), name text not null unique, category_id uuid not null references public.categories(id), price numeric check(price>=0), unit text not null default 'unidad', has_flavors boolean not null default false, active boolean not null default true);
create table if not exists public.flavors(id uuid primary key default gen_random_uuid(), name text not null unique, active boolean not null default true);
create table if not exists public.settings(key text primary key, value jsonb not null);
create table if not exists public.activity_log(id bigint generated always as identity primary key, user_id uuid, table_name text, action text, row_id text, created_at timestamptz default now());

alter table public.orders add column if not exists delivery_date date;
alter table public.orders add column if not exists request_id uuid;
alter table public.orders add column if not exists updated_at timestamptz default now();
alter table public.order_items add column if not exists product_id uuid references public.products(id);
alter table public.order_items add column if not exists category text;
alter table public.production_items add column if not exists product_id uuid references public.products(id);
alter table public.production_items add column if not exists done boolean not null default false;
alter table public.production_days alter column created_by set default auth.uid();

-- Evita que una migración falle silenciosamente por datos duplicados preexistentes.
do $$
begin
  if exists(select 1 from public.orders where order_number is not null group by order_number having count(*)>1) then
    raise exception 'Hay números de pedido duplicados. Corregilos antes de crear orders_number_uq.';
  end if;
  if exists(select 1 from public.production_days group by production_date having count(*)>1) then
    raise exception 'Hay más de un día de producción para la misma fecha. Revisalo antes de crear production_date_uq.';
  end if;
end $$;

create unique index if not exists orders_number_uq on public.orders(order_number);
create unique index if not exists orders_request_uq on public.orders(request_id);
create unique index if not exists production_date_uq on public.production_days(production_date);
create index if not exists orders_customer_idx on public.orders(customer_id);
create index if not exists orders_created_idx on public.orders(created_at desc);
create index if not exists orders_status_idx on public.orders(status);
create index if not exists order_items_order_idx on public.order_items(order_id);
create index if not exists production_items_day_idx on public.production_items(production_day_id);
commit;
