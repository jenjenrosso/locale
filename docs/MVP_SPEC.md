# Proje: Çanakkale Pilotlu Yerel Şehir Keşif Uygulaması — MVP Spesifikasyonu (v2)

> Bu doküman hem ürün kararlarını hem de bir geliştiriciye / yapay zekâ kodlama ajanına verilecek teknik talimatları içerir.
> Kodlama ajanına verirken **Bölüm 10'daki aşamalara göre** parça parça ilerletin; tek seferde "her şeyi yaz" demeyin.
>
> **Canlı Durum ve Operasyonel Rehber:** [`docs/ROADMAP_AND_PLAYBOOK.md`](ROADMAP_AND_PLAYBOOK.md) — *Her tamamlanan faz, yeni özellik, şehir ekleme, otomasyon veya sürüm değişikliğinde bu yol haritası dokümanı mutlaka güncellenmelidir.*

---

## 0. Ürün Stratejisi (Neden Bu Kapsam?)

**Tek cümlelik değer önerisi:** "Çanakkale'de bu hafta ne var?" sorusunun tek cevabı — kampanyalar, etkinlikler ve yerel iş ilanları, süresi geçmiş tek bir ilan olmadan.

**En büyük risk teknik değil, içeriktir (soğuk başlangıç).** Kullanıcı boş akış görürse bir daha açmaz; işletme kullanıcı yoksa ilan girmez. Bu yüzden:

- Lansmandan önce **en az 30–50 aktif ilan** hazır olmalı. İlk içeriği admin girer ("hayalet işletme" → sonra sahibine devredilir).
- Pilot hedef kitle: **ÇOMÜ öğrencileri** (part-time iş ilanları + öğrenci indirimleri + kulüp etkinlikleri en güçlü kanca) ve Kordon/merkez kafe-restoranları.
- Belediye, üniversite kulüpleri ve STK'lar da ilan girebilmeli (etkinliklerin büyük kısmı onlardan gelir) → "işletme" kavramı **"kurumsal hesap"** olarak genişletilir.
- Uygulama adı/markası şehirden bağımsız olmalı (çok şehre geçişte yeniden markalaşma gerekmesin).

**Başarı metrikleri (pilot, ilk 3 ay):**
| Metrik | Hedef |
|---|---|
| Aktif ilan sayısı (her an) | ≥ 50 |
| Haftalık aktif kullanıcı | ≥ 1.000 |
| İlan detayı → iletişim tıklama oranı | ≥ %8 |
| İkinci kez ilan veren kurumsal hesap oranı | ≥ %40 |

---

## 1. Proje Özeti

Türkiye'de şehir bazlı çalışan, ilk pilot şehri **Çanakkale** olan (çok şehirli genişlemeye hazır) bir **Flutter (Android öncelikli)** mobil uygulaması.

- **Kurumsal hesaplar** (işletmeler, kurumlar, kulüpler) kampanya, etkinlik ve yerel iş ilanı paylaşır.
- **Bireysel kullanıcılar** kayıt olmadan şehirde bugün / bu hafta olanları keşfeder; kayıt yalnızca kaydetme ve kurumsal başvuru için gerekir.

**Arayüz:** Tamamen Türkçe, Material 3, mobil öncelikli, hızlı ve sade. Saat dilimi her yerde `Europe/Istanbul`, tarih formatı `intl` ile `tr_TR`.

---

## 2. MVP Kapsamı ve Sınırlar

### 2.1 Çekirdek modüller (yalnızca 3)
1. **Kampanyalar (`campaign`)** — Süreli indirim ve fırsatlar.
2. **Etkinlikler (`event`)** — Konser, canlı müzik, tiyatro, atölye, belediye/üniversite/kulüp etkinlikleri.
3. **Yerel İş İlanları (`job`)** — Barista, garson, tezgâhtar, kurye, part-time öğrenci işleri.

### 2.2 MVP'de olan destekleyici özellikler (küçük ama kritik)
- **Paylaş butonu** (`share_plus`): İlanı WhatsApp/Instagram'a metin + mağaza linki olarak paylaşma. Yerel uygulamalarda en ucuz büyüme kanalı budur.
- **Şikayet et**: Google Play UGC (kullanıcı üretimli içerik) politikası gereği **zorunludur**.
- **Admin moderasyon ekranı**: Başvuru onayı ve şikayet yönetimi (uygulama içinde, sadece admin rolüne görünür).
- **Hesap silme**: Google Play politikası gereği uygulama içinden **zorunludur**.

