# Locale — Proje Yol Haritası ve Operasyonel Rehber (Playbook)

Bu doküman, **Locale** projesinde bugüne kadar **neyi nasıl yaptığımızı**, **sıradaki fazları** ve ileride **yeni bir şehir açarken, veri/otomasyon eklerken veya yeni sürüm çıkarırken** izleyeceğimiz tekrarlanabilir adımları tek yerde kayıt altına alır.

---

## 1. Proje Özeti ve Canlı Kaynaklar

| Bileşen | Değer / Bağlantı |
|---|---|
| **GitHub Repo** | https://github.com/jenjenrosso/locale (`main`: kaynak kod, `gh-pages`: web önizleme + yasal sayfalar + test APK) |
| **Canlı Web Önizleme** | https://jenjenrosso.github.io/locale/ |
| **Güncel Test APK (v0.5.0)** | https://jenjenrosso.github.io/locale/downloads/locale-canakkale-v0.5.0.apk |
| **Supabase Projesi** | `locale` — Ref: `ixvulaiiyngavbznvhzi`, Bölge: **Frankfurt (`eu-central-1`)** |
| **Supabase Dashboard** | https://supabase.com/dashboard/project/ixvulaiiyngavbznvhzi |
| **Paket Adı (Android)** | `com.jenjenrosso.locale` |
| **Marka Renkleri** | Bireysel: Bordo `#8E191F` + Sıcak Krem `#FAF7F2`; Kurumsal: Antrasit `#1B212C` + Slate `#F2F4F7` + Bordo `#8E191F`; Yönetici: Derin Lacivert `#14182B` + Altın `#C88A19` |
| **Yasal Sayfalar (Play Store)** | `/privacy_policy/`, `/kvkk/`, `/terms/`, `/account_delete/` (`https://jenjenrosso.github.io/locale/...`) |
| **Destek E-postaları** | `mskaraoglu@wensyslab.com`, `mehmetsaitkaraoglu@gmail.com` |

---

## 2. Neyi Nasıl Yaptık? (Tamamlanan Aşamalar)

### Çekirdek MVP (M0 – M5)
- **Flutter Mimarisi (`lib/`):** Feature-first katmanlı yapı (`cities`, `feed`, `business`, `profile`, `admin`), State Management **Riverpod**, Routing **GoRouter**, modeller **Freezed + json_serializable** (`snake_case` eşlemeli).
- **Veritabanı (`supabase/migrations/001_initial_schema.sql`, `002_event_sync.sql`):**
  - 6 tablo: `cities`, `profiles`, `businesses`, `posts`, `saved_posts`, `reports`.
  - 2 `security_invoker` view: `feed_posts` (yalnızca `status='active'`, süresi dolmamış ve onaylı işletmeye ait ilanları döndürür), `admin_reports_view`.
  - Güvenlik trigger'ları: rol yükseltme engeli (`profiles.role`), işletmenin kendini onaylama engeli, reddedilen başvurunun düzenlenince otomatik `pending` olması, `removed` ilanın tekrar açılamaması, işletme başına **en fazla 5 aktif ilan** limiti, kampanya max 14 gün / iş ilanı max 30 gün / etkinlik max 90 gün ileri tarih kısıtları.
  - 6 `SECURITY DEFINER` RPC: `increment_post_view`, `increment_post_action`, `report_post`, `delete_my_account`, `admin_review_business`, `admin_resolve_report`.
  - Storage bucket'ları: `business-logos` ve `post-images` (public read, 1 MB limit, `{auth.uid()}/{uuid}.jpg` yazma politikası).
  - Otomasyon tekilleştirme indeksi (`002_event_sync.sql`): `meta->>'source_url'` kısmi benzersiz indeks.
- **Otomatik RLS Güvenlik Testleri (`supabase/tests/run_local_rls_tests.sh`):** Docker üzerinde PostgreSQL 16 başlatıp migration, seed ve tüm güvenlik senaryolarını doğrulayan yerel test paketi.
- **Seed Verisi (`supabase/seed.sql`):** Çanakkale (aktif, 13 ilçe) + 3 pasif örnek şehir (`balikesir`, `tekirdag`, `eskisehir`) + 3 onaylı hayalet kurum + 6 güncel örnek ilan.
- **Google Play Zorunlulukları:** Şikayet et akışı, uygulama içi hesap silme (`delete_my_account`), admin moderasyon ekranı, Android 11+ `url_launcher` `<queries>` blokları, Android 13+ `POST_NOTIFICATIONS` izni ve canlı yasal HTML sayfaları.

