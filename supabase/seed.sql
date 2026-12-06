-- ============================================================================
-- Locale — Çanakkale Pilot Seed Verisi
-- Tekrar çalıştırılabilir (idempotent); tarihler now()'a göre hesaplanır.
-- ============================================================================

insert into public.cities (id, name, districts, is_active, sort_order)
values
  (
    'canakkale',
    'Çanakkale',
    array[
      'Merkez',
      'Kepez',
      'Biga',
      'Gelibolu',
      'Çan',
      'Ezine',
      'Ayvacık',
      'Bozcaada',
      'Gökçeada',
      'Bayramiç',
      'Lapseki',
      'Yenice',
      'Eceabat'
    ],
    true,
    1
  ),
  (
    'balikesir',
    'Balıkesir',
    array['Altıeylül', 'Karesi', 'Bandırma', 'Edremit', 'Ayvalık', 'Burhaniye'],
    false,
    2
  ),
  (
    'tekirdag',
    'Tekirdağ',
    array['Süleymanpaşa', 'Çorlu', 'Çerkezköy', 'Kapaklı', 'Şarköy'],
    false,
    3
  ),
  (
    'eskisehir',
    'Eskişehir',
    array['Odunpazarı', 'Tepebaşı', 'Sivrihisar'],
    false,
    4
  )
on conflict (id) do update
set
  name = excluded.name,
  districts = excluded.districts,
  is_active = excluded.is_active,
  sort_order = excluded.sort_order;

-- 3 örnek onaylı kurumsal hesap (hayalet hesap olarak owner_user_id = null;
-- ileride gerçek sahipleri geldiğinde owner_user_id güncellenerek devredilebilir).
insert into public.businesses (
  id,
  owner_user_id,
  city_id,
  district,
  name,
  description,
  category,
  logo_url,
  phone,
  whatsapp_phone,
  maps_url,
  instagram_handle,
  address,
  verification_status,
  approved_at
)
values
  (
    '11111111-1111-4111-8111-111111111101',
    null,
    'canakkale',
    'Merkez',
    'Kordon Kavurma & Kahve',
    'Kordon boyunda günlük taze kavrulmuş nitelikli kahveler ve ev yapımı tatlılar. Öğrencilere özel çalışma alanı.',
    'kafe',
    null,
    '+905551112233',
    '+905551112233',
    'https://maps.google.com/?q=40.1553,26.4142',
    'kordonkahvecnk',
    'Kemalpaşa Mah. Kayserili Ahmet Paşa Cad. No:18, Merkez/Çanakkale',
    'approved',
    now()
  ),
  (
    '11111111-1111-4111-8111-111111111102',
    null,
    'canakkale',
    'Kepez',
    'Troya Kitap & Sahne',
    'Bağımsız kitabevi, okuma kulüpleri, akustik konserler ve hafta sonu atölyeleri.',
    'etkinlik_mekani',
    null,
    '+905552223344',
    '+905552223344',
    'https://maps.google.com/?q=40.1058,26.4059',
    'troyakitapsahne',
    'Hamidiye Mah. Atatürk Cad. No:42, Kepez/Çanakkale',
    'approved',
    now()
  ),
  (
    '11111111-1111-4111-8111-111111111103',
    null,
    'canakkale',
    'Merkez',
    'ÇOMÜ Müzik ve Doğa Topluluğu',
    'Çanakkale Onsekiz Mart Üniversitesi öğrencilerinin açık hava etkinlikleri, konserler ve doğa yürüyüşleri topluluğu.',
    'universite_kulubu',
    null,
    '+905553334455',
    null,
    'https://maps.google.com/?q=40.1117,26.4210',
    'comumuzikdoga',
    'Terzioğlu Yerleşkesi Öğrenci Sosyal Etkinlik Merkezi, Merkez/Çanakkale',
    'approved',
    now()
  )
on conflict (id) do update
set
  name = excluded.name,
  description = excluded.description,
  district = excluded.district,
  category = excluded.category,
  verification_status = 'approved',
  approved_at = coalesce(public.businesses.approved_at, now());

