# Locale — Proje Yol Haritası ve Operasyonel Rehber (Playbook)

Bu doküman, **Locale** projesinde bugüne kadar **neyi nasıl yaptığımızı**, **sıradaki fazları** ve ileride **yeni bir şehir açarken, veri/otomasyon eklerken veya yeni sürüm çıkarırken** izleyeceğimiz tekrarlanabilir adımları tek yerde kayıt altına alır.

---

## 1. Proje Özeti ve Canlı Kaynaklar

| Bileşen | Değer / Bağlantı |
|---|---|
| **GitHub Repo** | https://github.com/jenjenrosso/locale (`main`: kaynak kod, `gh-pages`: web önizleme + yasal sayfalar + test APK) |
| **Canlı Web Önizleme** | https://jenjenrosso.github.io/locale/ |
| **Güncel Test APK (v1.10.0)** | https://jenjenrosso.github.io/locale/downloads/locale-v1.10.0.apk |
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
- **Veritabanı (`supabase/migrations/001_initial_schema.sql`, `002_event_sync.sql`, `003_city_pois.sql`):**
  - 7 tablo: `cities`, `profiles`, `businesses`, `posts`, `saved_posts`, `reports`, `city_pois`.
  - 2 `security_invoker` view: `feed_posts` (yalnızca `status='active'`, süresi dolmamış ve onaylı işletmeye ait ilanları döndürür), `admin_reports_view`.
  - Güvenlik trigger'ları: rol yükseltme engeli (`profiles.role`), işletmenin kendini onaylama engeli, reddedilen başvurunun düzenlenince otomatik `pending` olması, `removed` ilanın tekrar açılamaması, işletme başına **en fazla 5 aktif ilan** limiti, kampanya max 14 gün / etkinlik max 90 gün ileri tarih kısıtları.
  - 6 `SECURITY DEFINER` RPC: `increment_post_view`, `increment_post_action`, `report_post`, `delete_my_account`, `admin_review_business`, `admin_resolve_report`.
  - Storage bucket'ları: `business-logos` ve `post-images` (public read, 1 MB limit, `{auth.uid()}/{uuid}.jpg` yazma politikası).
  - Otomasyon tekilleştirme indeksi (`002_event_sync.sql`): `meta->>'source_url'` kısmi benzersiz indeks.
- **Otomatik RLS Güvenlik Testleri (`supabase/tests/run_local_rls_tests.sh`):** Docker üzerinde PostgreSQL 16 başlatıp migration, seed ve tüm güvenlik senaryolarını doğrulayan yerel test paketi.
- **Seed Verisi (`supabase/seed.sql`):** Çanakkale (aktif, 13 ilçe) + 3 pasif örnek şehir (`balikesir`, `tekirdag`, `eskisehir`) + 3 onaylı hayalet kurum + örnek ilanlar.
- **Google Play Zorunlulukları:** Şikayet et akışı, uygulama içi hesap silme (`delete_my_account`), admin moderasyon ekranı, Android 11+ `url_launcher` `<queries>` blokları, Android 13+ `POST_NOTIFICATIONS` + isteğe bağlı konum izinleri ve canlı yasal HTML sayfaları.

