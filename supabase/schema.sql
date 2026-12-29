-- Smart Bazar initial database foundation for Supabase/Postgres.
-- This file defines data structures only. It does NOT connect a payment gateway
-- or move real money. Add reviewed RLS policies and server-side order functions
-- before connecting the public website.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  phone text,
  account_role text not null default 'customer'
    check (account_role in ('customer', 'seller', 'admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.seller_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  shop_name text not null,
  contact_phone text not null,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id),
  name text not null,
  description text,
  price_bdt numeric(12,2) not null check (price_bdt >= 0),
  stock integer not null default 0 check (stock >= 0),
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id),
  subtotal_bdt numeric(12,2) not null check (subtotal_bdt >= 0),
  commission_rate numeric(5,4) not null default 0.0500
    check (commission_rate >= 0 and commission_rate <= 1),
  commission_bdt numeric(12,2) not null default 0 check (commission_bdt >= 0),
  seller_amount_bdt numeric(12,2) not null default 0 check (seller_amount_bdt >= 0),
  payment_status text not null default 'pending'
    check (payment_status in ('pending', 'paid', 'failed', 'refunded')),
  order_status text not null default 'placed'
    check (order_status in ('placed', 'processing', 'shipped', 'delivered', 'cancelled')),
  created_at timestamptz not null default now(),
  check (commission_bdt + seller_amount_bdt = subtotal_bdt)
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id),
  seller_id uuid not null references public.profiles(id),
  product_name text not null,
  quantity integer not null check (quantity > 0),
  unit_price_bdt numeric(12,2) not null check (unit_price_bdt >= 0),
  line_total_bdt numeric(12,2) not null check (line_total_bdt >= 0)
);

create table if not exists public.commission_ledger (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id),
  gross_amount_bdt numeric(12,2) not null check (gross_amount_bdt >= 0),
  commission_rate numeric(5,4) not null default 0.0500
    check (commission_rate >= 0 and commission_rate <= 1),
  commission_amount_bdt numeric(12,2) not null check (commission_amount_bdt >= 0),
  status text not null default 'pending'
    check (status in ('pending', 'available', 'paid_out', 'reversed')),
  created_at timestamptz not null default now()
);

-- RLS is enabled on every exposed table. No permissive client policies are
-- added here: access must be granted only after trusted admin-role handling,
-- seller ownership checks, and server-side payment verification are implemented.
alter table public.profiles enable row level security;
alter table public.seller_applications enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.commission_ledger enable row level security;

-- IMPORTANT:
-- Never calculate or release commission from browser-submitted values.
-- A trusted server function/webhook must verify a successful gateway payment,
-- calculate the 5% commission, and write the ledger exactly once.
-- Personal bKash accounts are not configured as automatic marketplace payouts.
