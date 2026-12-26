-- ============================================================================
-- Locale — Etkinlik "Katılıyorum" (RSVP) & Sadece Üyelere Görünür Sohbet Grubu Linki
-- Migration: 008_event_rsvp_and_community_chat_link.sql
-- ============================================================================

-- 1. Etkinlik Katılım (RSVP) Tablosu
create table if not exists public.event_rsvps (
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create index if not exists idx_event_rsvps_post_id
  on public.event_rsvps (post_id);

create index if not exists idx_event_rsvps_user_id
  on public.event_rsvps (user_id);

alter table public.event_rsvps enable row level security;

drop policy if exists "event_rsvps_select_own_or_owner" on public.event_rsvps;
create policy "event_rsvps_select_own_or_owner" on public.event_rsvps
  for select to authenticated
  using (
    user_id = auth.uid()
    or public.is_admin()
    or exists (
      select 1
      from public.posts p
      join public.businesses b on b.id = p.business_id
      where p.id = event_rsvps.post_id
        and b.owner_user_id = auth.uid()
    )
  );

-- 2. RSVP RPC'leri
create or replace function public.toggle_event_rsvp(p_post_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_post public.posts%rowtype;
  v_biz_status text;
  v_existed boolean;
  v_count int;
begin
  if v_uid is null then
    raise exception 'Katılım bildirmek için giriş yapmanız gerekiyor';
  end if;

  select p.*
  into v_post
  from public.posts p
  where p.id = p_post_id;

  if not found or v_post.type <> 'event' or v_post.status <> 'active' or v_post.expires_at <= now() then
    raise exception 'Bu etkinlik bulunamadı veya artık aktif değil';
  end if;

  select verification_status into v_biz_status
  from public.businesses
  where id = v_post.business_id;

  if v_biz_status <> 'approved' then
    raise exception 'Bu etkinlik henüz onaylanmamış bir topluluğa ait';
  end if;

  if v_post.audience = 'members' and not public.can_view_members_post(v_post.business_id) then
    raise exception 'Bu etkinlik yalnızca topluluk üyelerine açıktır';
  end if;

  select exists (
    select 1
    from public.event_rsvps r
    where r.post_id = p_post_id
      and r.user_id = v_uid
  ) into v_existed;

  if v_existed then
    delete from public.event_rsvps
    where post_id = p_post_id
      and user_id = v_uid;
  else
    insert into public.event_rsvps (post_id, user_id)
    values (p_post_id, v_uid)
    on conflict (post_id, user_id) do nothing;
  end if;

  select count(*)::int into v_count
  from public.event_rsvps
  where post_id = p_post_id;

  return jsonb_build_object(
    'going', not v_existed,
    'count', v_count
  );
end;
$$;

create or replace function public.get_event_rsvp_summary(p_post_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_count int;
  v_going boolean := false;
begin
  select count(*)::int into v_count
  from public.event_rsvps r
  where r.post_id = p_post_id;

  if v_uid is not null then
    select exists (
      select 1
      from public.event_rsvps r
      where r.post_id = p_post_id
        and r.user_id = v_uid
    ) into v_going;
  end if;

  return jsonb_build_object(
    'going', v_going,
    'count', coalesce(v_count, 0)
  );
end;
$$;

create or replace function public.get_business_event_rsvp_counts(p_business_id uuid)
returns table (
  post_id uuid,
  rsvp_count int
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select
    r.post_id,
    count(*)::int as rsvp_count
  from public.event_rsvps r
  join public.posts p on p.id = r.post_id
  where p.business_id = p_business_id
    and p.type = 'event'
  group by r.post_id;
$$;

create or replace function public.get_event_attendees(p_post_id uuid)
returns table (
  user_id uuid,
  full_name text,
  email text,
  rsvp_at timestamptz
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
    from public.posts p
    join public.businesses b on b.id = p.business_id
    where p.id = p_post_id
      and b.owner_user_id = v_uid
  ) into v_is_owner;

  if not (v_is_owner or public.is_admin()) then
    raise exception 'Katılımcı listesini görüntüleme yetkiniz yok';
  end if;

  return query
  select
    r.user_id,
    coalesce(nullif(trim(pr.full_name), ''), 'Locale Üyesi') as full_name,
    pr.email,
    r.created_at as rsvp_at
  from public.event_rsvps r
  left join public.profiles pr on pr.id = r.user_id
  where r.post_id = p_post_id
  order by r.created_at desc;
end;
$$;

grant execute on function public.toggle_event_rsvp(uuid) to authenticated;
grant execute on function public.get_event_rsvp_summary(uuid) to anon, authenticated;
grant execute on function public.get_business_event_rsvp_counts(uuid) to anon, authenticated;
grant execute on function public.get_event_attendees(uuid) to authenticated;

-- 3. Sadece Üyelere Görünür Sohbet Grubu Linki (WhatsApp / Telegram / Discord)
create table if not exists public.community_private_links (
  business_id uuid primary key references public.businesses(id) on delete cascade,
  chat_group_url text,
  chat_group_label text,
  updated_at timestamptz not null default now(),
  constraint community_private_links_url_check check (
    chat_group_url is null
    or chat_group_url ~* '^https://(chat\.whatsapp\.com|t\.me|telegram\.me|discord\.gg|discord\.com/invite)/[A-Za-z0-9_/\-+?=&.%]+$'
  ),
  constraint community_private_links_label_check check (
    chat_group_label is null
    or char_length(chat_group_label) <= 60
  )
);

drop trigger if exists trg_community_private_links_updated_at on public.community_private_links;
create trigger trg_community_private_links_updated_at
  before update on public.community_private_links
  for each row execute function public.set_updated_at();

alter table public.community_private_links enable row level security;

-- Sadece onaylı aktif üyeler, topluluk sahibi ve admin doğrudan okuyabilir.
drop policy if exists "community_private_links_select_members" on public.community_private_links;
create policy "community_private_links_select_members" on public.community_private_links
  for select to authenticated
  using (public.can_view_members_post(business_id));

-- Üye olmayanlar yalnızca has_link=true bilgisini görür; URL ve etiket kilitli kalır.
create or replace function public.get_community_chat_link(p_business_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_row public.community_private_links%rowtype;
  v_can_view boolean;
begin
  select *
  into v_row
  from public.community_private_links
  where business_id = p_business_id;

  if not found or v_row.chat_group_url is null or trim(v_row.chat_group_url) = '' then
    return jsonb_build_object(
      'has_link', false,
      'url', null,
      'label', null
    );
  end if;

  v_can_view := public.can_view_members_post(p_business_id);

  if v_can_view then
    return jsonb_build_object(
      'has_link', true,
      'url', v_row.chat_group_url,
      'label', v_row.chat_group_label
    );
  end if;

  return jsonb_build_object(
    'has_link', true,
    'url', null,
    'label', null
  );
end;
$$;

create or replace function public.upsert_community_chat_link(
  p_business_id uuid,
  p_url text,
  p_label text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_is_owner boolean;
  v_clean_url text := nullif(trim(coalesce(p_url, '')), '');
  v_clean_label text := nullif(trim(coalesce(p_label, '')), '');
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
    raise exception 'Sohbet grubu linkini güncelleme yetkiniz yok';
  end if;

  if v_clean_url is null then
    delete from public.community_private_links
    where business_id = p_business_id;
    return jsonb_build_object('has_link', false, 'url', null, 'label', null);
  end if;

  if v_clean_url !~* '^https://(chat\.whatsapp\.com|t\.me|telegram\.me|discord\.gg|discord\.com/invite)/[A-Za-z0-9_/\-+?=&.%]+$' then
    raise exception 'Yalnızca geçerli https://chat.whatsapp.com/, https://t.me/ veya https://discord.gg/ davet linkleri kabul edilir';
  end if;

  if v_clean_label is not null and char_length(v_clean_label) > 60 then
    v_clean_label := left(v_clean_label, 60);
  end if;

  insert into public.community_private_links (business_id, chat_group_url, chat_group_label)
  values (p_business_id, v_clean_url, v_clean_label)
  on conflict (business_id) do update
    set chat_group_url = excluded.chat_group_url,
        chat_group_label = excluded.chat_group_label,
        updated_at = now();

  return jsonb_build_object(
    'has_link', true,
    'url', v_clean_url,
    'label', v_clean_label
  );
end;
$$;

grant execute on function public.get_community_chat_link(uuid) to anon, authenticated;
grant execute on function public.upsert_community_chat_link(uuid, text, text) to authenticated;