### Faz A — Canlı Sunucu & Gerçek Cihaz Testi (Tamamlandı)
- Supabase organizasyonunda **Frankfurt (`eu-central-1`)** bölgesinde `locale` projesi açıldı (Türkiye'ye en düşük gecikme + GDPR uyumu).
- `001_initial_schema.sql`, `002_event_sync.sql` ve `seed.sql` canlı veritabanına uygulandı; `io.locale.app://login-callback` redirect URL'si eklendi.
- Varsayılan `SUPABASE_URL` ve herkese açık `SUPABASE_ANON_KEY` (publishable key) `lib/core/config/app_config.dart` içine eklendi (gerçek güvenlik RLS ile sağlanır; istenirse `--dart-define-from-file=env.json` ile ezilebilir).
- Gerçek Android telefonda kayıt, doğrulama, giriş, admin moderasyon ve ilan yayınlama akışları test edildi.

### Faz B — Marka Kimliği, 3 Ayrı Arayüz, Yeni Alt Menü, Harita Modu, Çoklu Filtre, QR Puanlama & Topluluk Duyuruları (Tamamlandı — `v1.6.0+10`)
- **Tamamen Ayrı 3 Uygulama Arayüzü (`lib/app/app_mode_provider.dart`, `router.dart`, `theme.dart`):**
  - Üst barlarda mod değiştirme kirliliği yoktur; arayüz geçişleri yalnızca **`Profil` / `Mağazam` / `Yönetim`** ekranlarında yer alır.
  - **1. Locale Bireysel (Sıcak Krem + Bordo):**
    - **Yeni Alt Menü (`router.dart`):** Sol **`Kaydedilenler`**, ortada yükseltilmiş yuvarlak bordo **`locale`** logolu **`maps` / `list`** geçiş butonu, sağda **`Profil`**.
    - **3 Net İçerik Sekmesi (`Kampanyalar · Etkinlikler · Duyurular`):** `İş İlanları` arayüzden kaldırıldı (veritabanı uyumluluğu korunarak); solda **Kampanyalar**, ortada **Etkinlikler**, en sağda **Duyurular** (`PostType.announcement`) yer alır.
    - **Akıllı Arama & Temiz Filtre Şeridi (`discover_screen.dart`, `feed_filter_sheet.dart`):** Debounce destekli canlı metin araması + sol sabit **`Filtrele`** butonu ve yanında yalnızca aktif (seçilmiş) tek tıkla silinebilir filtre hapları. Alt pencerede **Yakınımdakiler** (GPS mesafe sıralaması), **Ücretli/Ücretsiz**, **Tarih**, **Hedef Kitle (Duyurular)**, **İlçe**, **Etkinlik Kategorisi** ve **Kurum/Topluluk Kategorisi**.
    - **Kayıtlı Topluluklar Dizini & Açık/Onaylı Üyelik (`006_announcements_and_memberships.sql`, `communities_directory_screen.dart`, `business_profile_screen.dart`):**
      - Yeni **`Topluluk / Kulüp` (`topluluk`)** kategorisi ve **`community_memberships`** tablosu eklendi.
      - Bireysel kullanıcılar **`Duyurular → Kayıtlı Topluluklar & Kulüpler`** veya **`Profil → Kayıtlı Topluluklar & Üyeliklerim`** üzerinden şehirdeki toplulukları liste halinde görüp arayabilir.
      - Topluluğun ayarına göre kullanıcı **`Açık Katılım`** modunda tek tıkla anında üye olur, **`Yönetici Onaylı`** modunda ise katılım talebi (`pending`) gönderir.
      - Duyuru yayınlarken seçilen **`Herkese Açık` / `Sadece Üyelere`** (`posts.audience`) kuralı doğrudan Supabase PostgreSQL RLS (`can_view_members_post`) katmanında zorunlu kılınır; üye olmayanlar kilitli duyuruyu API üzerinden dahi okuyamaz.
    - **İnteraktif Harita Modu (`discover_map_view.dart`, `geo_utils.dart`, `location_providers.dart`):** Ücretsiz `flutter_map` + OpenStreetMap (`tile.openstreetmap.org`) altlığı (Android + Web uyumlu, API anahtarsız). Liste ↔ Harita geçişi ortadaki yuvarlak `locale` (`maps`/`list`) butonundan yapılır. Aynı mekândaki etkinlikler sayaçlı tek pinde gruplanır; pine dokunulunca altta **mesafe + 🚶 yürüme + 🚗 araç süresi**, **`İlanı Aç`** ve **`Yol Tarifi`** önizleme kartı açılır.
    - **İlan Detayı (`post_detail_screen.dart`):** Ham `Kaynak: ...` metni yerine **`İlan Sitesine Git` / `Bilet & Siteye Git`** kartı + alt barda birincil site aksiyonu, GPS aktifse yürüme/araç süresi ve otomatik **"En Yakın Otobüs Durağı"** satırı.
  - **2. Locale Kurumsal (Koyu Antrasit + Slate + Bordo):** Simetrik alt menü (`İlanlarım · [ + ] · Mağazam`). Dönüşüm oranı (%), 48 saat uyarısı, Önizle/Paylaş, Profil Doluluk Skoru, 3 hızlı şablon (**Kampanya / Etkinlik / Duyuru**), kanal dağılım grafiği, **`QR Puanlama Afişim`** (bordo çerçeveli, yazdırılabilir PNG çıktı + QR ziyaret sayacı) ve **`Topluluk Üyeleri & Talepler`** yönetim kartı (**Açık Katılım ↔ Yönetici Onaylı** geçişi, bekleyen katılım taleplerini **Onayla / Reddet** ve aktif üyeleri yönetme).
  - **Doğrulanmış QR + GPS Puanlama & Check-in Sayacı (`004_verified_reviews.sql`, `005_follows_and_checkins.sql`, `business_qr_poster_screen.dart`, `qr_checkin_scanner_screen.dart`, `verified_rating_sheet.dart`):**
    - İşletmeye özel gizli `business_qr_tokens` (yalnızca sahip/admin görebilir) + `business_reviews` (serbest yorum yok; 1–5 yıldız + en fazla 3 hızlı etiket, kullanıcı başına 1 aktif oy, sahip engeli, 3 oy görünürlük eşiği) + `business_checkins` ziyaret sayacı.
    - Müşteri mekândaki QR'ı okuttuğunda GPS yakınlığı (≤ 200 m) doğrulanır; uzaktan sahte puanlama engellenir.
  - **3. Locale Yönetici (Derin Lacivert + Altın):** 4 sekmeli komuta merkezi (`Genel Bakış · Moderasyon · İçerikler · Yönetim`): canlı 6'lı KPI, otomasyon durumu, kampanya/etkinlik/duyuru/ilçe/kanal grafikleri, moderasyon kuyruğu, aktif ilan/kurum yönetimi, hayalet kurum ekleme ve canlı şehir aktivasyonu.
- **Sol Üst Logo, Tam Ekran Bordo Splash & Android Adaptive Icon:** Tüm ekranlarda tutarlı bordo `locale` marka dili.

### Faz D.1, D.2 & D.3 — Günlük Etkinlik Otomasyonu + 942 Şehir Harita Katmanı + Haftalık Özet (Canlıda ✅)
- **6 Kaynaklı Günlük Etkinlik Senkronizasyonu (`scripts/sync_events.py`, `.github/workflows/sync-events.yml`):** Her gün **09:00 TR (`0 6 * * *`)** bulutta otomatik çalışır (`Çanakkale Belediyesi`, `ÇOMÜ`, `Enjoyvent API`, `Etkinlik.io RSS`, `Container Hall — BiletimGO & Bilet Takvimi`).
- **942 Gerçek Çanakkale Harita Katmanı (`003_city_pois.sql`, `scripts/sync_city_pois.py`, `.github/workflows/sync-city-pois.yml`, `.github/workflows/sync-duty-pharmacies.yml`, `assets/data/canakkale_pois.json`):**
  - **Belediye Açık Veri (463):** 351 Otobüs Durağı, 63 Kent Kart Bayii, 11 Akıllı Vezne / Su Yükleme, 12 Ücretsiz Belediye Wi-Fi, 26 Afet Toplanma Alanı.
  - **OpenStreetMap Overpass (479):** 69 Banka ATM, 315 Otopark, 54 Hastane/Sağlık, 18 Taksi Durağı, 16 Feribot/İskele, 7 EV Şarj İstasyonu.
  - **Günlük Nöbetçi Eczane (CollectAPI):** `COLLECTAPI_KEY` eklendiğinde her sabah 09:15 TR'de `public.city_pois` tablosuna canlı yazılır.
  - Harita Modu üst katmanlarından tek dokunuşla açılıp kapanabilir (varsayılan kapalı, etkinlik/kampanya akışını boğmaz).
- **Haftalık Şehir Özeti (`scripts/send_digest.py`, `.github/workflows/weekly-digest.yml`):** Her Cuma 18:00 TR'de hafta sonu etkinlik ve kampanyalarını özetler (`FIREBASE_SERVICE_ACCOUNT_JSON` eklendiğinde FCM topic'ine otomatik push atar).

