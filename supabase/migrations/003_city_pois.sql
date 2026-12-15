-- ============================================================================
-- Locale — Şehir Noktaları (Belediye Açık Veri + OSM + Nöbetçi Eczane)
-- Migration: 003_city_pois.sql
-- ============================================================================

create table if not exists public.city_pois (
  id uuid primary key default gen_random_uuid(),
  external_id text unique not null,
  city_id text not null references public.cities(id) on delete cascade,
  category text not null check (
    category in (
      'duty_pharmacy',
      'bus_stop',
      'kent_kart',
      'smart_kiosk',
      'wifi',
      'atm',
      'parking',
      'ev_charging',
      'taxi',
      'ferry',
      'health',
      'assembly'
    )
  ),
  name text not null check (char_length(trim(name)) between 1 and 120),
  subtitle text not null default '' check (char_length(subtitle) <= 250),
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  source_name text not null default '',
  source_license text not null default '',
  updated_at timestamptz not null default now()
);

create index if not exists idx_city_pois_city_category
  on public.city_pois (city_id, category);

alter table public.city_pois enable row level security;

drop policy if exists "city_pois_public_read" on public.city_pois;
create policy "city_pois_public_read" on public.city_pois
  for select to anon, authenticated
  using (true);

drop policy if exists "city_pois_admin_all" on public.city_pois;
create policy "city_pois_admin_all" on public.city_pois
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());
