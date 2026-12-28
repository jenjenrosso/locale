# Locale — Google Play Yayın & Veri Güvenliği Rehberi

Bu rehber **Locale (`com.jenjenrosso.locale`)** uygulamasının Google Play Console kurulumu, kapalı test (12 test kullanıcısı × 14 gün) ve genel yayın adımları için hazırlanmıştır.

---

## 1. İmzalı Release Anahtarı (Firebase'e Eklenecek Parmak İzleri)
- **Keystore konumu:** `android/app/upload-keystore.jks` *(Git'e eklenmez — yedekleyin!)*
- **Ayarlar:** `android/key.properties` *(Git'e eklenmez — yedekleyin!)*
- **Firebase → Project settings → Your apps → Locale (`com.jenjenrosso.locale`) → `+ Add fingerprint`:**
  - **Release SHA-1:** `3D:AB:7A:3E:10:7A:36:E6:E9:E0:67:8A:0B:C3:08:3D:FC:09:4B:DC`
  - **Release SHA-256:** `8D:A3:AE:65:32:A2:CB:04:37:2C:87:75:86:72:B6:A8:03:F0:A8:62:7E:9D:D3:9E:33:4E:F1:22:92:AD:FB:FD`
- *(Google Play App Signing etkinleştiğinde, Play Console → Setup → App integrity altındaki **App signing key certificate SHA-1** değerini de aynı şekilde Firebase'e ekleyin.)*

---

## 2. Hazır Yasal Bağlantılar (GitHub Pages)
- **Gizlilik Politikası (Privacy Policy):** `https://jenjenrosso.github.io/locale/privacy_policy`
- **KVKK Aydınlatma Metni:** `https://jenjenrosso.github.io/locale/kvkk`
- **Kullanım Koşulları (Terms):** `https://jenjenrosso.github.io/locale/terms`
- **Hesap Silme (Account Deletion URL):** `https://jenjenrosso.github.io/locale/account_delete`

---

## 3. Hazır Mağaza Görselleri
- **Feature Graphic (`1024×500`):** `assets/store/google_play_banner_crimson_1024x500.png`
- **Tanıtım Videosu (1080p Türkçe Sinematik):** `https://jenjenrosso.github.io/locale/downloads/locale-tanitim-v3-1080p.mp4`
- **Uygulama İkonu:** `assets/icon/locale_logo.png`

---

## 4. Mağaza Metinleri (Store Listing)
- **Uygulama Adı (max 30 karakter):** `Locale — Şehir Etkinlikleri`
- **Kısa Açıklama (max 80 karakter):** `81 ilde konser, tiyatro, ücretsiz etkinlik, fuar ve yerel topluluklar tek yerde.`
- **Kategori:** `Etkinlikler` (Events) veya `Yaşam Tarzı` (Lifestyle)
- **Tam Açıklama:**
  > **Şehir her akşam yeniden başlıyor. Peki senin haberin var mı?**
  >
  > Çoğu zaman bir konser ya da festival bittikten sonra sosyal medyada görsellerini görüp kaçırmış oluyorsun. **Locale** ile Türkiye'nin **81 ilindeki** konser, tiyatro, stand-up, sergi, fuar, spor/maraton ve ücretsiz belediye & gençlik etkinliklerini tek bir temiz akışta keşfet!
  >
  > **Öne Çıkan Özellikler:**
  > • **81 İl Tek Uygulamada:** Konser, tiyatro, sergi, fuar, spor ve ücretsiz şehir etkinlikleri.
  > • **Locale Maps:** Yakınındaki etkinlikleri ve nöbetçi eczaneleri haritada gör, tek dokunuşla yol tarifi al.
  > • **Takvime Ekle & Paylaş:** Beğendiğin etkinliği Google Takvim'e ekle, arkadaşlarınla hemen paylaş.
  > • **Topluluğunu Kur:** Doğa yürüyüşü, bisiklet, pilates veya atölye grubun mu var? Topluluğunu aç, duyurularını paylaş, RSVP topla ve üyelere özel sohbet grubu bağlantısını yönet.
  > • **Hızlı Bildirimler:** Şehrindeki yeni etkinlikler ve takip ettiğin toplulukların duyurularından anında haberdar ol.

---

## 5. Google Play Console — Veri Güvenliği Formu (Data Safety)

Genel sorular:
1. Uygulamanız zorunlu kullanıcı verisi topluyor veya paylaşıyor mu? **Evet (Topluyor)**
2. Veriler aktarım sırasında şifreleniyor mu? **Evet (HTTPS/TLS)**
3. Kullanıcılar verilerinin silinmesini talep edebiliyor mu? **Evet** → URL: `https://jenjenrosso.github.io/locale/account_delete`

Toplanan veri türleri:
| Veri Türü | Toplanıyor | Paylaşılıyor | İsteğe Bağlı | Amaç |
|---|---|---|---|---|
| **Kişisel Bilgiler → Ad** | Evet | Hayır | Evet (yalnızca giriş/toplulukta) | Uygulama işlevselliği, Hesap yönetimi |
| **Kişisel Bilgiler → E-posta adresi** | Evet | Hayır | Evet (yalnızca Google ile girişte) | Uygulama işlevselliği, Hesap yönetimi |
| **Konum → Yaklaşık konum / Kesin konum** | Evet | Hayır | Evet (harita mesafe için) | Uygulama işlevselliği |
| **Fotoğraflar → Kullanıcı fotoğrafları** | Evet | Hayır | Evet (topluluk/etkinlik görseli) | Uygulama işlevselliği |
| **Uygulama Etkinliği → Uygulama içi etkileşimler** | Evet | Hayır | Hayır | Analiz, Uygulama işlevselliği |
| **Uygulama Bilgileri → Çökme günlükleri (Crashlytics)** | Evet | Hayır | Hayır | Analiz, Hata ayıklama |
| **Cihaz veya Diğer Kimlikler (FCM Token)** | Evet | Hayır | Evet (bildirim izniyle) | Uygulama işlevselliği (bildirimler) |

*Üçüncü taraf reklam/pazarlama amaçlı veri paylaşımı yoktur (`Hayır`).*

---

## 6. Kapalı Test & Yayın Sırası
1. Play Console'da **Uygulama Oluştur** → Paket adı: `com.jenjenrosso.locale`
2. **Release → Testing → Closed testing** → imzalı `.aab` dosyasını yükle (`build/app/outputs/bundle/release/app-release.aab`)
3. En az **12 test kullanıcısı** e-posta listesini ekle ve test linkini paylaş
4. **14 gün kesintisiz kapalı test** tamamlandıktan sonra **Production (Genel Yayın)** başvurusu yap.