### Faz F — Türkiye Geneli 81 İl Altyapısı & Saf Etkinlik + Topluluk Platformuna Geçiş (Tamamlandı — Kod Hazır ✅)
- **Stratejik Ürün Dönüşümü (Ticari İşletmeler Kaldırıldı):**
  - Uygulama kapsamı tamamen **Türkiye geneli 81 il şehir etkinlikleri** ve **etkinlik grupları / topluluk duyuruları** üzerine odaklandı.
  - **`Kampanyalar` sekmesi**, ticari işletme kategorileri (`kafe`, `restoran`, `magaza`, `diger` — veritabanı uyumluluğu için enum'da saklı ama UI'da gizli), ticari **`QR Puanlama Afişim` / `QR Okut & Puanla`** ekranları ve haritadaki **`Kampanyalar` / `Mekânlar`** katmanları arayüzden kaldırıldı.
  - Keşfet akışı yalnızca **2 odak sekmeden** oluşur: **`Etkinlikler`** (solda) ve **`Duyurular`** (sağda — `Herkese Açık` / `Sadece Üyelere` + `Kayıtlı Topluluklar` dizini ve açık/onaylı üyelik).
  - İkinci arayüz (`Locale Kurumsal` / `Mağazam`) tamamen **`Locale Topluluk`** (`Paylaşımlarım · [ + ] · Topluluğum`) olarak yenilendi.