-- 6 güncel örnek ilan (2 kampanya, 2 etkinlik, 2 iş ilanı)
insert into public.posts (
  id,
  business_id,
  city_id,
  district,
  type,
  title,
  description,
  image_url,
  status,
  starts_at,
  expires_at,
  event_start_at,
  meta
)
values
  (
    '22222222-2222-4222-8222-222222222201',
    '11111111-1111-4111-8111-111111111101',
    'canakkale',
    'Merkez',
    'campaign',
    'ÇOMÜ Öğrencilerine Filtre Kahve %25 İndirimli',
    'Hafta içi 09:00–17:00 saatleri arasında öğrenci kimliğini gösteren tüm üniversite öğrencilerine filtre kahve ve Americano çeşitlerinde %25 indirim! Ücretsiz yüksek hızlı Wi-Fi ve prizli çalışma masalarımız sizi bekliyor.',
    null,
    'active',
    now() - interval '1 day',
    now() + interval '10 days',
    null,
    '{"discount_badge": "%25 İndirim"}'::jsonb
  ),
  (
    '22222222-2222-4222-8222-222222222202',
    '11111111-1111-4111-8111-111111111102',
    'canakkale',
    'Kepez',
    'campaign',
    'İkinci Kitapta %30 İndirim — Hafta Sonu Fırsatı',
    'Seçili çağdaş edebiyat ve felsefe kitaplarında iki kitap alımında ikincisi %30 indirimli. Kampanya stoklarla sınırlıdır ve yalnızca Kepez şubemizde geçerlidir.',
    null,
    'active',
    now() - interval '6 hours',
    now() + interval '5 days',
    null,
    '{"discount_badge": "2. Kitap %30"}'::jsonb
  ),
  (
    '22222222-2222-4222-8222-222222222203',
    '11111111-1111-4111-8111-111111111102',
    'canakkale',
    'Kepez',
    'event',
    'Akustik Akşamlar: Boğaz Esintisi Trio',
    'Cumartesi akşamı sıcak çay ve kahve eşliğinde akustik caz ve Anadolu ezgileri. Kapı açılışı 19:30, konser başlangıcı 20:00. Sınırlı kontenjan için WhatsApp üzerinden yerinizi ayırtabilirsiniz.',
    null,
    'active',
    now() - interval '1 day',
    now() + interval '3 days' + interval '4 hours',
    now() + interval '3 days',
    '{"price_type": "paid", "price_text": "150 TL", "location_name": "Troya Kitap & Sahne, Kepez"}'::jsonb
  ),
  (
    '22222222-2222-4222-8222-222222222204',
    '11111111-1111-4111-8111-111111111103',
    'canakkale',
    'Merkez',
    'event',
    'Kordon Açık Hava Gitar & Gün Batımı Buluşması',
    'Tüm Çanakkalelilere ve öğrencilere açık ücretsiz akustik müzik buluşması! Enstrümanını ya da sandalyeni kap gel. Hava durumuna göre etkinlik saati Instagram hesabımızdan güncellenir.',
    null,
    'active',
    now() - interval '2 hours',
    now() + interval '1 day' + interval '3 hours',
    now() + interval '1 day',
    '{"price_type": "free", "price_text": "Ücretsiz", "location_name": "Yeni Kordon Çimenlik Alan"}'::jsonb
  ),
  (
    '22222222-2222-4222-8222-222222222205',
    '11111111-1111-4111-8111-111111111101',
    'canakkale',
    'Merkez',
    'job',
    'Part-Time Barista (Öğrenciye Uygun Vardiya)',
    'Ders programına göre esnek vardiya ayarlanabilir. Kahve deneyimi artı değerdir ancak temel eğitim tarafımızca verilecektir. Haftada 4 gün, günlük 6 saat çalışma. Başvuru için WhatsApp üzerinden kısa tanıtım mesajı gönderebilirsiniz.',
    null,
    'active',
    now() - interval '12 hours',
    now() + interval '14 days',
    null,
    '{"work_type": "part_time", "salary_text": "Saatlik ücret + bahşiş + yemek"}'::jsonb
  ),
  (
    '22222222-2222-4222-8222-222222222206',
    '11111111-1111-4111-8111-111111111102',
    'canakkale',
    'Kepez',
    'job',
    'Kitabevi ve Etkinlik Görevlisi (Tam Zamanlı)',
    'Kitap satışı, raf düzeni ve akşam etkinliklerinde misafir karşılama süreçlerinde yer alacak güler yüzlü ekip arkadaşı arıyoruz. Haftada 1 gün izin, SGK ve yemek dahildir.',
    null,
    'active',
    now() - interval '2 days',
    now() + interval '21 days',
    null,
    '{"work_type": "full_time", "salary_text": "Asgari ücret üzeri + SGK + yemek"}'::jsonb
  )
on conflict (id) do update
set
  title = excluded.title,
  description = excluded.description,
  starts_at = excluded.starts_at,
  expires_at = excluded.expires_at,
  event_start_at = excluded.event_start_at,
  meta = excluded.meta,
  status = 'active';
