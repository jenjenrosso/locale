import 'package:intl/intl.dart';

/// Türkiye saat dilimi (`Europe/Istanbul`, yıl boyu kalıcı UTC+3) yardımcıları.
abstract final class DateFormatters {
  static const Duration istanbulOffset = Duration(hours: 3);

  /// UTC veya yerel zamanı Türkiye saatine (UTC+3) çevirir.
  static DateTime toIstanbul(DateTime dt) {
    return dt.toUtc().add(istanbulOffset);
  }

  /// Türkiye saatindeki şu anki zaman.
  static DateTime nowIstanbul() => toIstanbul(DateTime.now());

  /// İstanbul yerel bileşenlerinden (yıl, ay, gün, saat, dakika) gerçek UTC `DateTime` üretir.
  static DateTime fromIstanbulComponents(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
  ]) {
    return DateTime.utc(year, month, day, hour, minute).subtract(istanbulOffset);
  }

  /// Kısa etkinlik etiketi: örn. "Cmt 20:00" veya "14 May 19:30".
  static String formatEventShort(DateTime eventStart) {
    final tr = toIstanbul(eventStart);
    final now = nowIstanbul();
    final diffDays = DateTime.utc(tr.year, tr.month, tr.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;

    final timePart = DateFormat('HH:mm', 'tr_TR').format(tr);
    if (diffDays == 0) return 'Bugün $timePart';
    if (diffDays == 1) return 'Yarın $timePart';
    if (diffDays > 1 && diffDays <= 6) {
      final dayShort = DateFormat('E', 'tr_TR').format(tr);
      return '$dayShort $timePart';
    }
    return '${DateFormat('d MMM', 'tr_TR').format(tr)} $timePart';
  }

  /// Detaylı tarih + saat: örn. "16 Mayıs Cumartesi, 20:00".
  static String formatFullDateTime(DateTime dt) {
    final tr = toIstanbul(dt);
    return DateFormat('d MMMM EEEE, HH:mm', 'tr_TR').format(tr);
  }

  /// Yalnızca tarih: örn. "16 Mayıs 2026".
  static String formatDate(DateTime dt) {
    final tr = toIstanbul(dt);
    return DateFormat('d MMMM y', 'tr_TR').format(tr);
  }

  /// Kalan süre rozeti: örn. "Bugün bitiyor", "Son 2 gün", "12 gün kaldı".
  static String formatRemaining(DateTime expiresAt) {
    final now = DateTime.now().toUtc();
    final diff = expiresAt.toUtc().difference(now);
    if (diff.isNegative) return 'Süresi doldu';
    if (diff.inHours < 1) {
      final mins = diff.inMinutes.clamp(1, 59);
      return 'Son $mins dk';
    }
    if (diff.inHours < 24) {
      final expTr = toIstanbul(expiresAt);
      final nowTr = toIstanbul(now);
      if (expTr.day == nowTr.day && expTr.month == nowTr.month) {
        return 'Bugün bitiyor';
      }
      return 'Son ${diff.inHours} saat';
    }
    final days = (diff.inHours / 24).ceil();
    if (days <= 3) return 'Son $days gün';
    return '$days gün kaldı';
  }

  /// Bugünün (İstanbul) başlangıç ve bitiş UTC aralığını döndürür.
  static ({DateTime start, DateTime end}) todayRangeUtc() {
    final now = nowIstanbul();
    final start = fromIstanbulComponents(now.year, now.month, now.day, 0, 0);
    final end = start.add(const Duration(days: 1));
    return (start: start, end: end);
  }

  /// Bu hafta sonunun (Cumartesi 00:00 – Pazartesi 00:00, İstanbul) UTC aralığı.
  static ({DateTime start, DateTime end}) thisWeekendRangeUtc() {
    final now = nowIstanbul();
    final daysUntilSaturday =
        now.weekday == DateTime.sunday ? -1 : DateTime.saturday - now.weekday;
    final saturdayDate = DateTime.utc(now.year, now.month, now.day)
        .add(Duration(days: daysUntilSaturday));
    final start = fromIstanbulComponents(
      saturdayDate.year,
      saturdayDate.month,
      saturdayDate.day,
      0,
      0,
    );
    final end = start.add(const Duration(days: 2));
    return (start: start, end: end);
  }
}