- **81 İl Master Verisi & Migration `007` (`scripts/generate_81_cities.py`, `scripts/config/cities_tr.json`, `supabase/migrations/007_turkiye_81_cities.sql`):**
  - Canlı `eczaneadresi.com/api/public/v1/iller`, `api.enjoyvent.com/public/v1/cities` ve `etkinlik.io/rss/bilgi` kaynaklarından 81 ilin tamamı resmi ilçeleri, plaka kodları, merkez koordinatları, bbox sınırları ve kaynak eşlemeleriyle üretildi (**81/81 eşleşme, 0 eksik**).
  - `public.cities` tablosuna `plate_code`, `center_lat/lng`, `bbox_*`, `enjoyvent_slug`, `etkinlikio_city_id` kolonları eklendi ve **81 ilin tamamı `is_active = true`** olarak tanımlandı.
  - Kalıcı **`public.pharmacy_geocode_cache`** tablosu ve `idx_city_pois_city_cat_lat_lng` viewport indeksi eklendi.
- **81 İl Flutter Deneyimi (`city.dart`, `city_selection_screen.dart`, `discover_map_view.dart`, `city_poi.dart`, `admin_settings_screen.dart`):**
  - **Şehir Seçim Ekranı:** Plaka kodlu 81 il listesi, Türkçe karakter duyarsız canlı arama (`GeoUtils.normalizeTr`) ve **"Konumumdan Şehri Bul"** GPS ile en yakın il algılama.
  - **81 İl Harita Modu:** Seçilen ile göre harita kamerası dinamik olarak il merkezine gider; yalnızca **Etkinlikler** + **Nöbetçi Eczane** + **CDN Statik Şehir POI Paketleri** (`https://jenjenrosso.github.io/locale/pois/{city_id}.json`, 7 gün `SharedPreferences` önbellekli) birleştirilir.
  - **Yönetici 81 İl Arama:** `AdminSettingsScreen` içinde plaka ve isimle canlı arama yaparak tüm iller tek tıkla açılıp kapatılabilir.