### 2.3 KESİNLİKLE EKLENMEYECEKLER (Scope Koruması)
- Uygulama içi mesajlaşma yok → `url_launcher` ile **WhatsApp (`https://wa.me/90...`)**, **Telefon (`tel:`)**, **Google Haritalar URL**.
- Uygulama içi ödeme, bilet satışı, rezervasyon yok.
- Bireysel ilan, ikinci el, ev arkadaşı, forum, yorum, beğeni yok (yalnızca onaylı kurumsal hesaplar ve admin içerik girer).
- Gömülü harita SDK'sı yok; konumlar harici harita linkiyle açılır.
- Uygulama içi arama motoru, işletme takip etme, otomatik bildirim gönderimi yok (→ Faz 2).
- Bir kullanıcı = en fazla bir kurumsal hesap; bir kurumsal hesap = tek kullanıcı (çoklu yetkili yok).

---

## 3. Teknoloji Yığını

| Katman | Seçim |
|---|---|
| Mobil | Flutter (stable), Dart, Material 3, **Riverpod** (state), **GoRouter** (routing) |
| Backend | **Supabase**: PostgreSQL + RLS, Auth (Google Sign-In + Email/Şifre), Storage |
| Bildirim | **Firebase Cloud Messaging** — topic tabanlı, istemci tarafında abonelik |
| Hata takibi | **Firebase Crashlytics** |
| Diğer paketler | `url_launcher`, `share_plus`, `shared_preferences`, `flutter_image_compress`, `image_picker`, `cached_network_image`, `intl` |
| Konfigürasyon | `--dart-define-from-file=env.json` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`); repoda yalnızca `env.example.json` bulunur |

**Görsel optimizasyonu:** Yüklemeden önce istemcide max 1080 px genişlik, ~%75 JPEG/WebP kalite, hedef < 200 KB. Liste kartlarında `cached_network_image` kullanılır.

> [!NOTE]
> Supabase ücretsiz planı 7 gün işlem olmayan projeleri duraklatır. Pilot lansmanında Pro plana geçilmesi önerilir.

---

## 4. Veritabanı Şeması (Supabase PostgreSQL + RLS)

Dosya: `supabase/migrations/001_initial_schema.sql` (şema + RLS + fonksiyonlar + storage politikaları), `supabase/seed.sql` (örnek veri).

### 4.1 Tablolar

**1. `cities`**
- `id` text PK (`'canakkale'`), `name` text, `districts` text[], `is_active` boolean default false, `sort_order` int default 0, `created_at` timestamptz default now()

**2. `profiles`** (Supabase konvansiyonu; `auth.users` ile 1-1)
- `id` uuid PK references `auth.users` on delete cascade
- `email` text, `full_name` text
- `role` text check in (`'individual'`, `'admin'`) default `'individual'`
- `selected_city_id` text references cities
- `created_at` timestamptz
- `auth.users` insert trigger'ı (`handle_new_user`) ile otomatik oluşturulur.

> [!IMPORTANT]
> Ayrı bir `'business'` rolü **yoktur**. Kullanıcının kurumsal olup olmadığı, `businesses` tablosunda `owner_user_id = auth.uid()` ve `verification_status = 'approved'` olan bir kaydı olup olmamasından türetilir. Böylece iki kaynak arasında tutarsızlık oluşmaz.
> FCM token tutulmaz; topic aboneliği cihazda yapılır ve giriş gerektirmez.

**3. `businesses`** (kurumsal hesaplar)
- `id` uuid PK default `gen_random_uuid()`
- `owner_user_id` uuid **nullable**, **unique**, references profiles on delete set null *(admin hayalet hesap açıp sonra devredebilsin)*
- `city_id` text references cities, `district` text
- `name` text (2–60 karakter), `description` text (≤ 500)
- `category` text check in (`kafe`, `restoran`, `magaza`, `etkinlik_mekani`, `spor_salonu`, `kurum` *(belediye, kamu)*, `universite_kulubu`, `stk`, `diger`)
- `logo_url` text, `phone` text, `whatsapp_phone` text nullable, `maps_url` text nullable, `instagram_handle` text nullable, `address` text nullable
- `verification_status` text check in (`pending`, `approved`, `rejected`) default `pending`
- `rejection_reason` text nullable, `approved_at` timestamptz nullable
- `created_at`, `updated_at` timestamptz

**4. `posts`** (3 modül tek tabloda)
- `id` uuid PK, `business_id` uuid references businesses on delete cascade
- `city_id` text, `district` text *(varsayılan olarak işletmenin ilçesi; etkinlik başka ilçede olabilir)*
- `type` text check in (`campaign`, `event`, `job`)
- `title` text (3–80), `description` text (≤ 2000), `image_url` text nullable
- `status` text check in (`active`, `closed`, `removed`) default `active`
  - `closed`: işletme kapattı, `removed`: admin moderasyonla kaldırdı.
  - **`expired` durumu yoktur**; süresi dolmuşluk her zaman `expires_at < now()` ile hesaplanır (cron işine gerek kalmaz, bayat veri riski sıfırlanır).
- `starts_at` timestamptz default now(), `expires_at` timestamptz NOT NULL
- `event_start_at` timestamptz nullable — **etkinlikler için zorunlu** (`check (type <> 'event' or event_start_at is not null)`). Sıralama ve "Bugün / Hafta sonu" filtresi için JSONB yerine gerçek kolon.
- `meta` jsonb default `'{}'` — sorgulanmayan, gösterim amaçlı alanlar:
  - Etkinlik: `price_type` (`free` | `paid`), `price_text`, `location_name`, `location_maps_url`
  - İş ilanı: `work_type` (`full_time` | `part_time` | `daily`), `salary_text`
- Sayaçlar: `view_count`, `whatsapp_click_count`, `call_click_count`, `directions_click_count`, `share_count` (int default 0)
- `created_at`, `updated_at`

**Süre kısıtları (DB'de check constraint / trigger ile zorunlu):**
- `expires_at > starts_at`
- Kampanya: `expires_at <= starts_at + 14 gün`
- İş ilanı: `expires_at <= starts_at + 30 gün`
- Etkinlik: `expires_at` = etkinlik bitişi (formda bitiş girilmezse `event_start_at + 6 saat`), `event_start_at <= now() + 90 gün`
- Bir işletmenin aynı anda en fazla **5 aktif ilanı** olabilir (insert trigger'ı; admin muaf).

**5. `saved_posts`**
- `user_id` uuid references profiles on delete cascade, `post_id` uuid references posts on delete cascade, `created_at`; PK (`user_id`, `post_id`)

**6. `reports`** (şikayetler)
- `id` uuid PK, `post_id` uuid references posts on delete cascade, `reporter_user_id` uuid nullable
- `reason` text check in (`yaniltici`, `uygunsuz`, `dolandiricilik`, `ayrimcilik`, `diger`), `note` text (≤ 500)
- `status` text check in (`open`, `resolved`, `dismissed`) default `open`, `created_at`

### 4.2 View
- `feed_posts` (`security_invoker = true`): `posts` + işletme adı, logosu, kategorisi, iletişim alanları. Liste ve detay ekranları bu view'dan okur; RLS otomatik uygulanır.
- İndeksler: `posts (city_id, type, expires_at)`, `posts (city_id, event_start_at) where type = 'event'`, `posts (business_id)`, `businesses (verification_status)`.

### 4.3 Güvenlik ve RLS Kuralları

**Yardımcı fonksiyon:** `is_admin()` — `SECURITY DEFINER`, `stable`, `profiles.role = 'admin'` kontrolü.

| Tablo | Herkes (anon dahil) | Giriş yapmış kullanıcı | Admin |
|---|---|---|---|
| `cities` | SELECT | — | Tam yetki |
| `profiles` | — | Kendi satırını SELECT/UPDATE (sadece `full_name`, `selected_city_id`) | Tam yetki |
| `businesses` | `approved` olanları SELECT | Kendi kaydını SELECT (her durumda), INSERT (tek kayıt), UPDATE | Tam yetki |
| `posts` | **Yalnızca** `status='active' AND starts_at <= now() AND expires_at > now()` ve işletmesi `approved` | Kendi işletmesinin **tüm** ilanlarını SELECT; onaylıysa INSERT/UPDATE | Tam yetki |
| `saved_posts` | — | Kendi satırları SELECT/INSERT/DELETE | Tam yetki |
| `reports` | — (yalnızca RPC ile ekleme) | — | Tam yetki |

> [!CAUTION]
> **Yetki yükseltme açıklarını kapatan trigger'lar zorunludur:**
> 1. `profiles.role` alanını admin dışında kimse değiştiremez (aksi halde kullanıcı kendini admin yapabilir).
> 2. `businesses.verification_status`, `approved_at`, `rejection_reason` alanları admin dışında değiştirilemez; admin olmayan INSERT'te `verification_status` zorla `pending` yapılır. `rejected` bir başvuru sahibi tarafından güncellenirse otomatik olarak tekrar `pending` olur (yeniden başvuru).
> 3. `posts` sayaç alanları ve `status = 'removed'` işletme sahibi tarafından değiştirilemez; `removed` bir ilan sahibince tekrar `active` yapılamaz.

**RPC fonksiyonları (`SECURITY DEFINER`, anon çağırabilir, yalnızca herkese görünür aktif ilanlarda çalışır):**
- `increment_post_view(p_post_id uuid)`
- `increment_post_action(p_post_id uuid, p_action text)` — `p_action` ∈ `whatsapp | call | directions | share`
- `report_post(p_post_id uuid, p_reason text, p_note text)` — giriş varsa `reporter_user_id` doldurulur.
- `delete_my_account()` — çağıran kullanıcının işletmesini (varsa, ilanlarıyla birlikte), kaydettiklerini ve `auth.users` kaydını siler.

İstemci, görüntülenme sayacını **aynı oturumda aynı ilan için yalnızca bir kez** çağırır (basit kötüye kullanım koruması).

### 4.4 Storage
- Bucket'lar: `business-logos`, `post-images` (public read).
- Yol kuralı: `{auth.uid()}/{uuid}.jpg` — yazma/silme politikası: `(storage.foldername(name))[1] = auth.uid()::text`. Logo, işletme kaydı oluşmadan önce yüklenebildiği için kullanıcı ID'si kullanılır.
- Max dosya boyutu: 1 MB (bucket ayarı), MIME: `image/jpeg`, `image/webp`, `image/png`.

### 4.5 Seed Verisi (`supabase/seed.sql`)
- Çanakkale (`is_active = true`, ilçeler: `Merkez, Kepez, Biga, Gelibolu, Çan, Ezine, Ayvacık, Bozcaada, Gökçeada, Bayramiç, Lapseki, Yenice, Eceabat`).
- Pasif örnek şehirler: `balikesir`, `tekirdag`, `eskisehir`.
- Çanakkale'ye ait 3 onaylı işletme (1'i `universite_kulubu`) + 6 güncel ilan (2 kampanya, 2 etkinlik, 2 iş ilanı). Tarihler `now()` ile göreli hesaplanır ki seed her zaman güncel kalsın.

---

## 5. Bildirimler (FCM)

- Topic adları: `{city_id}_{type}` → `canakkale_campaign`, `canakkale_event`, `canakkale_job`.
- Abonelik **cihazda** yapılır, **giriş gerektirmez**; tercihler `shared_preferences`'ta saklanır. Şehir değişince eski topic'lerden çıkılıp yenilerine abone olunur.
- Android 13+ `POST_NOTIFICATIONS` izni **ilk açılışta değil**, kullanıcı bildirim switch'ine dokunduğunda veya ilk kez ilan kaydettiğinde istenir.
- **MVP'de gönderim manuel**: Admin, Firebase Console'dan haftada 3–5 seçilmiş bildirim gönderir. Her yeni ilanda otomatik bildirim **gönderilmez** (spam → kaldırma oranı artar). Otomatik/özet bildirim Faz 2'dir.
- Bildirim payload'unda `post_id` varsa tıklanınca ilgili ilan detayı açılır.
- FCM servis katmanı (`lib/core/notifications/`) gerçek `google-services.json` eklendiğinde doğrudan çalışacak şekilde yazılır; dosya yoksa uygulama çökmez, bildirim özelliği sessizce devre dışı kalır.

---

## 6. Ekran Akışı (8 + 1 Admin Ekranı)

### Bireysel Akış

**1. Şehir Seçimi**
- İlk açılışta gösterilir; seçim `shared_preferences`'ta (girişliyse ayrıca `profiles.selected_city_id`).
- Çanakkale aktif; diğerleri "Yakında" etiketiyle pasif. Kayıt zorunluluğu yok.

**2. Keşfet (Ana Ekran)**
- Üstte şehir adı (dokununca değiştir), ilçe chip listesi (Tümü, Merkez, Kepez, Biga…), 3 sekme: **Kampanyalar · Etkinlikler · İş İlanları**.
- Sekmeye özel hızlı filtre chip'leri:
  - Etkinlikler: **Bugün · Bu Hafta Sonu · Tümü**
  - İş İlanları: **Part-time · Tam Zamanlı · Günlük · Tümü**
- Sıralama: Kampanyalar → en yeni; Etkinlikler → `event_start_at` artan (en yakın önce); İş İlanları → en yeni.
- Kart: görsel, başlık, işletme adı + logosu, ilçe, türe özel rozet ("Part-time", "Cmt 20:00", "Ücretsiz") ve kalan süre rozeti ("Son 2 gün", "Bugün bitiyor").
- 20'şerli sayfalama (sonsuz kaydırma), pull-to-refresh, iskelet (skeleton) yükleme, hata/çevrimdışı durumu.
- Boş durum: "Bu ilçede şu an ilan yok" + "İşletmen mi var? Ücretsiz ilan ver" CTA'sı.

**3. İlan Detayı**
- Açılışta `increment_post_view` (oturum başına bir kez).
- Büyük görsel, başlık, açıklama, geçerlilik / etkinlik tarihi-saati, etkinlik yeri, ücret bilgisi; işletme kartı (→ İşletme Profili); kaydet ikonu; **Paylaş**; ⋮ menüde **Şikayet Et**.
- Sabit alt bar: **WhatsApp'tan Yaz · Ara · Yol Tarifi** — yalnızca ilgili veri varsa gösterilir. Her tıklamada `increment_post_action` çağrılır, sonra harici uygulama açılır.
- WhatsApp mesajı ön doldurulur: "Merhaba, [Uygulama Adı]'ndaki '[ilan başlığı]' ilanınız için yazıyorum."

**4. İşletme Profili**
- Logo, ad, kategori, ilçe, açıklama, Instagram / Harita / WhatsApp / Telefon butonları ve aktif ilanları.

**5. Profil & Kaydedilenler**
- **Herkese açık bölüm:** Bildirim tercihleri (Kampanya / Etkinlik / İş İlanı switch'leri), şehir değiştir, Gizlilik Politikası, KVKK Aydınlatma Metni, Kullanım Koşulları, uygulama sürümü.
- **Giriş yapmamışsa:** "Google ile Devam Et" ve "E-posta ile Giriş / Kayıt".
- **Giriş yapmışsa:** Kaydedilen ilanlar (yalnızca hâlâ aktif olanlar listelenir), **"İşletme Hesabı Başvurusu"** / **"Başvurum İncelemede"** / **"İşletme Panelim"** (duruma göre tek buton), Çıkış Yap, **Hesabımı Sil** (onay diyaloglu, `delete_my_account`).
- Admin ise ek olarak **"Moderasyon"** girişi görünür.

### Kurumsal Akış

**6. Kurumsal Başvuru**
- Alanlar: kurum adı, kategori, ilçe, telefon, WhatsApp (opsiyonel, "telefonla aynı" kutucuğu), Google Haritalar linki (opsiyonel), Instagram (opsiyonel), kısa açıklama, logo, **KVKK ve Kullanım Koşulları onay kutusu**.
- Gönderimde `pending` kaydedilir → bilgi kartı: "Başvurunuz incelemede, onaylandığında ilan yayınlayabilirsiniz (genellikle 24 saat içinde)."
- `rejected` ise ret nedeni gösterilir, form düzenlenip tekrar gönderilebilir.

**7. İlan Yayınla / Düzenle** (yalnızca `approved`)
- Tür seçimi, fotoğraf (otomatik sıkıştırma), başlık, açıklama, ilçe (varsayılan işletme ilçesi).
- Türe göre alanlar:
  - Kampanya: bitiş tarihi (zorunlu, max 14 gün).
  - Etkinlik: başlangıç tarih/saati (zorunlu), bitiş saati (opsiyonel), yer adı + harita linki (opsiyonel, boşsa işletme konumu), giriş: Ücretsiz / Ücretli + tutar.
  - İş İlanı: çalışma tipi (Tam Zamanlı / Part-time / Günlük), ücret/not, bitiş tarihi (zorunlu, max 30 gün, varsayılan 14 gün).
- Alan doğrulamaları istemcide ve DB'de birebir aynı kurallarla.
- Aynı ekran **Düzenle** ve **Kopyala ve Yeniden Yayınla** (süresi dolmuş ilanı ön doldurarak) modlarında da kullanılır.
- Aktif ilan limiti göstergesi: "3/5 aktif ilan".

**8. İşletme Paneli**
- Sekmeler: **Yayında** · **Biten / Kapatılan**.
- Her ilanda: görüntülenme, WhatsApp / Arama / Yol tarifi / Paylaşım tıklama sayıları, kalan süre.
- Aksiyonlar: **Düzenle**, **Yayından Kaldır** (`closed`), **Kopyala ve Yeniden Yayınla**, üstte **Yeni İlan** ve **Profili Düzenle**.
- `removed` ilanlarda "Topluluk kuralları nedeniyle kaldırıldı" etiketi.

### Admin

**9. Moderasyon** (yalnızca `role = 'admin'`)
- **Bekleyen Başvurular:** detay, telefon/Instagram/harita linklerini açma, **Onayla** / **Reddet (neden zorunlu)**.
- **Şikayetler:** açık şikayetler ilanla birlikte; **İlanı Kaldır** (`removed` + şikayet `resolved`) / **Yok Say** (`dismissed`).
- Hayalet işletme oluşturma ve sahibine devir MVP'de **Supabase Studio** üzerinden yapılır (README'de adım adım anlatılır).

---

## 7. Klasör Mimarisi

```
lib/
  main.dart
  app/                 # MaterialApp, tema, GoRouter
  core/
    config/            # env okuma
    supabase/          # client provider
    notifications/     # FCM servis katmanı
    utils/             # tarih/süre formatlama, url launcher yardımcıları, görsel sıkıştırma
    widgets/           # ortak bileşenler (boş durum, hata, skeleton, rozetler)
  features/
    cities/            # data / domain / presentation
    feed/              # keşfet + ilan detayı
    business/          # işletme profili, başvuru, ilan yayınla, panel
    profile/           # auth, kaydedilenler, ayarlar, hesap silme
    admin/             # moderasyon
