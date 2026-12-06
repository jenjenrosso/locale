-- ============================================================================
-- Locale — Çanakkale Pilotlu Yerel Şehir Keşif Uygulaması
-- Migration: 001_initial_schema.sql
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. TABLOLAR
-- ----------------------------------------------------------------------------

create table if not exists public.cities (
  id text primary key check (id ~ '^[a-z0-9_-]{2,40}$'),
  name text not null check (char_length(trim(name)) between 2 and 60),
  districts text[] not null default '{}',
  is_active boolean not null default false,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text check (full_name is null or char_length(full_name) <= 100),
  role text not null default 'individual' check (role in ('individual', 'admin')),
  selected_city_id text references public.cities(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.businesses (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid unique references public.profiles(id) on delete set null,
  city_id text not null references public.cities(id),
  district text not null check (char_length(trim(district)) between 2 and 60),
  name text not null check (char_length(trim(name)) between 2 and 60),
  description text not null default '' check (char_length(description) <= 500),
  category text not null check (
    category in (
      'kafe',
      'restoran',
      'magaza',
      'etkinlik_mekani',
      'spor_salonu',
      'kurum',
      'universite_kulubu',
      'stk',
      'diger'
    )
  ),
  logo_url text,
  phone text not null check (char_length(trim(phone)) between 7 and 20),
  whatsapp_phone text check (
    whatsapp_phone is null
    or char_length(trim(whatsapp_phone)) between 7 and 20
  ),
  maps_url text check (maps_url is null or maps_url ~* '^https?://'),
  instagram_handle text check (
    instagram_handle is null
    or char_length(trim(instagram_handle)) <= 40
  ),
  address text check (address is null or char_length(address) <= 250),
  verification_status text not null default 'pending' check (
    verification_status in ('pending', 'approved', 'rejected')
  ),
  rejection_reason text check (
    rejection_reason is null
    or char_length(rejection_reason) <= 500
  ),
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  city_id text not null references public.cities(id),
  district text not null check (char_length(trim(district)) between 2 and 60),
  type text not null check (type in ('campaign', 'event', 'job')),
  title text not null check (char_length(trim(title)) between 3 and 80),
  description text not null check (char_length(trim(description)) between 10 and 2000),
  image_url text,
  status text not null default 'active' check (status in ('active', 'closed', 'removed')),
  starts_at timestamptz not null default now(),
  expires_at timestamptz not null,
  event_start_at timestamptz,
  meta jsonb not null default '{}'::jsonb,
  view_count int not null default 0 check (view_count >= 0),
  whatsapp_click_count int not null default 0 check (whatsapp_click_count >= 0),
  call_click_count int not null default 0 check (call_click_count >= 0),
  directions_click_count int not null default 0 check (directions_click_count >= 0),
  share_count int not null default 0 check (share_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint posts_expires_after_starts check (expires_at > starts_at),
  constraint posts_event_requires_start check (type <> 'event' or event_start_at is not null),
  constraint posts_event_expires_after_start check (
    type <> 'event'
    or expires_at >= event_start_at
  ),
  constraint posts_campaign_max_14_days check (
    type <> 'campaign'
    or expires_at <= starts_at + interval '14 days'
  ),
  constraint posts_job_max_30_days check (
    type <> 'job'
    or expires_at <= starts_at + interval '30 days'
  )
);

create table if not exists public.saved_posts (
  user_id uuid not null references public.profiles(id) on delete cascade,
  post_id uuid not null references public.posts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  reporter_user_id uuid references public.profiles(id) on delete set null,
  reason text not null check (
    reason in ('yaniltici', 'uygunsuz', 'dolandiricilik', 'ayrimcilik', 'diger')
  ),
  note text not null default '' check (char_length(note) <= 500),
  status text not null default 'open' check (status in ('open', 'resolved', 'dismissed')),
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- 2. İNDEKSLER
-- ----------------------------------------------------------------------------

create index if not exists idx_posts_city_type_expires
  on public.posts (city_id, type, expires_at);

create index if not exists idx_posts_city_district_type
  on public.posts (city_id, district, type, expires_at);

create index if not exists idx_posts_city_event_start
  on public.posts (city_id, event_start_at)
  where type = 'event';

create index if not exists idx_posts_business_id
  on public.posts (business_id);

create index if not exists idx_businesses_verification_status
  on public.businesses (verification_status);

create index if not exists idx_businesses_city_id
  on public.businesses (city_id);

create index if not exists idx_reports_status_created
  on public.reports (status, created_at desc);

-- ----------------------------------------------------------------------------
-- 3. YARDIMCI FONKSİYONLAR VE TRİGGER'LAR
-- ----------------------------------------------------------------------------

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and role = 'admin'
  );
$$;

create or replace function public.is_privileged_actor()
returns boolean
language sql
stable
set search_path = public, pg_temp
as $$
  select (
    current_user in ('postgres', 'supabase_admin', 'service_role')
    and auth.uid() is null
  )
  or public.is_admin();
$$;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.profiles (id, email, full_name)
  values (
    new.id,
    new.email,
    coalesce(
      new.raw_user_meta_data ->> 'full_name',
      new.raw_user_meta_data ->> 'name'
    )
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists trg_businesses_updated_at on public.businesses;
create trigger trg_businesses_updated_at
  before update on public.businesses
  for each row execute function public.set_updated_at();

drop trigger if exists trg_posts_updated_at on public.posts;
create trigger trg_posts_updated_at
  before update on public.posts
  for each row execute function public.set_updated_at();

-- Profil güvenlik trigger'ı: admin dışında role/id/email değiştirilemez.
create or replace function public.guard_profiles_update()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if not public.is_privileged_actor() then
    if new.role is distinct from old.role then
      raise exception 'Rol değiştirme yetkiniz yok';
    end if;
    if new.id is distinct from old.id then
      raise exception 'Kullanıcı kimliği değiştirilemez';
    end if;
    if new.email is distinct from old.email then
      raise exception 'E-posta bu alandan değiştirilemez';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_guard_profiles_update on public.profiles;
create trigger trg_guard_profiles_update
  before update on public.profiles
  for each row execute function public.guard_profiles_update();

-- İşletme güvenlik trigger'ı: kendi kendini onaylama engeli & reddedilen başvuruyu yeniden gönderme.
create or replace function public.guard_businesses_mutation()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if tg_op = 'INSERT' then
    if not public.is_privileged_actor() then
      if auth.uid() is null then
        raise exception 'Giriş yapmanız gerekiyor';
      end if;
      if new.owner_user_id is null then
        new.owner_user_id := auth.uid();
      elsif new.owner_user_id <> auth.uid() then
        raise exception 'Başka bir kullanıcı adına kurumsal başvuru yapılamaz';
      end if;
      if new.verification_status <> 'pending' then
        raise exception 'Kurumsal başvuru yalnızca pending durumunda oluşturulabilir';
      end if;
      if new.approved_at is not null or new.rejection_reason is not null then
        raise exception 'Onay alanları yalnızca yönetici tarafından düzenlenebilir';
      end if;
    else
      if new.verification_status = 'approved' and new.approved_at is null then
        new.approved_at := now();
      end if;
    end if;
  elsif tg_op = 'UPDATE' then
    if not public.is_privileged_actor() then
      if new.owner_user_id is distinct from old.owner_user_id then
        raise exception 'İşletme sahibi değiştirilemez';
      end if;
      if new.approved_at is distinct from old.approved_at then
        raise exception 'Onay tarihi değiştirilemez';
      end if;
      if new.rejection_reason is distinct from old.rejection_reason then
        raise exception 'Ret nedeni değiştirilemez';
      end if;

      if old.verification_status = 'rejected' then
        if new.verification_status = 'approved' then
          raise exception 'İşletme kendini onaylayamaz';
        end if;
        -- Reddedilen başvuru sahibi tarafından güncellendiğinde otomatik yeniden incelemeye alınır.
        new.verification_status := 'pending';
        new.rejection_reason := null;
      else
        if new.verification_status is distinct from old.verification_status then
          raise exception 'Onay durumu değiştirilemez';
        end if;
      end if;
    else
      if new.verification_status = 'approved' and old.verification_status <> 'approved' then
        new.approved_at := coalesce(new.approved_at, now());
        new.rejection_reason := null;
      elsif new.verification_status = 'rejected' then
        if new.rejection_reason is null or char_length(trim(new.rejection_reason)) = 0 then
          raise exception 'Ret nedeni zorunludur';
        end if;
      end if;
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_guard_businesses_mutation on public.businesses;
create trigger trg_guard_businesses_mutation
  before insert or update on public.businesses
  for each row execute function public.guard_businesses_mutation();

-- İlan güvenlik ve iş kuralı trigger'ı.
create or replace function public.guard_posts_mutation()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_business public.businesses%rowtype;
  v_active_count int;
begin
  select *
  into v_business
  from public.businesses
  where id = new.business_id;

  if not found then
    raise exception 'Geçersiz işletme';
  end if;

  -- Etkinlik bitiş varsayılanı ve 90 gün kuralı.
  if new.type = 'event' then
    if new.event_start_at is null then
      raise exception 'Etkinlik başlangıç tarihi zorunludur';
    end if;
    if new.expires_at is null then
      new.expires_at := new.event_start_at + interval '6 hours';
    end if;
    if (tg_op = 'INSERT' or new.event_start_at is distinct from old.event_start_at)
       and new.event_start_at > now() + interval '90 days' then
      raise exception 'Etkinlik tarihi en fazla 90 gün sonrası olabilir';
    end if;
  end if;

  if not public.is_privileged_actor() then
    if tg_op = 'INSERT' then
      if v_business.owner_user_id is distinct from auth.uid()
         or v_business.verification_status <> 'approved' then
        raise exception 'Yalnızca onaylı kurumsal hesap sahibi ilan yayınlayabilir';
      end if;
      if new.status <> 'active' then
        raise exception 'Yeni ilan yalnızca active durumunda olabilir';
      end if;
      if new.view_count <> 0
         or new.whatsapp_click_count <> 0
         or new.call_click_count <> 0
         or new.directions_click_count <> 0
         or new.share_count <> 0 then
        raise exception 'Sayaç alanları doğrudan değiştirilemez';
      end if;
      new.city_id := v_business.city_id;
    elsif tg_op = 'UPDATE' then
      if old.status = 'removed' then
        raise exception 'Moderasyonla kaldırılan ilan düzenlenemez';
      end if;
      if new.business_id is distinct from old.business_id
         or new.city_id is distinct from old.city_id then
        raise exception 'İlanın işletmesi veya şehri değiştirilemez';
      end if;
      if new.status = 'removed' then
        raise exception 'İşletme sahibi ilanı removed durumuna alamaz';
      end if;
      if new.view_count is distinct from old.view_count
         or new.whatsapp_click_count is distinct from old.whatsapp_click_count
         or new.call_click_count is distinct from old.call_click_count
         or new.directions_click_count is distinct from old.directions_click_count
         or new.share_count is distinct from old.share_count then
        raise exception 'Sayaç alanları doğrudan değiştirilemez';
      end if;
    end if;

    -- Bir işletmenin aynı anda en fazla 5 aktif ilanı olabilir (admin muaf).
    if new.status = 'active' and new.expires_at > now() then
      select count(*)
      into v_active_count
      from public.posts
      where business_id = new.business_id
        and status = 'active'
        and expires_at > now()
        and id <> coalesce(new.id, '00000000-0000-0000-0000-000000000000'::uuid);

      if v_active_count >= 5 then
        raise exception 'Aynı anda en fazla 5 aktif ilan yayınlanabilir';
      end if;
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_guard_posts_mutation on public.posts;
create trigger trg_guard_posts_mutation
  before insert or update on public.posts
  for each row execute function public.guard_posts_mutation();

-- ----------------------------------------------------------------------------
-- 4. VIEW'LAR (security_invoker = true ile RLS'e saygılı)
-- ----------------------------------------------------------------------------

create or replace view public.feed_posts
with (security_invoker = true) as
select
  p.id,
  p.business_id,
  p.city_id,
  c.name as city_name,
  p.district,
  p.type,
  p.title,
  p.description,
  p.image_url,
  p.status,
  p.starts_at,
  p.expires_at,
  p.event_start_at,
  p.meta,
  p.view_count,
  p.whatsapp_click_count,
  p.call_click_count,
  p.directions_click_count,
  p.share_count,
  p.created_at,
  p.updated_at,
  b.name as business_name,
  b.logo_url as business_logo_url,
  b.category as business_category,
  b.district as business_district,
  b.phone as business_phone,
  b.whatsapp_phone as business_whatsapp_phone,
  b.maps_url as business_maps_url,
  b.instagram_handle as business_instagram_handle,
  b.address as business_address
from public.posts p
join public.businesses b on b.id = p.business_id
join public.cities c on c.id = p.city_id
where p.status = 'active'
  and p.starts_at <= now()
  and p.expires_at > now()
  and b.verification_status = 'approved';

create or replace view public.admin_reports_view
with (security_invoker = true) as
select
  r.id,
  r.post_id,
  r.reporter_user_id,
  r.reason,
  r.note,
  r.status,
  r.created_at,
  p.title as post_title,
  p.type as post_type,
  p.status as post_status,
  p.image_url as post_image_url,
  p.description as post_description,
  b.id as business_id,
  b.name as business_name
from public.reports r
join public.posts p on p.id = r.post_id
join public.businesses b on b.id = p.business_id;

-- ----------------------------------------------------------------------------
-- 5. ROW LEVEL SECURITY (RLS)
-- ----------------------------------------------------------------------------

alter table public.cities enable row level security;
alter table public.profiles enable row level security;
alter table public.businesses enable row level security;
alter table public.posts enable row level security;
alter table public.saved_posts enable row level security;
alter table public.reports enable row level security;

-- cities
drop policy if exists "cities_public_read" on public.cities;
create policy "cities_public_read" on public.cities
  for select to anon, authenticated
  using (true);

drop policy if exists "cities_admin_all" on public.cities;
create policy "cities_admin_all" on public.cities
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- profiles
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

drop policy if exists "profiles_admin_delete" on public.profiles;
create policy "profiles_admin_delete" on public.profiles
  for delete to authenticated
  using (public.is_admin());

-- businesses
drop policy if exists "businesses_public_read_approved" on public.businesses;
create policy "businesses_public_read_approved" on public.businesses
  for select to anon, authenticated
  using (verification_status = 'approved');

drop policy if exists "businesses_owner_read_own" on public.businesses;
create policy "businesses_owner_read_own" on public.businesses
  for select to authenticated
  using (owner_user_id = auth.uid() or public.is_admin());

drop policy if exists "businesses_owner_insert" on public.businesses;
create policy "businesses_owner_insert" on public.businesses
  for insert to authenticated
  with check (owner_user_id = auth.uid() or public.is_admin());

drop policy if exists "businesses_owner_update" on public.businesses;
create policy "businesses_owner_update" on public.businesses
  for update to authenticated
  using (owner_user_id = auth.uid() or public.is_admin())
  with check (owner_user_id = auth.uid() or public.is_admin());

drop policy if exists "businesses_admin_delete" on public.businesses;
create policy "businesses_admin_delete" on public.businesses
  for delete to authenticated
  using (public.is_admin());

-- posts
drop policy if exists "posts_public_read_active" on public.posts;
create policy "posts_public_read_active" on public.posts
  for select to anon, authenticated
  using (
    status = 'active'
    and starts_at <= now()
    and expires_at > now()
    and exists (
      select 1
      from public.businesses b
      where b.id = posts.business_id
        and b.verification_status = 'approved'
    )
  );

drop policy if exists "posts_owner_read_all_own" on public.posts;
create policy "posts_owner_read_all_own" on public.posts
  for select to authenticated
  using (
    public.is_admin()
    or exists (
      select 1
      from public.businesses b
      where b.id = posts.business_id
        and b.owner_user_id = auth.uid()
    )
  );

drop policy if exists "posts_owner_insert" on public.posts;
create policy "posts_owner_insert" on public.posts
  for insert to authenticated
  with check (
    public.is_admin()
    or exists (
      select 1
      from public.businesses b
      where b.id = posts.business_id
        and b.owner_user_id = auth.uid()
        and b.verification_status = 'approved'
    )
  );

drop policy if exists "posts_owner_update" on public.posts;
create policy "posts_owner_update" on public.posts
  for update to authenticated
  using (
    public.is_admin()
    or exists (
      select 1
      from public.businesses b
      where b.id = posts.business_id
        and b.owner_user_id = auth.uid()
    )
  )
  with check (
    public.is_admin()
    or exists (
      select 1
      from public.businesses b
      where b.id = posts.business_id
        and b.owner_user_id = auth.uid()
    )
  );

drop policy if exists "posts_admin_delete" on public.posts;
create policy "posts_admin_delete" on public.posts
  for delete to authenticated
  using (public.is_admin());

-- saved_posts
drop policy if exists "saved_posts_owner_all" on public.saved_posts;
create policy "saved_posts_owner_all" on public.saved_posts
  for all to authenticated
  using (user_id = auth.uid() or public.is_admin())
  with check (user_id = auth.uid() or public.is_admin());

-- reports (yalnızca admin doğrudan erişebilir; şikayet ekleme report_post RPC'si iledir)
drop policy if exists "reports_admin_all" on public.reports;
create policy "reports_admin_all" on public.reports
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ----------------------------------------------------------------------------
-- 6. RPC FONKSİYONLARI (SECURITY DEFINER)
-- ----------------------------------------------------------------------------

create or replace function public.increment_post_view(p_post_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.posts p
  set view_count = p.view_count + 1
  from public.businesses b
  where p.id = p_post_id
    and b.id = p.business_id
    and p.status = 'active'
    and p.starts_at <= now()
    and p.expires_at > now()
    and b.verification_status = 'approved';
end;
$$;

create or replace function public.increment_post_action(p_post_id uuid, p_action text)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if p_action not in ('whatsapp', 'call', 'directions', 'share') then
    raise exception 'Geçersiz aksiyon türü: %', p_action;
  end if;

  update public.posts p
  set
    whatsapp_click_count = p.whatsapp_click_count + case when p_action = 'whatsapp' then 1 else 0 end,
    call_click_count = p.call_click_count + case when p_action = 'call' then 1 else 0 end,
    directions_click_count = p.directions_click_count + case when p_action = 'directions' then 1 else 0 end,
    share_count = p.share_count + case when p_action = 'share' then 1 else 0 end
  from public.businesses b
  where p.id = p_post_id
    and b.id = p.business_id
    and p.status = 'active'
    and p.starts_at <= now()
    and p.expires_at > now()
    and b.verification_status = 'approved';
end;
$$;

create or replace function public.report_post(
  p_post_id uuid,
  p_reason text,
  p_note text default ''
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_report_id uuid;
begin
  if p_reason not in ('yaniltici', 'uygunsuz', 'dolandiricilik', 'ayrimcilik', 'diger') then
    raise exception 'Geçersiz şikayet nedeni';
  end if;

  if not exists (
    select 1
    from public.posts p
    join public.businesses b on b.id = p.business_id
    where p.id = p_post_id
      and p.status = 'active'
      and p.starts_at <= now()
      and p.expires_at > now()
      and b.verification_status = 'approved'
  ) then
    raise exception 'İlan bulunamadı veya artık yayında değil';
  end if;

  insert into public.reports (post_id, reporter_user_id, reason, note)
  values (p_post_id, auth.uid(), p_reason, left(coalesce(trim(p_note), ''), 500))
  returning id into v_report_id;

  return v_report_id;
end;
$$;

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Hesap silmek için giriş yapmanız gerekiyor';
  end if;

  -- Kullanıcının sahip olduğu kurumsal hesap ve bağlı ilanları silinir.
  delete from public.businesses where owner_user_id = v_uid;

  -- auth.users silinince profiles ve saved_posts cascade ile temizlenir.
  delete from auth.users where id = v_uid;
end;
$$;

create or replace function public.admin_review_business(
  p_business_id uuid,
  p_approve boolean,
  p_rejection_reason text default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_admin() then
    raise exception 'Bu işlem için yönetici yetkisi gerekiyor';
  end if;

  if p_approve then
    update public.businesses
    set verification_status = 'approved',
        approved_at = now(),
        rejection_reason = null
    where id = p_business_id;
  else
    if p_rejection_reason is null or char_length(trim(p_rejection_reason)) = 0 then
      raise exception 'Ret nedeni zorunludur';
    end if;
    update public.businesses
    set verification_status = 'rejected',
        rejection_reason = trim(p_rejection_reason)
    where id = p_business_id;
  end if;
end;
$$;

create or replace function public.admin_resolve_report(
  p_report_id uuid,
  p_remove_post boolean
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_post_id uuid;
begin
  if not public.is_admin() then
    raise exception 'Bu işlem için yönetici yetkisi gerekiyor';
  end if;

  select post_id
  into v_post_id
  from public.reports
  where id = p_report_id;

  if not found then
    raise exception 'Şikayet kaydı bulunamadı';
  end if;

  if p_remove_post then
    update public.posts
    set status = 'removed'
    where id = v_post_id;

    update public.reports
    set status = 'resolved'
    where post_id = v_post_id
      and status = 'open';
  else
    update public.reports
    set status = 'dismissed'
    where id = p_report_id;
  end if;
end;
$$;

-- ----------------------------------------------------------------------------
-- 7. YETKİLER (GRANTS)
-- ----------------------------------------------------------------------------

grant usage on schema public to anon, authenticated;

grant select on public.cities to anon, authenticated;
grant select, update on public.profiles to authenticated;
grant select on public.businesses to anon;
grant select, insert, update, delete on public.businesses to authenticated;
grant select on public.posts to anon;
grant select, insert, update, delete on public.posts to authenticated;
grant select, insert, delete on public.saved_posts to authenticated;
grant select, update, delete on public.reports to authenticated;

grant select on public.feed_posts to anon, authenticated;
grant select on public.admin_reports_view to authenticated;

revoke all on function public.increment_post_view(uuid) from public;
grant execute on function public.increment_post_view(uuid) to anon, authenticated;

revoke all on function public.increment_post_action(uuid, text) from public;
grant execute on function public.increment_post_action(uuid, text) to anon, authenticated;

revoke all on function public.report_post(uuid, text, text) from public;
grant execute on function public.report_post(uuid, text, text) to anon, authenticated;

revoke all on function public.delete_my_account() from public;
grant execute on function public.delete_my_account() to authenticated;

revoke all on function public.admin_review_business(uuid, boolean, text) from public;
grant execute on function public.admin_review_business(uuid, boolean, text) to authenticated;

revoke all on function public.admin_resolve_report(uuid, boolean) from public;
grant execute on function public.admin_resolve_report(uuid, boolean) to authenticated;

-- ----------------------------------------------------------------------------
-- 8. SUPABASE STORAGE BUCKET VE POLİTİKALARI
-- ----------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  (
    'business-logos',
    'business-logos',
    true,
    1048576,
    array['image/jpeg', 'image/webp', 'image/png']
  ),
  (
    'post-images',
    'post-images',
    true,
    1048576,
    array['image/jpeg', 'image/webp', 'image/png']
  )
on conflict (id) do update
set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "locale_storage_public_read" on storage.objects;
create policy "locale_storage_public_read" on storage.objects
  for select to anon, authenticated
  using (bucket_id in ('business-logos', 'post-images'));

drop policy if exists "locale_storage_user_upload" on storage.objects;
create policy "locale_storage_user_upload" on storage.objects
  for insert to authenticated
  with check (
    bucket_id in ('business-logos', 'post-images')
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.is_admin()
    )
  );

drop policy if exists "locale_storage_user_update" on storage.objects;
create policy "locale_storage_user_update" on storage.objects
  for update to authenticated
  using (
    bucket_id in ('business-logos', 'post-images')
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.is_admin()
    )
  )
  with check (
    bucket_id in ('business-logos', 'post-images')
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.is_admin()
    )
  );

drop policy if exists "locale_storage_user_delete" on storage.objects;
create policy "locale_storage_user_delete" on storage.objects
  for delete to authenticated
  using (
    bucket_id in ('business-logos', 'post-images')
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.is_admin()
    )
  );