- **81 İl Otomasyon & CDN Boru Hattı (`sync_events.py`, `sync_city_pois.py`, `send_digest.py`, `.github/workflows/`):**
  - **Etkinlikler (`sync-events.yml`):** `--city all-active` + **Delta Fetch** (Supabase'de zaten kayıtlı olan Enjoyvent etkinlikleri için detay endpoint'i tekrar çağrılmaz) + il bazlı otomatik hayalet rehber (`{İl} Kültür & Etkinlik Rehberi`). 81 ilde tek standart 3 kaynak: **`major_events`** (`scripts/config/major_events_tr.json` — Türkiye geneli büyük maraton ve spor etkinlikleri, 2 ayda bir güncellenir), **`enjoyvent`** ve **`etkinlikio`** (tek şehre özel Çanakkale Belediyesi, ÇOMÜ, BiletimGO ve BiletTakvimi adaptörleri kaldırıldı).
  - **Nöbetçi Eczane (`sync-duty-pharmacies.yml`):** CollectAPI tamamen kaldırıldı; 81 ilin tamamı ücretsiz **Eczane Adresi API (`CC BY 4.0`)** + **`public.pharmacy_geocode_cache`** + kibarca sınırlandırılmış Nominatim geocoder ile günlük yenilenir.
  - **Statik OSM Harita Paketleri (`sync-city-pois.yml`):** Aylık olarak 81 ilin standart 6 OSM katmanını (`bus_stop`, `atm`, `parking`, `ev_charging`, `taxi`, `health`) `pois/{city_id}.json` olarak üretip `gh-pages/pois/` CDN dizinine güvenli `git worktree` ile yayınlar. Tek şehre özel belediye katmanları (`kent_kart`, `smart_kiosk`, `wifi`, `assembly`), kıyıya özgü `ferry`, yerel `assets/data/canakkale_pois.json` yedeği ve Çanakkale özel koordinat/ilçe fallback'leri kaldırıldı.
  - **Haftalık Özet (`weekly-digest.yml`):** 81 aktif ildeki `event` ve `announcement` sayılarını özetler.
- **Doğrudan "Bilet Al" & Chrome Custom Tabs (`external_launcher.dart`, `feed_post.dart`, `post_detail_screen.dart`, `sync_events.py`, `AndroidManifest.xml`):**
  - Enjoyvent ve Etkinlik.io'dan `meta.ticket_url` doğrudan kaydedilir (yoksa `source_url` yedek).
  - Ücretli/biletli etkinliklerde alt bar ve detay kartındaki **`Bilet Al`** butonu **Chrome Custom Tabs (`LaunchMode.inAppBrowserView`)** ile uygulama içinde açılır; cihazdaki Chrome/Google oturumu ve otomatik doldurma paylaşılır (3. parti bilet sitelerinde güvenli auto-login yerine Play Store uyumlu standart akış).
- **Faz 1 Topluluk Etkileşimi — Etkinlik RSVP & Üyelere Özel Sohbet Grubu Linki (`008_event_rsvp_and_community_chat_link.sql`, `event_rsvp.dart`, `post_detail_screen.dart`, `business_profile_screen.dart`, `business_store_screen.dart`, `business_dashboard_screen.dart`):**
  - Tam chat açmadan (spam/Play Store UGC riski ve Realtime maliyetinden kaçınarak) etkinliklere **`Katıl / Katılıyorum` (RSVP)** sayacı ve topluluk yöneticisi için **`Katılımcılar`** listesi eklendi.
  - Topluluk yöneticileri **`Topluluğum → Sohbet Grubu Linki`** ile yalnızca HTTPS `chat.whatsapp.com` / `t.me` / `discord.gg` davet linki ekler; **`public.community_private_links`** tablosu ve `get_community_chat_link` RPC'si sayesinde linki yalnızca onaylı aktif üyeler görür, üye olmayanlara kilitli önizleme gösterilir.