### Faz A — Canlı Sunucu & Gerçek Cihaz Testi (Tamamlandı)
- Supabase organizasyonunda **Frankfurt (`eu-central-1`)** bölgesinde `locale` projesi açıldı (Türkiye'ye en düşük gecikme + GDPR uyumu).
- `001_initial_schema.sql`, `002_event_sync.sql` ve `seed.sql` canlı veritabanına uygulandı; `io.locale.app://login-callback` redirect URL'si eklendi.
- Varsayılan `SUPABASE_URL` ve herkese açık `SUPABASE_ANON_KEY` (publishable key) `lib/core/config/app_config.dart` içine eklendi (gerçek güvenlik RLS ile sağlanır; istenirse `--dart-define-from-file=env.json` ile ezilebilir).
- Gerçek Android telefonda kayıt, doğrulama, giriş, admin moderasyon ve ilan yayınlama akışları test edildi.

### Faz B — Marka Kimliği, 3 Ayrı Arayüz Mimarisi, Çoklu Filtre & İlan Sitesi CTA (Tamamlandı — `v1.4.0+6` / `v0.5.0`)
- **Tamamen Ayrı 3 Uygulama Arayüzü (`lib/app/app_mode_provider.dart`, `router.dart`, `theme.dart`):**
  - Üst barlarda mod değiştirme kirliliği yoktur; arayüz geçişleri yalnızca **`Profil` / `Mağazam` / `Yönetim`** ekranlarında yer alır.
  - **1. Locale Bireysel (Sıcak Krem + Bordo):** Sade 3 sekmeli alt menü (`Keşfet · Kaydedilenler · Profil`). Üst barda yalnızca sol üst marka logosu + sağda şehir seçici bulunur (eski üst ilçe şeridi kaldırıldı).
    - **Birleşik Filtre Şeridi & Alt Pencere (`discover_screen.dart`, `feed_filter_sheet.dart`):** Tüm sekmelerde sol sabit **`Filtrele`** butonu (aktif sayaç rozetli) + yanında sekmeye özel hızlı çipler (`Tümü / Bugün / Bu Hafta Sonu`, çalışma şekli, hızlı kategoriler) ve tek tıkla silinebilen aktif filtre hapları. Alt pencerede **Ücretli/Ücretsiz**, **Tarih**, **İlçe**, **Etkinlik Kategorisi** (Konser, Tiyatro, Sergi, Stand-up, Çocuk, Atölye) ve **Kurum/Mekân Kategorisi** filtreleri.
    - **İlan Detayı Kaynak Sitesi Butonu (`post_detail_screen.dart`, `feed_post.dart`):** Açıklama sonundaki ham `Kaynak: ... — https://...` URL metni temizlenir; yerine tıklanabilir **`İlan Sitesine Git` / `Bilet & Siteye Git`** kartı ve WhatsApp'ı olmayan kaynak bağlantılı ilanlarda alt aksiyon barında birincil **`Bilet & Detay` / `Siteye Git`** butonu sunulur.
  - **2. Locale Kurumsal (Koyu Antrasit + Slate + Bordo):** Simetrik alt menü (`İlanlarım · [ + ] · Mağazam`). Zenginleştirilmiş kurumsal araçlar:
    - `İlanlarım`: Toplam görüntülenme / aksiyon / **dönüşüm oranı (%)** şeridi, **48 saat içinde bitecek ilanlar** uyarı bandı, ilan başına dönüşüm rozeti, yayındaki ilanlarda **Önizle** ve **Paylaş** butonları.
    - `Mağazam`: **Profil doluluk ve kalite skoru (%0–100)** + eksik alan hızlı tamamlama çipleri, **Hızlı İlan Şablonları** (Kampanya / Etkinlik / İş İlanı ön-seçili editör), **İletişim Kanalı Dağılımı** grafiği (WhatsApp / Arama / Yol Tarifi / Paylaşım) ve **En Çok İlgi Gören İlan** kartı.
  - **3. Locale Yönetici (Derin Lacivert + Altın):** Uygulama yöneticisi için tamamen ayrı 4 sekmeli komuta merkezi (`Genel Bakış · Moderasyon · İçerikler · Yönetim`):
    - `Genel Bakış`: Canlı 6'lı KPI ızgarası (Aktif İlan, Toplam Görüntülenme & Dönüşüm %, Toplam Etkileşim, Onaylı Kurum [Sahipli/Hayalet], Kayıtlı Hesap, Moderasyon Kuyruğu), **Etkinlik Otomasyonu canlı durum kartı**, içerik/kanal/ilçe dağılım grafikleri ve en çok ilgi gören ilk 5 aktif ilan.
    - `Moderasyon`: Bekleyen kurumsal başvurular (Onayla / Reddet) ve açık kullanıcı şikayetleri (Yok Say / İlanı Kaldır) — sekme rozetinde canlı sayaçlı.
    - `İçerikler`: Tüm aktif ilanlarda arama/tür/otomatik filtreleme ve yayından kaldırma; tüm kurumları durum/hayalet filtresiyle inceleme ve uygulama içinden doğrudan **"Hayalet Kurum Ekle"** formu.
    - `Yönetim`: Canlı şehir aktivasyon anahtarları (`cities.is_active`), `Locale Bireysel` / `Locale Kurumsal` geçiş kartları ve yönetici oturumu.
- **Sol Üst Logo & Tam Ekran Bordo Splash:** Android 12+ (`values-v31/styles.xml`) + Flutter açılış katmanı (`brand_splash_overlay.dart`, ~1.8 sn) ve Keşfet ekranında sol üstte logo + sağda şehir seçici.
- **Android Adaptive Icon:** Tüm Android telefonlarda (yuvarlak/squircle/kare) kenarsız oturan `mipmap-anydpi-v26/ic_launcher.xml` + `ic_launcher_foreground.png`.
- **Kart ve Geniş Ekran İyileştirmesi:** Fotoğrafsız ilanlarda kategoriye özel gradyanlı kapak başlığı (`post_card.dart`), web/tablet için `ResponsiveCenter`.
- **E-posta Doğrulama Deep Link:** `signUpWithEmail` çağrısına mobilde `io.locale.app://login-callback`, webde `https://jenjenrosso.github.io/locale/` eklendi.

### Faz D.1 — Günlük Etkinlik Otomasyonu (Canlıda ✅)
- **4 Kaynaklı Modüler Betik (`scripts/sync_events.py`, `scripts/config/sources.json`, `scripts/tests/test_sync_events.py`):**
  - Ücretsiz/resmî: `Çanakkale Belediyesi Kültür & Sanat` (HTML — site içi POST arama + aylık program blok ayrıştırıcı) + `ÇOMÜ Duyurular` (HTML)
  - Biletli API/RSS: `Enjoyvent Public API` (JSON, çok seanslı, koordinatlı, 88 şehir destekli) + `Etkinlik.io RSS` (XML, `sehirIds=22`, `.avif` görsel filtresi)
  - Öncelikli kaynaklar arası dedupe (`belediye > comu > enjoyvent > etkinlikio`), mekân→ilçe düzeltmesi (örn. Turhan Mildon → `Kepez`), 90 gün ve karakter kısıtlarına tam uyum.
- **GitHub Actions (`.github/workflows/sync-events.yml`):** Canlı `SUPABASE_URL` ve `SUPABASE_SERVICE_ROLE_KEY` secret'ları tanımlandı; ilk canlı çalıştırma (`#49483824517`) başarıyla tamamlanarak Çanakkale etkinlikleri uygulamaya aktarıldı. Her gün **09:00 TR (`0 6 * * *`)** bulutta otomatik çalışır; yeni etkinlikleri tekrar oluşturmadan ekler, süresi dolan etkinlikler `feed_posts` view'ı üzerinden otomatik gizlenir.

---

## 3. Kalan Fazlar (Yol Haritası)

| Faz | Kapsam | Durum |
|---|---|---|
| **Faz A** | Canlı Supabase, APK testi, Admin kurulumu | ✅ Tamamlandı |
| **Faz B** | Bordo tema, Tamamen ayrı 3 arayüz (Bireysel / Kurumsal / Yönetici), zenginleştirilmiş Kurumsal & Yönetici panelleri, Adaptive Icon, Splash | ✅ Tamamlandı |
| **Faz D.1** | 4 kaynaklı günlük Çanakkale etkinlik otomasyonu (GitHub Actions + Supabase canlı senkron) | ✅ Canlıda |
| **Faz C** | **Google Sign-In** (Google Cloud OAuth + Supabase Provider + SHA-1) ve **Firebase** (`google-services.json` ile FCM topic bildirimleri + Crashlytics) | ⏳ Sırada |
| **Faz D.2** | İsteğe bağlı Çanakkale Açık Veri noktaları, Google Play mağaza görselleri (`1024×500` + ekran görüntüleri) | ⏳ Planlandı |
| **Faz E** | **Google Play Yayını:** Release keystore + imzalı `.aab`, Play Console Veri Güvenliği & içerik derecelendirme, **kapalı test (12 test kullanıcısı × 14 gün)** → Genel yayın | ⏳ Planlandı |
| **Faz 2** | Yayın sonrası: Edge Function ile haftalık özet bildirimi, deep linkli web ilan önizleme, işletme takibi, metin arama, Çanakkale Şehir Duyuruları, gelir modeli ("Öne Çıkar"), yeni şehirlerin açılması | 🔮 Sonra |

---

## 4. Operasyonel Rehber (Playbook)

### 4.1 Yeni Bir Şehir Nasıl Eklenir veya Aktif Edilir?

**Önemli:** Uygulama şehirleri ve ilçeleri tamamen veritabanından dinamik okur. **Kod değiştirmeden ve yeni APK/Play Store güncellemesi çıkmadan** şehir açılabilir:
- **Mevcut pasif şehirleri açma / kapatma:** Uygulama içinden **`Locale Yönetici → Yönetim → Şehir Yönetimi`** anahtarından tek dokunuşla açıp kapatabilirsin.
- **Yeni hayalet kurum ekleme:** Uygulama içinden **`Locale Yönetici → İçerikler → Kurumlar → Hayalet Kurum`** formuyla doğrudan onaylı kurum oluşturabilirsin.
- **Sıfırdan yeni şehir ekleme:** Supabase **SQL Editor**'de aşağıdaki komutu çalıştır:

#### Adım 1 — Şehri `public.cities` tablosuna ekle (veya aktifleştir)
Supabase **SQL Editor**'de çalıştır:

```sql
-- Yeni şehir ekleme (veya mevcut pasif şehri aktif etme)
insert into public.cities (id, name, districts, is_active, sort_order)
values (
  'balikesir',                      -- Küçük harf, Türkçe karaktersiz slug (^[a-z0-9_-]{2,40}$)
  'Balıkesir',                      -- Uygulamada görünen ad
  array[
    'Altıeylül',
    'Karesi',
    'Bandırma',
    'Edremit',
    'Ayvalık',
    'Burhaniye',
    'Gönen'
  ],
  true,                             -- true yapıldığı an uygulamada seçilebilir olur
  2                                 -- Şehir listesi sıralaması
)
on conflict (id) do update
set
  name = excluded.name,
  districts = excluded.districts,
  is_active = excluded.is_active,
  sort_order = excluded.sort_order;
```

> **İpucu:** Yeni şehri kullanıcılara açmadan önce `is_active = false` bırakıp önce içeriklerini (30–50 ilan) doldur, hazır olunca tek satırla `update public.cities set is_active = true where id = 'balikesir';` diyerek yayına al.

#### Adım 2 — Yeni şehir için hayalet kurumsal hesaplar ekle
```sql
insert into public.businesses (
  owner_user_id,
  city_id,
  district,
  name,
  description,
  category,
  phone,
  whatsapp_phone,
  maps_url,
  instagram_handle,
  address,
  verification_status,
  approved_at
)
values (
  null,                             -- Hayalet hesap (sonra gerçek sahibine devredilebilir)
  'balikesir',
  'Bandırma',
  'Örnek Kafe Bandırma',
  'Sahilde nitelikli kahve ve öğrenci çalışma alanı.',
  'kafe',                           -- kafe | restoran | magaza | etkinlik_mekani | spor_salonu | kurum | universite_kulubu | stk | diger
  '+905551234567',
  '+905551234567',
  'https://maps.google.com/?q=40.3522,27.9767',
  'ornekkafebandirma',
  'İhsaniye Mah. Sahil Cad. No:10, Bandırma/Balıkesir',
  'approved',
  now()
)
returning id;
```

#### Adım 3 — İlk ilanları ekle (`campaign` / `event` / `job`)
```sql
-- Örnek Etkinlik
insert into public.posts (
  business_id,
  city_id,
  district,
  type,
  title,
  description,
  status,
  starts_at,
  expires_at,
  event_start_at,
  meta
)
values (
  'ISLETME-UUID-BURAYA',
  'balikesir',
  'Bandırma',
  'event',
  'Sahil Akustik Akşamı',
  'Cumartesi akşamı açık hava akustik müzik etkinliği. Katılım ücretsizdir.',
  'active',
  now(),
  now() + interval '4 days' + interval '4 hours',
  now() + interval '4 days',
  '{
    "price_type": "free",
    "price_text": "Ücretsiz",
    "location_name": "Bandırma Cumhuriyet Meydanı",
    "source_url": "https://ornek-kaynak-linki.com/etkinlik-1"
  }'::jsonb
);
```

#### Adım 4 — Yeni şehir için FCM Bildirim Topic'leri (Otomatik)
Kodda hiçbir değişiklik gerekmez. Kullanıcı yeni şehri seçtiğinde uygulama otomatik olarak şu topic adlarına abone olur:
- `{city_id}_campaign` (örn. `balikesir_campaign`)
- `{city_id}_event` (örn. `balikesir_event`)
- `{city_id}_job` (örn. `balikesir_job`)

Firebase Console → Messaging'den bu topic adlarıyla şehre özel bildirim gönderilebilir.

---

### 4.2 Hayalet İşletmeyi Gerçek Sahibine Devretme

İşletme sahibi uygulamaya kayıt olduktan sonra:
```sql
update public.businesses
set owner_user_id = (
  select id from public.profiles where email = 'isletme-sahibi@ornek.com'
)
where id = 'ISLETME-UUID-BURAYA';
```

---

### 4.3 Admin Yetkisi Verme

```sql
update public.profiles
set role = 'admin'
where email = 'admin@ornek.com';
```

---

### 4.4 Otomatik Etkinlik / Veri Çekme (GitHub Actions) Sözleşmesi

İleride herhangi bir şehir için günlük etkinlik veya veri çekme otomasyonu (`.github/workflows/sync-events.yml`) yazıldığında şu veritabanı kurallarına uyulmalıdır:

1. **Yetkilendirme:** `SUPABASE_URL` ve `SUPABASE_SERVICE_ROLE_KEY` yalnızca GitHub Repo **Secrets** üzerinden verilir (asla repoya yazılmaz). `service_role` aktif ilan limiti (5) kısıtından muaftır.
2. **Duplicate Koruması:** Her otomatik kaydın `meta` JSONB alanı içine `"source_url": "..."` yazılır. Yeni kayıt eklemeden önce `posts` tablosunda aynı `meta->>'source_url'` var mı kontrol edilir.
3. **Alan Kısıtları (`001_initial_schema.sql`):**
   - `title`: 3–80 karakter
   - `description`: 10–2000 karakter (sonuna *"Kaynak: [Site Adı] — [URL]"* eklenmeli)
   - `event_start_at`: etkinliklerde zorunlu, `now()` ile `now() + 90 gün` arası
   - `expires_at`: `>= event_start_at` (bitiş saati yoksa `event_start_at + 6 saat`)
   - `campaign`: `expires_at <= starts_at + 14 gün`
   - `job`: `expires_at <= starts_at + 30 gün`
4. **Harici Açık Veri / Belediye Verileri (Örn. Çanakkale Açık Veri Portalı):**
   - Uygulamadan doğrudan belediye API'sine istek atılmaz (504 timeout ve CORS riski).
   - Veriler bir betikle çekilip temizlenir, Supabase'e aktarılır ve ekranda kaynak lisansı (örn. *Çanakkale Açık Veri Lisansı*) belirtilir.

---

### 4.5 Yeni Sürüm Çıkarma & Doğrulama Kontrol Listesi

Her anlamlı değişiklikten sonra sırasıyla:

1. `pubspec.yaml` içindeki `version: X.Y.Z+BUILD` değerini artır.
2. Kod ve test doğrulaması:
   ```bash
   flutter analyze
   flutter test
   ./supabase/tests/run_local_rls_tests.sh   # SQL değişikliği varsa
   ```
3. Derlemeler:
   ```bash
   # Test için Android APK
   flutter build apk --release

   # Google Play için imzalı App Bundle (android/key.properties hazır olduğunda)
   flutter build appbundle --release

   # Web önizleme (GitHub Pages)
   flutter build web --release --base-href /locale/
   ```
4. Yasal dokümanlarda (`docs/privacy_policy.md`, `docs/kvkk.md`, `docs/terms.md`, `docs/account_delete.md`) değişiklik yapıldıysa `gh-pages` dalındaki HTML karşılıklarını da güncelle.
