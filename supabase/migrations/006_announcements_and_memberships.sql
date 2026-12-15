-- ============================================================================
-- Locale — Duyurular Modülü, Kayıtlı Topluluklar & Onaylı/Açık Üyelik Sistemi
-- Migration: 006_announcements_and_memberships.sql
-- ============================================================================

-- 1. İşletme / Topluluk kategorilerine 'topluluk' ekle + katılım kuralı kolonu
do $$
declare
  v_constraint text;
begin
  for v_constraint in
    select conname
    from pg_constraint
    where conrelid = 'public.businesses'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%category%'
      and pg_get_constraintdef(oid) ilike '%universite_kulubu%'
  loop
    execute format('alter table public.businesses drop constraint %I', v_constraint);
  end loop;
end $$;

alter table public.businesses
  drop constraint if exists businesses_category_check;

alter table public.businesses
  add constraint businesses_category_check check (
    category in (
      'kafe',
      'restoran',
      'magaza',
      'etkinlik_mekani',
      'spor_salonu',
      'topluluk',
      'kurum',
      'universite_kulubu',
      'stk',
      'diger'
    )
  );

-- Katılım modu: 'open' = herkes onaysız katılabilir, 'approval' = yönetici onayı gerekir
alter table public.businesses
  add column if not exists membership_mode text not null default 'open';

alter table public.businesses
  drop constraint if exists businesses_membership_mode_check;

alter table public.businesses
  add constraint businesses_membership_mode_check check (
    membership_mode in ('open', 'approval')
  );

-- 2. posts.type alanına 'announcement' (Duyuru) ekle + hedef kitle (audience) kolonu
do $$
declare
  v_constraint text;
begin
  for v_constraint in
    select conname
    from pg_constraint
    where conrelid = 'public.posts'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%campaign%'
      and pg_get_constraintdef(oid) ilike '%event%'
      and pg_get_constraintdef(oid) ilike '%job%'
  loop
    execute format('alter table public.posts drop constraint %I', v_constraint);
  end loop;
end $$;

alter table public.posts
  drop constraint if exists posts_type_check;

alter table public.posts
  add constraint posts_type_check check (
    type in ('campaign', 'event', 'job', 'announcement')
  );

alter table public.posts
  drop constraint if exists posts_announcement_max_30_days;

alter table public.posts
  add constraint posts_announcement_max_30_days check (
    type <> 'announcement'
    or expires_at <= starts_at + interval '30 days'
  );

alter table public.posts
  add column if not exists audience text not null default 'public';

alter table public.posts
  drop constraint if exists posts_audience_check;

alter table public.posts
  add constraint posts_audience_check check (
    audience in ('public', 'members')
  );

create index if not exists idx_posts_city_type_audience
  on public.posts (city_id, type, audience, expires_at);