### Faz G — Resmî Kurum (223 Kaynak · 68 İl, 33 Üniversite, Fuar Merkezleri, 81 İl GSB/E-Genç/TSF/TAF/6 Spor Federasyonu/Devlet Tiyatroları) & 8 Bilet Platformu Entegrasyonu (Canlıda ✅)
- **Derinlemesine Resmî Kaynak Envanteri (`docs/research/`):** 81 il GSB + **GSB E-Genç (`e-genc.gsb.gov.tr`, ücretsiz gençlik/kültür/spor)**, 81 il TSF, 81 il TAF Yol Koşuları (`kosu.taf.org.tr`), **6 Ulusal Spor Federasyonu** (`Badminton`, `TYF Yüzme`, `TMTF Masa Tenisi`, `Okçuluk`, `Oryantiring`, `TDF Dağcılık CSV`), **Devlet Tiyatroları (`plays-sitemap.xml` `ld+json`)**, **İzDSO İzmir**, ulusal TÜYAP Fuar Takvimi (`tuyap.com.tr`), bölgesel fuar merkezleri (**İZFAŞ İzmir, ANFAŞ Antalya, İFM İstanbul**), 30 büyükşehir, 51 il belediyesi, 65 büyük/turistik ilçe + **İstanbul (39), İzmir (19), Ankara (12), Kocaeli (7)**, **Devlet Opera ve Balesi (7 il)** ve **33 Üniversite takvimi** tek konfigürasyonda (`scripts/config/official_sources_tr.json` + `scripts/national_adapters.py`) toplandı (**223 kaynak + 12 ulusal çok-şehir adaptörü**).
- **Tek Konfigürasyon + 5 Dalga Modüler Adaptörler (`scripts/official_adapters.py`):**
  - **`official_api` (Dalga 1 & 5):** AKM CMS API, Kültür İstanbul AJAX, Beşiktaş API, İBB Strapi, Devlet Opera ve Balesi (7 il), İzmir BB OpenAPI & Açık Veri, Balçova API, Selçuk API, Tribe Events (Güzelbahçe/İKSEV), Bursa BB ICS, ODTÜ KKM aylık ICS, Konya BB `__NEXT_DATA__`, Samsun/Hatay/Şanlıurfa API, Gebze JSON, Kocaeli Müzeleri API, Denizli BB API (`X-Api-Key`), Mezitli `/api/post`, Balıkesir BB Etkinlik API, Balıkesir Üni (`baun_api`), Ağrı ETAS (`agri_etas`), Serdivan Strapi, İlkadım Django API, WordPress REST kaynakları + tek geçişli önbellekli **81 İl TAF Yol Koşuları (`kosu.taf.org.tr`)** ve **TÜYAP Fuar Takvimi (`tuyap.com.tr`)**.
  - **`official_ssr` (Dalga 2):** Tek ortak kart ayrıştırıcısı + opsiyonel `detail_follow` detay takipçisi ile Büyükşehir, İl/İlçe belediyeleri, **İZFAŞ / ANFAŞ / İFM Fuar Merkezleri**, 30+ üniversite ve kültür kurumları — `default_price_type` ile belediye ücretsiz / biletli kurum ayrımı korunur.
  - **`official_gsb` (Dalga 3):** Tek ortak adaptörle 81 il `{il}.gsb.gov.tr/duyurular`; yalnızca gelecek/devam eden spor-gençlik etkinlikleri `official_sports` (`spor_salonu`) olarak eklenir ve **`Spor / Doğa`** kategori filtresiyle eşleşir.
  - **`official_tsf` (Dalga 4):** Tek ortak adaptörle 81 il Türkiye Satranç Federasyonu (`https://{il}.tsf.org.tr/?format=feed&type=rss` + RSS kapalı illerde Joomla HTML SSR yedeği + ulusal `https://www.tsf.org.tr/takvim` şehir eşleştirme); antrenör/hakem kursları, geçmiş haberler ve başka il duyuruları elenerek tüm yaklaşan satranç turnuvaları **`Spor / Doğa`** (`official_sports`) kategorisine aktarılır.
