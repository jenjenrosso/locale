import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:locale/core/utils/date_formatters.dart';
import 'package:locale/core/utils/external_launcher.dart';
import 'package:locale/core/utils/validators.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
  });

  group('ExternalLauncher.normalizeTurkishWhatsAppNumber', () {
    test('0555 formatını 90555 formatına çevirir', () {
      expect(
        ExternalLauncher.normalizeTurkishWhatsAppNumber('0555 123 45 67'),
        '905551234567',
      );
    });

    test('+90 formatını temiz rakam dizisine çevirir', () {
      expect(
        ExternalLauncher.normalizeTurkishWhatsAppNumber('+90 (532) 111-22-33'),
        '905321112233',
      );
    });

    test('başında sıfır olmayan 10 haneli 5xx numarasını 90 ile başlatır', () {
      expect(
        ExternalLauncher.normalizeTurkishWhatsAppNumber('544 987 65 43'),
        '905449876543',
      );
    });
  });

  group('DateFormatters', () {
    test('UTC zamanı İstanbul (+3) saatine dönüştürür', () {
      final utc = DateTime.utc(2026, 5, 16, 17, 0);
      final tr = DateFormatters.toIstanbul(utc);
      expect(tr.hour, 20);
      expect(tr.day, 16);
    });

    test('geçmiş tarih için Süresi doldu döndürür', () {
      final past = DateTime.now().subtract(const Duration(minutes: 5));
      expect(DateFormatters.formatRemaining(past), 'Süresi doldu');
    });

    test('2 gün kalan tarih için Son 2 gün döndürür', () {
      final soon = DateTime.now().add(const Duration(hours: 40));
      expect(DateFormatters.formatRemaining(soon), 'Son 2 gün');
    });

    test('hafta sonu aralığı 48 saattir', () {
      final range = DateFormatters.thisWeekendRangeUtc();
      expect(range.end.difference(range.start), const Duration(days: 2));
    });
  });

  group('Validators', () {
    test('geçerli telefon numaralarını kabul eder, kısa olanları reddeder', () {
      expect(Validators.phone('0555 123 45 67'), isNull);
      expect(Validators.phone('+905321112233'), isNull);
      expect(Validators.phone('12345'), isNotNull);
      expect(Validators.phone('', required: false), isNull);
    });

    test('isteğe bağlı HTTP/HTTPS URL kontrolü doğru çalışır', () {
      expect(Validators.optionalHttpUrl(''), isNull);
      expect(
        Validators.optionalHttpUrl('https://maps.google.com/?q=40.15,26.41'),
        isNull,
      );
      expect(Validators.optionalHttpUrl('maps.google.com'), isNotNull);
    });

    test('e-posta ve şifre doğrulaması çalışır', () {
      expect(Validators.email('test@example.com'), isNull);
      expect(Validators.email('gecersiz'), isNotNull);
      expect(Validators.password('123456'), isNull);
      expect(Validators.password('123'), isNotNull);
    });
  });
}
