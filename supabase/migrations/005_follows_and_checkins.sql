-- ============================================================================
-- Locale — Mekân Takibi & Doğrulanmış QR Ziyaret / Kampanya Kullanım Sayacı
-- Migration: 005_follows_and_checkins.sql
-- ============================================================================

-- 1. Mekân Takip Tablosu
create table if not exists public.business_follows (
  user_id uuid not null references public.profiles(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, business_id)
);

create index if not exists idx_business_follows_business_id
  on public.business_follows (business_id);

alter table public.business_follows enable row level security;

drop policy if exists "business_follows_owner_all" on public.business_follows;
create policy "business_follows_owner_all" on public.business_follows
  for all to authenticated
  using (user_id = auth.uid() or public.is_admin())
  with check (user_id = auth.uid() or public.is_admin());

-- 2. Doğrulanmış QR Ziyaret / Kampanya Kullanım Kayıtları
create table if not exists public.business_checkins (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  post_id uuid references public.posts(id) on delete set null,
  verified_via text not null default 'qr_gps' check (verified_via in ('qr_gps', 'qr_only')),
  created_at timestamptz not null default now()
);

create index if not exists idx_business_checkins_business_created
  on public.business_checkins (business_id, created_at desc);

alter table public.business_checkins enable row level security;

drop policy if exists "business_checkins_owner_or_admin_select" on public.business_checkins;
create policy "business_checkins_owner_or_admin_select" on public.business_checkins
  for select to authenticated
  using (
    user_id = auth.uid()
    or public.is_admin()
    or exists (
      select 1
      from public.businesses b
      where b.id = business_checkins.business_id
        and b.owner_user_id = auth.uid()
    )
  );

-- 3. Doğrulanmış QR Check-in (Ziyaret / Kampanya Kullanımı) Kaydetme RPC'si
create or replace function public.record_business_checkin(
  p_business_id uuid,
  p_qr_token text,
  p_post_id uuid default null,
  p_verified_via text default 'qr_gps'
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_business public.businesses%rowtype;
  v_expected_token text;
  v_checkin_id uuid;
begin
  if v_uid is null then
    raise exception 'Giriş yapmanız gerekiyor';
  end if;

  if p_verified_via not in ('qr_gps', 'qr_only') then
    raise exception 'Geçersiz doğrulama yöntemi';
  end if;

  select * into v_business
  from public.businesses
  where id = p_business_id;

  if not found or v_business.verification_status <> 'approved' then
    raise exception 'İşletme bulunamadı veya henüz onaylanmadı';
  end if;

  if v_business.owner_user_id = v_uid then
    raise exception 'Kendi işletmenize ziyaret kaydı ekleyemezsiniz';
  end if;

  select qr_token into v_expected_token
  from public.business_qr_tokens
  where business_id = p_business_id;

  if v_expected_token is null or v_expected_token <> trim(coalesce(p_qr_token, '')) then
    raise exception 'Geçersiz veya tanınmayan işletme QR kodu';
  end if;

  insert into public.business_checkins (
    business_id,
    user_id,
    post_id,
    verified_via
  )
  values (
    p_business_id,
    v_uid,
    p_post_id,
    p_verified_via
  )
  returning id into v_checkin_id;

  return v_checkin_id;
end;
$$;

grant execute on function public.record_business_checkin(uuid, text, uuid, text) to authenticated;