- **81 İl Çoklu Bilet Kaynakları (`scripts/sync_events.py` — 8 bilet platformu doğrudan + 5 resmî katman = 13 kaynak):**
  - **`biletinial`:** 81 il 5 kategori (`tiyatro`, `muzik`, `stand-up`, `opera-bale`, `spor`) paralel SSR (`li.hpv2-event-card`, `merlincdn` JPG afiş, başlangıç ₺ fiyatı ve doğrudan `biletinial.com` linki — Devlet/Şehir Tiyatroları & BKM turneleri dahil).
  - **`enjoyvent`:** 35 sayfa + 90 gün kronolojik erken çıkış (büyük şehir kesintisi giderildi).
  - **`mobilet`:** `POST https://api-v2.mobilet.com/event/searchEvent` tek geçişli önbellekli 81 il adaptörü (doğrudan `mobilet.com` bilet linki + yüksek çözünürlüklü JPEG afişler).
  - **`biletimgo`:** 81 il `/sehir-etkinlikleri/{il}` SSR (`li.sehiretkli`, JPEG afiş ve doğrudan `biletimgo.com` linki).
  - **`biletcom`:** Bilet.com `/etkinlik` vitrini + `schema.org ld+json` tek geçişli önbellekli müze/deneyim/etkinlik adaptörü.
  - **`passo`:** `ticketingweb.passo.com.tr` (`getcities` + `allevents`) 81 il açık JSON API (doğrudan `passo.com.tr` bilet linki).
  - **`biletix`:** `https://www.biletix.com/solr/tr/select/` tek geçişli önbellekli 81 il adaptörü (`type:event`, `status:s01_onsale`, çoklu seans tekilleştirme, `SPORT` → `Spor / Doğa`, `.avif` koruması ve doğrudan `biletix.com` bilet linki).
  - **`etkinlikio`:** 81 il RSS akışı.
- **Mağaza Görselleri:** Google Play `1024×500` feature graphic (`assets/store/google_play_banner_crimson_1024x500.png`) ve 1080p Türkçe tanıtım videosu (`locale-tanitim-v2-1080p.mp4`) onaylandı.
- **Uzun Süreli Sergi Bitiş Tarihi & Ücretsiz Tespiti:** `parse_turkish_date_range` (`2/3 Ocak 2027` dahil) ve `is_event_active_in_window` ile çok günlü sergiler, fuarlar ve turnuvalar bitiş gününe kadar yayında kalır (`meta.event_end_at` + `expires_at`); `Enjoyvent` ve `Etkinlik.io` üzerinde de `"ücretsiz"` / `"halka açık"` tespiti iyileştirildi.
- **Etkinlik Kategorisi (`Spor / Doğa`):** `EventTopicFilter.sports` eklenerek spor/doğa/maraton/GSB/TSF/TAF/Biletinial-Spor/Biletix-SPORT/Mobilet-Spor etkinlikleri filtrelenebilir hale getirildi.
- **Çalışmalar Arası Tekrarlı İlan Koruması & Kalite Yükseltme (`scripts/sync_events.py`):** Veritabanındaki aktif etkinlikler `(şehir, normalize_başlık, İstanbul_günü)` parmak iziyle kontrol edilir (`Idam`/`İdam` dahil); farklı platformlardan gelen aynı etkinlik ikinci kez eklenmez, daha zengin kart (afiş + kesin fiyat) geldiğinde mevcut ilan yerinde (`PATCH`) güncellenir.
- **Veri Kaynağı Sağlık İzleme & Otomatik Uyarı (`009_sync_source_health.sql`, `scripts/source_health.py`, `.github/workflows/sync-events.yml`):** Normalde veri üreten tüm ulusal platformlar ve 223 tekil resmî kaynak günlük olarak izlenir; üst üste 2 gün `0` etkinlik, ani yüksek hacim çöküşü (`ort >= 10 -> 0`) veya HTTP/parse hatasında otomatik olarak tekil `source-health-alert` GitHub Issue açılır/güncellenir (e-posta bildirimi dahil) ve kaynak düzeldiğinde otomatik kapanır.
- **Otomatik Etkinlik Mekan Geocoding (`010_venue_geocode_cache.sql`, `scripts/venue_geocoder.py`):** Koordinat vermeyen kaynakların (`Biletinial`, belediyeler, üniversiteler, federasyonlar, fuarlar) mekan adları önce kalıcı `public.venue_geocode_cache` tablosundan, sonra 81 il OSM POI CDN paketlerinden, bulunamazsa şehir içi `<= 100 km` doğrulamalı kibar Nominatim ile bir kez çözülüp kalıcı önbelleğe yazılır; tüm etkinlikler `meta.lat`/`meta.lng` ile `locale maps` üzerinde tam mekan pininde görünür.
- **Takvime Ekle, Zengin Paylaşım & 14 Günlük Otomatik Temizlik (`external_launcher.dart`, `post_detail_screen.dart`, `scripts/sync_events.py`):** Etkinlik detayında tek dokunuşla Google Takvim'e ekleme ve tarih/mekan/fiyat/link içeren WhatsApp paylaşım metni eklendi; günlük senkronizasyon sonunda 14 günden eski süresi dolmuş yalnızca bot etkinlikleri (`meta->>source_url IS NOT NULL`) otomatik temizlenir.

