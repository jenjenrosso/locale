# Locale — Çanakkale Pilotlu Yerel Şehir Keşif Uygulaması

Türkiye'de şehir bazlı çalışan, ilk pilot şehri **Çanakkale** olan (çok şehirli genişlemeye hazır) Flutter (Android öncelikli) + Supabase mobil uygulaması.

- **Bireysel kullanıcılar** kayıt zorunluluğu olmadan şehrindeki güncel **Kampanya**, **Etkinlik** ve **Yerel İş İlanları**nı tek akışta keşfeder.
- **Kurumsal hesaplar** (işletmeler, kurumlar, üniversite kulüpleri, STK'lar) başvuru yapıp onaylandıktan sonra ilan yayınlar, istatistiklerini görür ve ilanlarını yönetir.
- **Sıfır bayat içerik:** Süresi geçmiş, kapatılmış veya moderasyonla kaldırılmış ilanlar veritabanı katmanında (RLS + `feed_posts` view) otomatik filtrelenir.

- Ürün ve teknik spesifikasyon: [`docs/MVP_SPEC.md`](docs/MVP_SPEC.md)
- **Yol haritası ve operasyonel rehber:** [`docs/ROADMAP_AND_PLAYBOOK.md`](docs/ROADMAP_AND_PLAYBOOK.md) — *(Kural: Her yeni faz, özellik, şehir ekleme, otomasyon veya sürüm değişikliğinde bu dosya mutlaka güncellenmelidir.)*

---

## 1. Hızlı Başlangıç (Geliştirme Ortamı)

### Gereksinimler
- Flutter (stable) ve Dart SDK
- Bir [Supabase](https://supabase.com) projesi
- (İsteğe bağlı, bildirim & Crashlytics için) Bir [Firebase](https://console.firebase.google.com) projesi
- (İsteğe bağlı, yerel SQL RLS testleri için) Docker

### Kurulum
```bash
flutter pub get
cp env.example.json env.json
```

`env.json` dosyasını kendi Supabase bilgilerinizle doldurun (`env.json` dosyası `.gitignore` içindedir, repoya gönderilmez):

```json
{
  "SUPABASE_URL": "https://PROJE-REF.supabase.co",
  "SUPABASE_ANON_KEY": "YOUR_SUPABASE_ANON_KEY",
  "GOOGLE_WEB_CLIENT_ID": "",
  "APP_STORE_URL": "https://play.google.com/store/apps/details?id=com.jenjenrosso.locale",
  "PRIVACY_POLICY_URL": "https://jenjenrosso.github.io/locale/privacy_policy",
  "KVKK_URL": "https://jenjenrosso.github.io/locale/kvkk",
  "TERMS_URL": "https://jenjenrosso.github.io/locale/terms",
  "ACCOUNT_DELETE_URL": "https://jenjenrosso.github.io/locale/account_delete"
}
```

Uygulamayı çalıştırın:
```bash
flutter run --dart-define-from-file=env.json
```

---

## 2. Supabase Kurulumu ve Migration

1. [Supabase Dashboard](https://supabase.com/dashboard) üzerinden yeni bir proje oluşturun (bölge olarak **Frankfurt / eu-central-1** önerilir).
2. **SQL Editor** ekranını açıp sırasıyla şu iki dosyanın içeriğini çalıştırın:
   1. `supabase/migrations/001_initial_schema.sql` — 6 tablo, indeksler, güvenlik trigger'ları, `feed_posts` ve `admin_reports_view` view'ları, RLS politikaları, RPC fonksiyonları ve `business-logos` / `post-images` Storage bucket'ları.
   2. `supabase/seed.sql` — Çanakkale (aktif) + 3 pasif örnek şehir + 3 örnek onaylı kurum + 6 güncel örnek ilan.
3. **Storage → Buckets** altında `business-logos` ve `post-images` bucket'larının `Public` ve `1 MB` limitli olarak oluştuğunu doğrulayın.
4. **Authentication → URL Configuration** bölümüne `io.locale.app://login-callback` redirect URL'sini ekleyin.

### Yerel RLS ve Güvenlik Testlerini Çalıştırma
Migration, seed ve tüm güvenlik kurallarını (rol yükseltme engeli, kendi kendini onaylama engeli, süresi dolmuş ilan sızıntısı engeli, 5 aktif ilan limiti, hesap silme) gerçek PostgreSQL 16 üzerinde test etmek için:

```bash
./supabase/tests/run_local_rls_tests.sh
```

---

## 3. Admin Kullanıcı Atama ve Hayalet İşletme Yönetimi

### Admin rolü verme (Supabase SQL Editor)
Önce uygulamadan kendi hesabınızla kayıt olun, ardından Supabase SQL Editor'de şu komutu çalıştırın:

```sql
update public.profiles
set role = 'admin'
where email = 'sizin-eposta@ornek.com';
```

Uygulamada **Profil** ekranını yenilediğinizde **Yönetici Moderasyon Paneli** görünecektir.

### Hayalet işletme oluşturma ve sahibine devretme
Lansman öncesi soğuk başlangıcı aşmak için `owner_user_id = null` ve `verification_status = 'approved'` ile kurumsal hesap oluşturup ilan ekleyebilirsiniz (`supabase/seed.sql` içindeki örneklere bakın).

İşletme gerçek sahibi uygulamaya kayıt olduğunda hesabı ona devretmek için:

```sql
update public.businesses
set owner_user_id = (
  select id from public.profiles where email = 'isletme-sahibi@ornek.com'
)
where id = 'ISLETME-UUID';
```

---

## 4. Google Sign-In Kurulumu

1. Google Cloud Console'da **OAuth 2.0 Client ID** oluşturun:
   - **Web application** türünde bir client oluşturun → `Client ID` değerini hem Supabase (**Authentication → Providers → Google**) hem de `env.json` içindeki `GOOGLE_WEB_CLIENT_ID` alanına yazın.
   - **Android** türünde client için `com.jenjenrosso.locale` paket adını ve **SHA-1** parmak izlerini ekleyin.
2. **Önemli (Play Store):** Google Play'e yayınlarken yalnızca yerel upload anahtarınızın SHA-1'ini değil, **Play Console → Kurulum → Uygulama imzalama (Play App Signing)** sayfasındaki **Uygulama imzalama anahtarı sertifikası SHA-1** değerini de Google Cloud / Firebase'e eklemelisiniz.

Debug SHA-1 almak için:
```bash
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
```

---

## 5. Firebase (FCM Bildirimleri & Crashlytics) Kurulumu

Uygulama, `android/app/google-services.json` dosyası olmadan da sorunsuz derlenir ve çalışır (FCM & Crashlytics sessizce pasif kalır). Bildirimleri ve Crashlytics'i etkinleştirmek için:

1. Firebase Console'da proje oluşturup `com.jenjenrosso.locale` paket adıyla Android uygulaması ekleyin.
2. İndirdiğiniz `google-services.json` dosyasını `android/app/google-services.json` konumuna kopyalayın.
   - `android/app/build.gradle.kts` dosyasındaki koşullu yapılandırma, `google-services.json` dosyasını görünce `google-services` ve `firebase-crashlytics` Gradle eklentilerini otomatik olarak devreye alır.
3. Manuel bildirim göndermek için Firebase Console → **Messaging** → yeni kampanya → hedef olarak **Topic** seçin:
   - `canakkale_campaign`
   - `canakkale_event`
   - `canakkale_job`
4. Bildirime tıklanınca belirli bir ilanın açılması için ek veri (Custom data) alanına `post_id: <ILAN_UUID>` ekleyin.

---

## 6. Android İzinleri ve `url_launcher`

`android/app/src/main/AndroidManifest.xml` dosyası aşağıdakileri hazır olarak içerir:
- `INTERNET` ve `POST_NOTIFICATIONS` (Android 13+) izinleri
- Android 11+ için `<queries>` blokları (`https`, `http`, `tel`, `whatsapp`, `geo`, `com.whatsapp`, `com.google.android.apps.maps`, `com.instagram.android`)
- `io.locale.app://login-callback` deep link intent-filter

---

## 7. Release Build (.aab) ve Google Play Yayını

1. Upload keystore oluşturun:
   ```bash
   keytool -genkey -v -keystore ~/locale-upload-key.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias locale
   ```
2. `android/key.properties` dosyası oluşturun (`.gitignore` içindedir):
   ```properties
   storePassword=SIFRENIZ
   keyPassword=SIFRENIZ
   keyAlias=locale
   storeFile=/tam/yol/locale-upload-key.jks
   ```
3. İmzalı App Bundle üretin:
   ```bash
   flutter build appbundle --release --dart-define-from-file=env.json
   ```
   Çıktı: `build/app/outputs/bundle/release/app-release.aab`

4. `docs/` altındaki `privacy_policy.md`, `kvkk.md`, `terms.md` ve `account_delete.md` dosyalarını GitHub Pages ile yayınlayıp iletişim e-postasını güncelleyin.
5. **Kişisel Google Play geliştirici hesapları** için üretim öncesi **kapalı test** (en az 12 test kullanıcısı, 14 gün) zorunluluğunu unutmayın.

---

## 8. Doğrulama Komutları

```bash
# Kod analizi (0 uyarı hedefi)
flutter analyze

# Birim ve widget testleri
flutter test

# Freezed / json_serializable kod üretimi (model değişikliği sonrası)
dart run build_runner build

# Veritabanı RLS ve güvenlik testleri (Docker gerekir)
./supabase/tests/run_local_rls_tests.sh
```
