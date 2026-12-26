/// Uygulamadaki tüm Türkçe arayüz metinleri tek merkezde toplanır.
/// Türkiye geneli 81 il şehir etkinlikleri ve topluluk/etkinlik grupları platformu.
abstract final class AppStrings {
  static const String appName = 'Locale';
  static const String appTagline =
      'Türkiye\'nin 81 ilindeki şehir etkinlikleri ve topluluk duyuruları tek yerde.';

  // Navigasyon
  static const String navDiscover = 'Keşfet';
  static const String navSaved = 'Kaydedilenler';
  static const String navBusiness = 'Topluluk';
  static const String navProfile = 'Profil';

  // Şehir seçimi
  static const String selectCityTitle = 'Şehrini Seç';
  static const String selectCitySubtitle =
      'Kayıt olmadan Türkiye\'nin 81 ilindeki etkinlikleri ve topluluk duyurularını keşfet.';
  static const String comingSoon = 'Yakında';
  static const String activeCityBadge = 'Aktif';
  static const String changeCity = 'Şehir Değiştir';

  // Keşfet akışı
  static const String allDistricts = 'Tümü';
  static const String emptyFeedTitle = 'Bu filtrede şu an paylaşım yok';
  static const String emptyFeedSubtitle =
      'Başka bir ilçe seçebilir ya da kendi etkinlik grubunun duyuru ve aktivitelerini ücretsiz paylaşabilirsin.';
  static const String emptyFeedBusinessCta =
      'Etkinlik grubun mu var? Topluluk hesabı aç';

  // Detay & aksiyonlar
  static const String whatsappCta = 'WhatsApp';
  static const String callCta = 'Ara';
  static const String directionsCta = 'Yol Tarifi';
  static const String shareCta = 'Paylaş';
  static const String reportCta = 'Şikayet Et';
  static const String saveAction = 'Kaydet';
  static const String savedAction = 'Kaydedildi';
  static const String loginRequiredToSave =
      'Etkinlikleri ve duyuruları kaydetmek için giriş yapmalısın.';

  // Profil & Auth
  static const String profileTitle = 'Profil & Kaydedilenler';
  static const String signInPromptTitle = 'Hesabınla daha fazlasını yap';
  static const String signInPromptBody =
      'Etkinlikleri kaydet, topluluklara katıl veya kendi etkinlik grubunu oluştur.';
  static const String continueWithGoogle = 'Google ile Devam Et';
  static const String continueWithEmail = 'E-posta ile Giriş / Kayıt';
  static const String signOut = 'Çıkış Yap';
  static const String deleteAccount = 'Hesabımı Sil';
  static const String deleteAccountConfirmTitle =
      'Hesabını silmek istiyor musun?';
  static const String deleteAccountConfirmBody =
      'Bu işlem geri alınamaz. Profilin, kaydettiğin paylaşımlar, topluluk üyeliklerin ve varsa topluluk hesabın kalıcı olarak silinir.';

  // Bildirim tercihleri
  static const String notificationsSectionTitle = 'Bildirim Tercihleri';
  static const String notificationsSectionSubtitle =
      'Haftalık seçilmiş etkinlik ve topluluk duyuruları için ilgilendiğin kategorileri aç.';
  static const String notificationsUnavailable =
      'Bildirim servisi bu derlemede aktif değil (Firebase yapılandırması bekleniyor).';

  // Topluluk / Etkinlik Grubu Paneli
  static const String applyBusinessCta = 'Topluluk / Grup Hesabı Başvurusu';
  static const String applicationPendingCta = 'Topluluk Başvurum İncelemede';
  static const String applicationRejectedCta =
      'Başvurumu Düzenle ve Tekrar Gönder';
  static const String myBusinessDashboardCta = 'Topluluk Panelim';
  static const String adminModerationCta = 'Yönetici Moderasyon Paneli';

  // Yasal
  static const String legalSectionTitle = 'Yasal ve Hakkında';
  static const String privacyPolicy = 'Gizlilik Politikası';
  static const String kvkkNotice = 'KVKK Aydınlatma Metni';
  static const String termsOfUse = 'Kullanım Koşulları';

  // Genel durumlar
  static const String retry = 'Tekrar Dene';
  static const String cancel = 'Vazgeç';
  static const String confirm = 'Onayla';
  static const String save = 'Kaydet';
  static const String genericError =
      'Bir şeyler ters gitti. İnternet bağlantını kontrol edip tekrar dene.';
}
