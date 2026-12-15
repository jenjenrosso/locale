import 'package:material_ui/material_ui.dart';

/// Doğrulanmış ziyaretçi puanlamasında seçilebilen hızlı etiketler (en fazla 3).
enum ReviewTag {
  lezzetli('lezzetli', 'Lezzetli', Icons.restaurant_outlined),
  gulerYuzlu('guler_yuzlu', 'Güler Yüzlü', Icons.sentiment_satisfied_alt_outlined),
  temiz('temiz', 'Temiz', Icons.cleaning_services_outlined),
  uygunFiyat('uygun_fiyat', 'Uygun Fiyat', Icons.payments_outlined),
  hizliServis('hizli_servis', 'Hızlı Servis', Icons.bolt_outlined),
  calismayaUygun('calismaya_uygun', 'Çalışmaya Uygun', Icons.laptop_mac_outlined),
  atmosfer('atmosfer', 'Güzel Atmosfer', Icons.auto_awesome_outlined);

  const ReviewTag(this.value, this.label, this.icon);

  final String value;
  final String label;
  final IconData icon;

  static ReviewTag? fromValue(String? raw) {
    for (final tag in ReviewTag.values) {
      if (tag.value == raw) return tag;
    }
    return null;
  }
}

/// QR kodundan çözülen doğrulanmış işletme check-in bilgisi.
class QrCheckinPayload {
  const QrCheckinPayload({
    required this.businessId,
    required this.qrToken,
  });

  final String businessId;
  final String qrToken;
}

/// Bir işletmenin doğrulanmış ziyaretçi puan özeti.
class BusinessRatingSummary {
  const BusinessRatingSummary({
    required this.reviewCount,
    required this.averageRating,
    required this.tagCounts,
    this.myRating,
    this.myTags = const [],
  });

  /// Yeni işletmeleri tek bir oydan korumak için herkese açık görünüm eşiği.
  static const int minPublicReviewCount = 3;

  final int reviewCount;
  final double averageRating;
  final Map<ReviewTag, int> tagCounts;
  final int? myRating;
  final List<ReviewTag> myTags;

  bool get isPubliclyVisible => reviewCount >= minPublicReviewCount;

  bool get hasMyReview => myRating != null;

  List<MapEntry<ReviewTag, int>> get topTags {
    final entries = tagCounts.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(4).toList();
  }

  static const empty = BusinessRatingSummary(
    reviewCount: 0,
    averageRating: 0,
    tagCounts: <ReviewTag, int>{},
  );
}
