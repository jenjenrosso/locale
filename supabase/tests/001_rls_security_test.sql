-- ============================================================================
-- Locale — RLS ve Güvenlik Doğrulama Test Paketi
-- PostgreSQL üzerinde 001_initial_schema.sql + seed.sql sonrası çalıştırılır.
-- Herhangi bir güvenlik testi başarısız olursa EXCEPTION fırlatır.
-- ============================================================================

begin;

-- Test kullanıcıları oluştur (trigger otomatik public.profiles kaydı açar)
insert into auth.users (id, email, raw_user_meta_data)
values
  ('aaaa0000-0000-4000-8000-000000000001', 'alice@example.com', '{"full_name": "Alice Bireysel"}'),
  ('aaaa0000-0000-4000-8000-000000000002', 'bob@example.com', '{"full_name": "Bob İşletme"}'),
  ('aaaa0000-0000-4000-8000-000000000003', 'admin@example.com', '{"full_name": "Site Admin"}')
on conflict (id) do nothing;

-- Admin rolünü süper kullanıcı olarak ata
update public.profiles
set role = 'admin'
where id = 'aaaa0000-0000-4000-8000-000000000003';

-- Test için 1 onaylı işletme (Bob'a ait) ve 1 süresi dolmuş, 1 kapalı, 1 kaldırılmış ilan hazırla
insert into public.businesses (
  id, owner_user_id, city_id, district, name, category, phone, verification_status
) values (
  'bbbb0000-0000-4000-8000-000000000001',
  'aaaa0000-0000-4000-8000-000000000002',
  'canakkale',
  'Merkez',
  'Bob Kafe',
  'kafe',
  '+905559990001',
  'approved'
);

insert into public.posts (
  id, business_id, city_id, district, type, title, description, status, starts_at, expires_at
) values
  (
    'cccc0000-0000-4000-8000-000000000001',
    'bbbb0000-0000-4000-8000-000000000001',
    'canakkale', 'Merkez', 'campaign',
    'Aktif Kampanya', 'Bu aktif bir kampanya açıklamasıdır.',
    'active', now() - interval '1 day', now() + interval '5 days'
  ),
  (
    'cccc0000-0000-4000-8000-000000000002',
    'bbbb0000-0000-4000-8000-000000000001',
    'canakkale', 'Merkez', 'campaign',
    'Süresi Dolmuş Kampanya', 'Bu kampanyanın süresi dün doldu.',
    'active', now() - interval '10 days', now() - interval '1 day'
  ),
  (
    'cccc0000-0000-4000-8000-000000000003',
    'bbbb0000-0000-4000-8000-000000000001',
    'canakkale', 'Merkez', 'campaign',
    'Kapatılmış Kampanya', 'Bu kampanya işletme tarafından kapatıldı.',
    'closed', now() - interval '1 day', now() + interval '5 days'
  ),
  (
    'cccc0000-0000-4000-8000-000000000004',
    'bbbb0000-0000-4000-8000-000000000001',
    'canakkale', 'Merkez', 'campaign',
    'Kaldırılmış Kampanya', 'Bu kampanya admin tarafından kaldırıldı.',
    'removed', now() - interval '1 day', now() + interval '5 days'
  );

-- ----------------------------------------------------------------------------
-- TEST 1: ANON — süresi dolmuş, kapalı, kaldırılmış ilanları GÖREMEMELİ
-- ----------------------------------------------------------------------------
set local role anon;
select set_config('request.jwt.claim.sub', '', true);
select set_config('request.jwt.claim.role', 'anon', true);

do $$
declare
  v_hidden_count int;
  v_active_count int;
begin
  select count(*) into v_hidden_count
  from public.posts
  where id in (
    'cccc0000-0000-4000-8000-000000000002',
    'cccc0000-0000-4000-8000-000000000003',
    'cccc0000-0000-4000-8000-000000000004'
  );
  if v_hidden_count <> 0 then
    raise exception 'FAIL TEST 1a: Anon kullanıcı süresi dolmuş/kapalı/kaldırılmış ilanları gördü (%)', v_hidden_count;
  end if;

  select count(*) into v_active_count
  from public.feed_posts
  where id = 'cccc0000-0000-4000-8000-000000000001';
  if v_active_count <> 1 then
    raise exception 'FAIL TEST 1b: Anon kullanıcı aktif ilanı feed_posts içinde göremedi';
  end if;

  -- Anon sayaç artırabilmeli ve şikayet gönderebilmeli
  perform public.increment_post_view('cccc0000-0000-4000-8000-000000000001');
  perform public.increment_post_action('cccc0000-0000-4000-8000-000000000001', 'whatsapp');
  perform public.report_post('cccc0000-0000-4000-8000-000000000001', 'yaniltici', 'Test şikayeti');
end $$;

-- ----------------------------------------------------------------------------
-- TEST 2: ALICE (Bireysel) — kendini admin yapamamalı, kendini approved işletme yapamamalı
-- ----------------------------------------------------------------------------
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', 'aaaa0000-0000-4000-8000-000000000001', true);
select set_config('request.jwt.claim.role', 'authenticated', true);

do $$
declare
  v_failed boolean := false;
begin
  -- 2a: Rol yükseltme engeli
  begin
    update public.profiles set role = 'admin' where id = auth.uid();
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'FAIL TEST 2a: Bireysel kullanıcı kendini admin yapabildi!';
  end if;

  -- 2b: İşletme başvurusunda doğrudan approved olma engeli
  v_failed := false;
  begin
    insert into public.businesses (owner_user_id, city_id, district, name, category, phone, verification_status)
    values (auth.uid(), 'canakkale', 'Merkez', 'Hileli İşletme', 'kafe', '+905551234567', 'approved');
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'FAIL TEST 2b: Kullanıcı doğrudan approved işletme ekleyebildi!';
  end if;

  -- 2c: Normal pending başvuru yapabilmeli ve kendi pending başvurusunu görebilmeli
  insert into public.businesses (owner_user_id, city_id, district, name, category, phone)
  values (auth.uid(), 'canakkale', 'Merkez', 'Alice Kahve', 'kafe', '+905551234567');

  if (select count(*) from public.businesses where owner_user_id = auth.uid() and verification_status = 'pending') <> 1 then
    raise exception 'FAIL TEST 2c: Kullanıcı kendi pending başvurusunu göremedi!';
  end if;

  -- 2d: Pending işletme kendi kendini approved yapamamalı
  v_failed := false;
  begin
    update public.businesses set verification_status = 'approved' where owner_user_id = auth.uid();
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'FAIL TEST 2d: Pending işletme kendini approved yapabildi!';
  end if;

  -- 2e: Pending işletme ilan yayınlayamamalı
  v_failed := false;
  begin
    insert into public.posts (business_id, city_id, district, type, title, description, expires_at)
    select id, 'canakkale', 'Merkez', 'campaign', 'Onaysız İlan', 'Onaysız işletmeden ilan denemesi.', now() + interval '5 days'
    from public.businesses where owner_user_id = auth.uid();
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'FAIL TEST 2e: Pending işletme ilan yayınlayabildi!';
  end if;

  -- 2f: Reports tablosunu normal kullanıcı okuyamamalı
  if (select count(*) from public.reports) <> 0 then
    raise exception 'FAIL TEST 2f: Normal kullanıcı reports tablosunu okuyabildi!';
  end if;
end $$;

-- ----------------------------------------------------------------------------
-- TEST 3: BOB (Onaylı İşletme Sahibi) — panel kendi tüm ilanlarını görür,
--         feed_posts sadece aktifi görür, removed ilanı açamaz, 5 limit aşamaz.
-- ----------------------------------------------------------------------------
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', 'aaaa0000-0000-4000-8000-000000000002', true);
select set_config('request.jwt.claim.role', 'authenticated', true);

do $$
declare
  v_own_posts int;
  v_feed_bob_posts int;
  v_failed boolean := false;
begin
  -- 3a: Kendi tüm 4 ilanını (aktif, expired, closed, removed) posts tablosunda görebilmeli
  select count(*) into v_own_posts
  from public.posts
  where business_id = 'bbbb0000-0000-4000-8000-000000000001';
  if v_own_posts <> 4 then
    raise exception 'FAIL TEST 3a: İşletme sahibi kendi tüm ilanlarını göremedi (beklenen 4, gelen %)', v_own_posts;
  end if;

  -- 3b: feed_posts view'ında yalnızca kendi 1 aktif ilanı görünmeli (closed/expired sızmamalı!)
  select count(*) into v_feed_bob_posts
  from public.feed_posts
  where business_id = 'bbbb0000-0000-4000-8000-000000000001';
  if v_feed_bob_posts <> 1 then
    raise exception 'FAIL TEST 3b: feed_posts işletme sahibine aktif olmayan ilan sızdırdı (%)', v_feed_bob_posts;
  end if;

  -- 3c: Moderasyonla kaldırılmış (removed) ilanı tekrar active yapamamalı
  v_failed := false;
  begin
    update public.posts set status = 'active' where id = 'cccc0000-0000-4000-8000-000000000004';
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'FAIL TEST 3c: İşletme sahibi removed ilanı tekrar açabildi!';
  end if;

  -- 3d: Sayaçları doğrudan değiştirememeli
  v_failed := false;
  begin
    update public.posts set view_count = 9999 where id = 'cccc0000-0000-4000-8000-000000000001';
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'FAIL TEST 3d: İşletme sahibi view_count sayacını doğrudan değiştirebildi!';
  end if;

  -- 3e: 14 günden uzun kampanya açamamalı
  v_failed := false;
  begin
    insert into public.posts (business_id, city_id, district, type, title, description, expires_at)
    values (
      'bbbb0000-0000-4000-8000-000000000001',
      'canakkale', 'Merkez', 'campaign',
      'Çok Uzun Kampanya', 'Bu kampanya 20 gün sürmeye çalışıyor.',
      now() + interval '20 days'
    );
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'FAIL TEST 3e: 14 günden uzun kampanya açılabildi!';
  end if;

  -- 3f: 5 aktif ilan limitini aşamamalı (mevcut 1 aktif var, 4 daha açıp 6.da patlamalı)
  for i in 1..4 loop
    insert into public.posts (business_id, city_id, district, type, title, description, expires_at)
    values (
      'bbbb0000-0000-4000-8000-000000000001',
      'canakkale', 'Merkez', 'job',
      'İlan ' || i, 'Bu geçerli bir iş ilanı açıklamasıdır.',
      now() + interval '10 days'
    );
  end loop;

  v_failed := false;
  begin
    insert into public.posts (business_id, city_id, district, type, title, description, expires_at)
    values (
      'bbbb0000-0000-4000-8000-000000000001',
      'canakkale', 'Merkez', 'job',
      'Altıncı Aktif İlan', 'Bu ilan 5 aktif limitine takılmalıdır.',
      now() + interval '10 days'
    );
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'FAIL TEST 3f: 5 aktif ilan limiti aşılabildi!';
  end if;
end $$;

-- ----------------------------------------------------------------------------
-- TEST 4: ADMIN — reddetme (neden zorunlu), yeniden başvuru ve şikayet çözümü
-- ----------------------------------------------------------------------------
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', 'aaaa0000-0000-4000-8000-000000000003', true);
select set_config('request.jwt.claim.role', 'authenticated', true);

do $$
declare
  v_alice_biz_id uuid;
  v_report_id uuid;
begin
  select id into v_alice_biz_id
  from public.businesses
  where owner_user_id = 'aaaa0000-0000-4000-8000-000000000001';

  -- Admin Alice'in başvurusunu reddeder
  perform public.admin_review_business(v_alice_biz_id, false, 'Telefon numarası doğrulanamadı');

  if (select verification_status from public.businesses where id = v_alice_biz_id) <> 'rejected' then
    raise exception 'FAIL TEST 4a: Admin işletmeyi reddedemedi';
  end if;

  -- Admin açık şikayeti görür ve ilanı kaldırarak çözer
  select id into v_report_id from public.reports where status = 'open' limit 1;
  if v_report_id is null then
    raise exception 'FAIL TEST 4b: Admin açık şikayeti göremedi';
  end if;

  perform public.admin_resolve_report(v_report_id, true);

  if (select status from public.posts where id = 'cccc0000-0000-4000-8000-000000000001') <> 'removed' then
    raise exception 'FAIL TEST 4c: Admin şikayet çözümünde ilanı kaldıramadı';
  end if;
end $$;

-- TEST 4d: Alice reddedilen başvurusunu güncelleyince otomatik pending'e dönmeli
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', 'aaaa0000-0000-4000-8000-000000000001', true);
select set_config('request.jwt.claim.role', 'authenticated', true);

do $$
begin
  update public.businesses
  set phone = '+905559876543'
  where owner_user_id = auth.uid();

  if (select verification_status from public.businesses where owner_user_id = auth.uid()) <> 'pending' then
    raise exception 'FAIL TEST 4d: Reddedilen başvuru güncellenince pending durumuna dönmedi';
  end if;

  -- TEST 5: Hesap silme (delete_my_account) kullanıcının işletmesini ve hesabını silmeli
  perform public.delete_my_account();
end $$;

reset role;
do $$
declare
  v_views int;
  v_whatsapp int;
begin
  if exists (select 1 from auth.users where id = 'aaaa0000-0000-4000-8000-000000000001') then
    raise exception 'FAIL TEST 5a: delete_my_account kullanıcıyı silmedi';
  end if;
  if exists (select 1 from public.businesses where owner_user_id = 'aaaa0000-0000-4000-8000-000000000001') then
    raise exception 'FAIL TEST 5b: delete_my_account işletmeyi silmedi';
  end if;

  select view_count, whatsapp_click_count
  into v_views, v_whatsapp
  from public.posts
  where id = 'cccc0000-0000-4000-8000-000000000001';

  if v_views <> 1 or v_whatsapp <> 1 then
    raise exception 'FAIL TEST 6: Sayaçlar beklenen gibi artmadı (views=%, whatsapp=%)', v_views, v_whatsapp;
  end if;

  raise notice 'TÜM RLS VE GÜVENLİK TESTLERİ BAŞARIYLA GEÇTİ!';
end $$;

rollback;