-- 3. Topluluk / Kurum Üyelikleri Tablosu
create table if not exists public.community_memberships (
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'active' check (status in ('active', 'pending', 'removed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (business_id, user_id)
);

create index if not exists idx_community_memberships_business_status
  on public.community_memberships (business_id, status);

create index if not exists idx_community_memberships_user_status
  on public.community_memberships (user_id, status);

drop trigger if exists trg_community_memberships_updated_at on public.community_memberships;
create trigger trg_community_memberships_updated_at
  before update on public.community_memberships
  for each row execute function public.set_updated_at();

alter table public.community_memberships enable row level security;

drop policy if exists "community_memberships_select_own_or_owner" on public.community_memberships;
create policy "community_memberships_select_own_or_owner" on public.community_memberships
  for select to authenticated
  using (
    user_id = auth.uid()
    or public.is_admin()
    or exists (
      select 1
      from public.businesses b
      where b.id = community_memberships.business_id
        and b.owner_user_id = auth.uid()
    )
  );

-- 4. Üyelere özel içerik görünürlük yardımcısı (RLS için recursion-free)
create or replace function public.can_view_members_post(p_business_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select auth.uid() is not null and (
    public.is_admin()
    or exists (
      select 1
      from public.businesses b
      where b.id = p_business_id
        and b.owner_user_id = auth.uid()
    )
    or exists (
      select 1
      from public.community_memberships m
      where m.business_id = p_business_id
        and m.user_id = auth.uid()
        and m.status = 'active'
    )
  );
$$;

-- 5. Topluluğa katıl / talep gönder / ayrıl / onayla / reddet / çıkar RPC'leri
create or replace function public.join_community(p_business_id uuid)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_business public.businesses%rowtype;
  v_existing_status text;
  v_target_status text;
begin
  if v_uid is null then
    raise exception 'Topluluğa katılmak için giriş yapmanız gerekiyor';
  end if;

  select *
  into v_business
  from public.businesses
  where id = p_business_id;

  if not found or v_business.verification_status <> 'approved' then
    raise exception 'Bu kurum/topluluk bulunamadı veya henüz onaylanmadı';
  end if;

  select status
  into v_existing_status
  from public.community_memberships
  where business_id = p_business_id
    and user_id = v_uid;

  if v_existing_status = 'removed' then
    raise exception 'Bu topluluğa yeniden katılım yönetici tarafından kısıtlanmıştır';
  end if;

  if v_existing_status = 'active' then
    return 'active';
  end if;

  -- İşletme sahibi kendi topluluğunda otomatik aktiftir; diğerleri membership_mode kuralına uyar.
  if v_business.owner_user_id = v_uid or v_business.membership_mode = 'open' then
    v_target_status := 'active';
  else
    v_target_status := 'pending';
  end if;

  insert into public.community_memberships (business_id, user_id, status)
  values (p_business_id, v_uid, v_target_status)
  on conflict (business_id, user_id) do update
    set status = v_target_status,
        updated_at = now()
    where public.community_memberships.status <> 'removed';

  return v_target_status;
end;
$$;

create or replace function public.leave_community(p_business_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Giriş yapmanız gerekiyor';
  end if;

  delete from public.community_memberships
  where business_id = p_business_id
    and user_id = v_uid
    and status <> 'removed';
end;
$$;

create or replace function public.approve_community_member(
  p_business_id uuid,
  p_user_id uuid
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_is_owner boolean;
begin
  if v_uid is null then
    raise exception 'Giriş yapmanız gerekiyor';
  end if;

  select exists (
    select 1
    from public.businesses b
    where b.id = p_business_id
      and b.owner_user_id = v_uid
  ) into v_is_owner;

  if not (v_is_owner or public.is_admin()) then
    raise exception 'Katılım talebini onaylama yetkiniz yok';
  end if;

  update public.community_memberships
  set status = 'active',
      updated_at = now()
  where business_id = p_business_id
    and user_id = p_user_id;
end;
$$;

create or replace function public.reject_community_request(
  p_business_id uuid,
  p_user_id uuid
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_is_owner boolean;
begin
  if v_uid is null then
    raise exception 'Giriş yapmanız gerekiyor';
  end if;

  select exists (
    select 1
    from public.businesses b
    where b.id = p_business_id
      and b.owner_user_id = v_uid
  ) into v_is_owner;

  if not (v_is_owner or public.is_admin()) then
    raise exception 'Katılım talebini reddetme yetkiniz yok';
  end if;

  delete from public.community_memberships
  where business_id = p_business_id
    and user_id = p_user_id
    and status = 'pending';
end;
$$;

create or replace function public.remove_community_member(
  p_business_id uuid,
  p_user_id uuid
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_is_owner boolean;
begin
  if v_uid is null then
    raise exception 'Giriş yapmanız gerekiyor';
  end if;

  select exists (
    select 1
    from public.businesses b
    where b.id = p_business_id
      and b.owner_user_id = v_uid
  ) into v_is_owner;

  if not (v_is_owner or public.is_admin()) then
    raise exception 'Üye çıkarma yetkiniz yok';
  end if;

  update public.community_memberships
  set status = 'removed',
      updated_at = now()
  where business_id = p_business_id
    and user_id = p_user_id;
end;
$$;

create or replace function public.update_business_membership_mode(
  p_business_id uuid,
  p_mode text
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_is_owner boolean;
begin
  if v_uid is null then
    raise exception 'Giriş yapmanız gerekiyor';
  end if;

  if p_mode not in ('open', 'approval') then
    raise exception 'Geçersiz katılım modu';
  end if;

  select exists (
    select 1
    from public.businesses b
    where b.id = p_business_id
      and b.owner_user_id = v_uid
  ) into v_is_owner;

  if not (v_is_owner or public.is_admin()) then
    raise exception 'Katılım ayarını değiştirme yetkiniz yok';
  end if;

  update public.businesses
  set membership_mode = p_mode,
      updated_at = now()
  where id = p_business_id;
end;
$$;

create or replace function public.get_business_member_count(p_business_id uuid)
returns int
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select count(*)::int
  from public.community_memberships m
  join public.businesses b on b.id = m.business_id
  where m.business_id = p_business_id
    and m.status = 'active'
    and b.verification_status = 'approved';
$$;

create or replace function public.get_business_member_counts(p_city_id text)
returns table (
  business_id uuid,
  member_count int
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select
    m.business_id,
    count(*)::int as member_count
  from public.community_memberships m
  join public.businesses b on b.id = m.business_id
  where b.city_id = p_city_id
    and b.verification_status = 'approved'
    and m.status = 'active'
  group by m.business_id;
$$;

create or replace function public.get_business_members_only_post_count(p_business_id uuid)
returns int
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select count(*)::int
  from public.posts p
  join public.businesses b on b.id = p.business_id
  where p.business_id = p_business_id
    and p.status = 'active'
    and p.starts_at <= now()
    and p.expires_at > now()
    and p.audience = 'members'
    and b.verification_status = 'approved';
$$;

create or replace function public.get_my_business_members(p_business_id uuid)
returns table (
  user_id uuid,
  full_name text,
  email text,
  status text,
  joined_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_is_owner boolean;
begin
  if v_uid is null then
    raise exception 'Giriş yapmanız gerekiyor';
  end if;

  select exists (
    select 1
    from public.businesses b
    where b.id = p_business_id
      and b.owner_user_id = v_uid
  ) into v_is_owner;

  if not (v_is_owner or public.is_admin()) then
    raise exception 'Üye listesini görüntüleme yetkiniz yok';
  end if;

  return query
  select
    m.user_id,
    coalesce(nullif(trim(pr.full_name), ''), 'Locale Üyesi') as full_name,
    pr.email,
    m.status,
    m.created_at as joined_at
  from public.community_memberships m
  left join public.profiles pr on pr.id = m.user_id
  where m.business_id = p_business_id
    and m.status in ('pending', 'active')
  order by
    case when m.status = 'pending' then 0 else 1 end,
    m.created_at desc;
end;
$$;

grant execute on function public.join_community(uuid) to authenticated;
grant execute on function public.leave_community(uuid) to authenticated;
grant execute on function public.approve_community_member(uuid, uuid) to authenticated;
grant execute on function public.reject_community_request(uuid, uuid) to authenticated;
grant execute on function public.remove_community_member(uuid, uuid) to authenticated;
grant execute on function public.update_business_membership_mode(uuid, text) to authenticated;
grant execute on function public.get_business_member_count(uuid) to anon, authenticated;
grant execute on function public.get_business_member_counts(text) to anon, authenticated;
grant execute on function public.get_business_members_only_post_count(uuid) to anon, authenticated;
grant execute on function public.get_my_business_members(uuid) to authenticated;

-- 6. posts RLS güncellemesi (audience = 'members' yalnızca onaylı üyelere, sahibe ve admin'e açık)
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
    and (
      audience = 'public'
      or public.can_view_members_post(posts.business_id)
    )
  );

-- 7. public.feed_posts view güncellemesi (p.audience kolonu sona eklenir)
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
  b.address as business_address,
  p.audience
from public.posts p
join public.businesses b on b.id = p.business_id
join public.cities c on c.id = p.city_id
where p.status = 'active'
  and p.starts_at <= now()
  and p.expires_at > now()
  and b.verification_status = 'approved';