---

## 3. Kalan Fazlar (Yol Haritası)

| Faz | Kapsam | Durum |
|---|---|---|
| **Faz A** | Canlı Supabase, APK testi, Admin kurulumu | ✅ Tamamlandı |
| **Faz B** | 3 ayrı arayüz, ortalı `locale` alt menü, Kayıtlı Topluluklar + Açık/Onaylı üyelik, akıllı arama, Harita Modu + yürüme/araç mesafesi | ✅ Tamamlandı |
| **Faz D** | Günlük çok kaynaklı etkinlik otomasyonu + şehir harita katmanları + Nöbetçi Eczane + Haftalık Özet | ✅ Canlıda |
| **Faz F** | **Türkiye Geneli 81 İl Genişlemesi + Saf Etkinlik & Topluluk Platformu** (`006`/`007`/`008` canlıda, 81/81 il aktif, 81/81 CDN OSM paketi, 80 il nöbetçi eczane, `major_events_tr.json` + 2 aylık otomatik kontrol) | ✅ Canlıda |
| **Faz G** | **13 Kaynaklı 81 İl Etkinlik Ekosistemi** (222 Resmî Kurum · 68 İl + Fuar Merkezleri + 81 İl GSB/TSF/TAF + 8 Doğrudan Bilet Platformu) | ✅ Canlıda |
| **Faz C** | **Google Sign-In** (Google Cloud OAuth + Supabase Provider + SHA-1), **Sign in with Apple** (iOS), **Firebase** (`google-services.json` ile FCM topic bildirimleri + Crashlytics) + paralel **GSB E-Genç (`e-genc.gsb.gov.tr`) HTML kart ayrıştırıcı hata ayıklaması** | ⏳ Sırada |
| **Faz E** | **Google Play Yayını:** Release keystore + imzalı `.aab`, mağaza görselleri (`1024×500` + ekran görüntüleri + tanıtım videosu), Play Console Veri Güvenliği, **kapalı test (12 test kullanıcısı × 14 gün)** → Genel yayın | ⏳ Planlandı |
| **Faz 2** | Yayın sonrası: Topluluk büyüme metrikleri, ölçekli harita altlığı (MapTiler/Protomaps), iOS App Store sürümü | 🔮 Sonra |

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
