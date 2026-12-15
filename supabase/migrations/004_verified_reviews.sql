-- ============================================================================
-- Locale — Doğrulanmış QR + GPS İşletme Puanlama Sistemi
-- Migration: 004_verified_reviews.sql
-- ============================================================================

-- 1. Her işletmeye özel gizli QR anahtarı (yalnızca işletme sahibi ve admin görebilir).
create table if not exists public.business_qr_tokens (
  business_id uuid primary key references public.businesses(id) on delete cascade,
  qr_token text not null unique default encode(gen_random_bytes(12), 'hex'),
  created_at timestamptz not null default now()
);

alter table public.business_qr_tokens enable row level security;

drop policy if exists "business_qr_tokens_owner_or_admin_select" on public.business_qr_tokens;
create policy "business_qr_tokens_owner_or_admin_select" on public.business_qr_tokens
  for select to authenticated
  using (
    public.is_admin()
    or exists (
      select 1
      from public.businesses b
      where b.id = business_qr_tokens.business_id
        and b.owner_user_id = auth.uid()
    )
  );

-- 2. Doğrulanmış ziyaretçi puanları (serbest metin yorum yok; 1-5 yıldız + max 3 hızlı etiket).
create table if not exists public.business_reviews (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  tags text[] not null default '{}' check (coalesce(array_length(tags, 1), 0) <= 3),
  verified_via text not null default 'qr_gps' check (verified_via in ('qr_gps', 'qr_only')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, user_id)
);

create index if not exists idx_business_reviews_business_id
  on public.business_reviews (business_id);

drop trigger if exists trg_business_reviews_updated_at on public.business_reviews;
create trigger trg_business_reviews_updated_at
  before update on public.business_reviews
  for each row execute function public.set_updated_at();

alter table public.business_reviews enable row level security;

-- Herkes doğrulanmış puan özetlerini okuyabilir (kişisel bilgi/yorum içermez).
drop policy if exists "business_reviews_public_read" on public.business_reviews;
create policy "business_reviews_public_read" on public.business_reviews
  for select to anon, authenticated
  using (true);

-- Kullanıcı kendi puanını silebilir, admin tüm puanları yönetebilir.
-- Yazma/güncelleme yalnızca aşağıdaki SECURITY DEFINER RPC ile yapılır.
drop policy if exists "business_reviews_owner_or_admin_delete" on public.business_reviews;
create policy "business_reviews_owner_or_admin_delete" on public.business_reviews
  for delete to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- 3. İşletme sahibine veya admine sabit QR token'ı getiren/oluşturan RPC.
create or replace function public.get_or_create_business_qr_token(p_business_id uuid)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_business public.businesses%rowtype;
  v_token text;
begin
  if v_uid is null then
    raise exception 'Giriş yapmanız gerekiyor';
  end if;

  select * into v_business
  from public.businesses
  where id = p_business_id;

  if not found then
    raise exception 'İşletme bulunamadı';
  end if;

  if not public.is_admin() and v_business.owner_user_id is distinct from v_uid then
    raise exception 'Bu işletmenin QR koduna erişim yetkiniz yok';
  end if;

  insert into public.business_qr_tokens (business_id)
  values (p_business_id)
  on conflict (business_id) do nothing;

  select qr_token into v_token
  from public.business_qr_tokens
  where business_id = p_business_id;

  return v_token;
end;
$$;

-- 4. Doğrulanmış QR puanlama RPC'si (anti-spam + sahip engeli + token doğrulaması).
create or replace function public.submit_verified_business_review(
  p_business_id uuid,
  p_qr_token text,
  p_rating smallint,
  p_tags text[] default '{}',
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
  v_allowed_tags constant text[] := array[
    'lezzetli',
    'guler_yuzlu',
    'temiz',
    'uygun_fiyat',
    'hizli_servis',
    'calismaya_uygun',
    'atmosfer'
  ];
  v_clean_tags text[];
  v_review_id uuid;
begin
  if v_uid is null then
    raise exception 'Puan vermek için giriş yapmanız gerekiyor';
  end if;

  if p_rating is null or p_rating < 1 or p_rating > 5 then
    raise exception 'Puan 1 ile 5 arasında olmalıdır';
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
    raise exception 'Kendi işletmenize puan veremezsiniz';
  end if;

  select qr_token into v_expected_token
  from public.business_qr_tokens
  where business_id = p_business_id;

  if v_expected_token is null or v_expected_token <> trim(coalesce(p_qr_token, '')) then
    raise exception 'Geçersiz veya tanınmayan işletme QR kodu';
  end if;

  -- Yalnızca izin verilen etiketlerden en fazla 3 benzersiz etiket kabul edilir.
  select coalesce(array_agg(distinct t), '{}')
  into v_clean_tags
  from (
    select unnest(coalesce(p_tags, '{}')) as t
  ) s
  where t = any(v_allowed_tags);

  if coalesce(array_length(v_clean_tags, 1), 0) > 3 then
    v_clean_tags := v_clean_tags[1:3];
  end if;

  insert into public.business_reviews (
    business_id,
    user_id,
    rating,
    tags,
    verified_via
  )
  values (
    p_business_id,
    v_uid,
    p_rating,
    v_clean_tags,
    p_verified_via
  )
  on conflict (business_id, user_id) do update
  set
    rating = excluded.rating,
    tags = excluded.tags,
    verified_via = excluded.verified_via,
    updated_at = now()
  returning id into v_review_id;

  return v_review_id;
end;
$$;

grant execute on function public.get_or_create_business_qr_token(uuid) to authenticated;
grant execute on function public.submit_verified_business_review(uuid, text, smallint, text[], text) to authenticated;
