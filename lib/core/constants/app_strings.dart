/// Uygulamadaki tüm Türkçe arayüz metinleri tek merkezde toplanır.
/// İleride çoklu dil (ARB) gerekirse bu yapı doğrudan dönüştürülebilir.
abstract final class AppStrings {
  static const String appName = 'Locale';
  static const String appTagline =
      'Şehrindeki kampanyalar, etkinlikler ve yerel iş ilanları tek yerde.';

  // Navigasyon
  static const String navDiscover = 'Keşfet';
  static const String navSaved = 'Kaydedilenler';
  static const String navBusiness = 'İşletme';
  static const String navProfile = 'Profil';

  // Şehir seçimi
  static const String selectCityTitle = 'Şehrini Seç';
  static const String selectCitySubtitle =
      'Kayıt olmadan şehrinde bugün ve bu hafta olup bitenleri keşfet.';
  static const String comingSoon = 'Yakında';
  static const String activeCityBadge = 'Aktif';
  static const String changeCity = 'Şehir Değiştir';

  // Keşfet akışı
  static const String allDistricts = 'Tümü';
  static const String emptyFeedTitle = 'Bu filtrede şu an ilan yok';
  static const String emptyFeedSubtitle =
      'Başka bir ilçe seçebilir ya da kendi işletmenin fırsatını ücretsiz paylaşabilirsin.';
  static const String emptyFeedBusinessCta = 'İşletmen mi var? Ücretsiz ilan ver';

  // İlan detayı & aksiyonlar
  static const String whatsappCta = 'WhatsApp';
  static const String callCta = 'Ara';
  static const String directionsCta = 'Yol Tarifi';
  static const String shareCta = 'Paylaş';
  static const String reportCta = 'Şikayet Et';
  static const String saveAction = 'Kaydet';
  static const String savedAction = 'Kaydedildi';
  static const String loginRequiredToSave =
      'İlanları kaydetmek için giriş yapmalısın.';

  // Profil & Auth
  static const String profileTitle = 'Profil & Kaydedilenler';
  static const String signInPromptTitle = 'Hesabınla daha fazlasını yap';
  static const String signInPromptBody =
      'İlanları kaydet, kurumsal hesap başvurusu yap ve ilanlarını yönet.';
  static const String continueWithGoogle = 'Google ile Devam Et';
  static const String continueWithEmail = 'E-posta ile Giriş / Kayıt';
  static const String signOut = 'Çıkış Yap';
  static const String deleteAccount = 'Hesabımı Sil';
  static const String deleteAccountConfirmTitle = 'Hesabını silmek istiyor musun?';
  static const String deleteAccountConfirmBody =
      'Bu işlem geri alınamaz. Profilin, kaydettiğin ilanlar ve varsa kurumsal hesabın ile tüm ilanların kalıcı olarak silinir.';

  // Bildirim tercihleri
  static const String notificationsSectionTitle = 'Bildirim Tercihleri';
  static const String notificationsSectionSubtitle =
      'Haftalık seçilmiş duyurular için yalnızca ilgilendiğin kategorileri aç.';
  static const String notificationsUnavailable =
      'Bildirim servisi bu derlemede aktif değil (Firebase yapılandırması bekleniyor).';

  // Kurumsal
  static const String applyBusinessCta = 'Kurumsal Hesap Başvurusu';
  static const String applicationPendingCta = 'Başvurum İncelemede';
  static const String applicationRejectedCta = 'Başvurumu Düzenle ve Tekrar Gönder';
  static const String myBusinessDashboardCta = 'İşletme Panelim';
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