supabase/
  migrations/001_initial_schema.sql
  seed.sql
docs/
  MVP_SPEC.md
  privacy_policy.md    # GitHub Pages ile yayınlanabilir
env.example.json
README.md
```

Her feature içinde `data/` (repository + Supabase sorguları), `domain/` (modeller — `freezed` + `json_serializable`), `presentation/` (ekranlar + Riverpod provider'ları).

---

## 8. Google Play Yayın Kontrol Listesi

- [ ] **Gizlilik politikası URL'si** (GitHub Pages yeterli) ve **KVKK aydınlatma metni**.
- [ ] **Veri güvenliği (Data Safety) formu**: e-posta, ad, fotoğraflar, uygulama etkileşimleri, kilitlenme kayıtları.
- [ ] **Hesap silme**: uygulama içinden + web üzerinden talep edilebilen bir URL.
- [ ] **UGC politikası**: şikayet mekanizması, moderasyon, kullanım koşullarında yasaklı içerik tanımı (yanıltıcı kampanya, ayrımcı iş ilanı vb.).
- [ ] Android 11+ için `AndroidManifest.xml` içinde `url_launcher` `<queries>` blokları (`https`, `tel`, `whatsapp`).
- [ ] Android 13+ `POST_NOTIFICATIONS` izni.
- [ ] Play'in güncel zorunlu **target API seviyesi**.
- [ ] **Google Sign-In SHA-1**: hem upload anahtarının hem de **Play App Signing** anahtarının SHA-1'i Firebase/Google Cloud'a eklenmeli (en sık yapılan hata).
- [ ] İçerik derecelendirme anketi.
- [ ] Yeni **kişisel** geliştirici hesaplarında production öncesi **kapalı test zorunluluğu** (güncel kural: en az 12 test kullanıcısı, 14 gün) — takvime şimdiden ekleyin.

---

## 9. Kodlama Kuralları
- `flutter analyze` sıfır uyarı; `very_good_analysis` veya `flutter_lints`.
- Tüm metinler tek bir yerde (`lib/core/l10n/` veya `arb`) — ileride çok dil gerekirse kolaylık.
- Hiçbir ekranda TODO veya yarım akış bırakılmaz; her ekranın yükleniyor / boş / hata durumları vardır.
- Gizli anahtar repoya girmez (`env.json`, `google-services.json` `.gitignore`'da).

---

## 10. Aşamalı Teslim Planı

Her aşama sonunda uygulama derlenir, çalışır ve `flutter analyze` temizdir. Bir aşama bitmeden diğerine geçilmez.

| Aşama | İçerik | Kabul kriteri |
|---|---|---|
| **M0 — İskelet** | Flutter projesi, klasör yapısı, tema, GoRouter, env okuma, Supabase client | Boş uygulama açılıyor, Supabase'e bağlanıyor |
| **M1 — Veritabanı** | `001_initial_schema.sql` + `seed.sql` + RLS testleri (`supabase/tests/` altında SQL ile: anon süresi dolmuş ilanı göremez, kullanıcı kendini admin yapamaz, işletme kendini onaylayamaz) | Tüm RLS testleri geçiyor |
| **M2 — Vitrin (salt okunur)** | Ekran 1–4 + paylaş + şikayet | **Bu noktada admin içeriğiyle lansman yapılabilir** |
| **M3 — Kullanıcı** | Auth, Ekran 5, kaydedilenler, bildirim tercihleri, hesap silme | Google + e-posta girişi, hesap silme uçtan uca çalışıyor |
| **M4 — Kurumsal** | Ekran 6–8 | Başvur → (admin onayı) → ilan yayınla → panelde sayaçları gör |
| **M5 — Admin & Yayın** | Ekran 9, Crashlytics, gizlilik metinleri, README, Play kontrol listesi | İmzalı `.aab` üretiliyor, kapalı teste yüklenebilir |

**README.md (Türkçe) içermeli:** Supabase projesi oluşturma, migration ve seed çalıştırma, Storage bucket'ları, Google Sign-In kurulumu (SHA-1'ler dahil), Firebase/FCM kurulumu, `env.json` hazırlama, `flutter run --dart-define-from-file=env.json`, admin kullanıcı atama (SQL), hayalet işletme oluşturma ve devretme, release build alma.

---

## 11. Faz 2 Fikirleri (MVP'ye ALINMAYACAK)
- Supabase Edge Function ile otomatik / günlük özet bildirimi ("Bu hafta sonu Çanakkale'de 8 etkinlik").
- İlan için web önizleme sayfası + deep link (paylaşılan link uygulamayı açsın).
- İşletme takip etme ve takip edilen işletmeden bildirim.
- Metin araması.
- **Gelir modeli:** "Öne Çıkar" ilanı, işletme abonelikleri. Uygulama içinde dijital hizmet satışı Google Play Billing gerektirir; başlangıçta satışın uygulama dışında (fatura/web) yapılması daha basittir.
- Web tabanlı admin paneli, çoklu yetkili kurumsal hesaplar, yeni şehirlerin açılması.

---

## Ek: v1'e Göre Yapılan Değişiklikler (Özet)
1. **Güvenlik:** Rol yükseltme ve işletmenin kendini onaylaması açıkları trigger'larla kapatıldı; `business` rolü kaldırıldı (türetiliyor).
2. **Sahiplik RLS'i:** İşletme sahibi kendi süresi dolmuş/kapalı ilanlarını ve bekleyen başvurusunu görebiliyor (v1'deki tek SELECT politikası paneli bozardı).
3. **`expired` durumu kaldırıldı:** Süre her zaman `expires_at` ile hesaplanıyor; cron gerekmiyor.
4. **Etkinlik tarihi gerçek kolon** (`event_start_at`): sıralama ve "Bugün / Hafta sonu" filtresi için.
5. **Kurumlar / kulüpler / STK** kategorileri eklendi; WhatsApp ve harita opsiyonel oldu.
6. **Admin moderasyon ekranı**, **şikayet**, **hesap silme**, **paylaş** eklendi (ilk üçü Play politikası gereği zorunlu).
7. **Bildirimler** girişsiz çalışıyor, `fcm_token` kaldırıldı, gönderim MVP'de manuel.
8. **Sayaçlar** aksiyon bazında ayrıldı (WhatsApp / Arama / Yol tarifi / Paylaşım) — işletmeye daha anlamlı rapor.
9. **Spam koruması:** aktif ilan limiti, süre kısıtları DB'de, oturum başına görüntülenme sayımı.
10. **Play yayın kontrol listesi** ve **aşamalı teslim planı** eklendi.
