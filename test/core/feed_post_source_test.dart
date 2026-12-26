import 'package:flutter_test/flutter_test.dart';
import 'package:locale/features/feed/domain/feed_post.dart';

FeedPost _makePost({
  String description = 'Harika bir etkinlik açıklaması.',
  Map<String, dynamic> meta = const {},
}) {
  final now = DateTime.now().toUtc();
  return FeedPost(
    id: 'post-1',
    businessId: 'biz-1',
    cityId: 'canakkale',
    cityName: 'Çanakkale',
    district: 'Merkez',
    type: 'event',
    title: 'Evgeny Grinko Konseri',
    description: description,
    status: 'active',
    startsAt: now.subtract(const Duration(hours: 1)),
    expiresAt: now.add(const Duration(days: 5)),
    eventStartAt: now.add(const Duration(days: 4)),
    meta: meta,
    createdAt: now,
    businessName: 'Çanakkale Biletli Etkinlikler',
    businessCategory: 'etkinlik_mekani',
    businessDistrict: 'Merkez',
    businessPhone: '02862171000',
  );
}

void main() {
  test('sourceUrl sentetik dedupe fragment (#...) parçasını temizler', () {
    final post = _makePost(
      description:
          'Kategori: Konser. Piyano konseri.\n\nKaynak: Enjoyvent — https://enjoyvent.com/events/evgeny-grinko',
      meta: const {
        'source_url': 'https://enjoyvent.com/events/evgeny-grinko#2026-12-15',
        'source_name': 'Enjoyvent',
        'price_type': 'paid',
      },
    );

    expect(post.sourceUrl, 'https://enjoyvent.com/events/evgeny-grinko');
    expect(post.sourceName, 'Enjoyvent');
    expect(post.sourceHost, 'enjoyvent.com');
    expect(post.displayDescription, 'Kategori: Konser. Piyano konseri.');
  });

  test('meta.source_url yoksa açıklama içindeki URL otomatik yakalanır', () {
    final post = _makePost(
      description:
          'Detaylı program için https://www.canakkale.bel.tr/tr/haber/12176 adresini ziyaret edebilirsiniz.',
    );

    expect(post.sourceUrl, 'https://www.canakkale.bel.tr/tr/haber/12176');
    expect(post.sourceHost, 'canakkale.bel.tr');
    expect(post.sourceName, 'canakkale.bel.tr');
    expect(
      post.displayDescription,
      'Detaylı program için https://www.canakkale.bel.tr/tr/haber/12176 adresini ziyaret edebilirsiniz.',
    );
  });

  test('URL içermeyen ilanda sourceUrl null ve açıklama değişmeden döner', () {
    final post = _makePost(description: 'Ücretsiz açık hava buluşması.');

    expect(post.sourceUrl, isNull);
    expect(post.ticketUrl, isNull);
    expect(post.effectiveTicketUrl, isNull);
    expect(post.isTicketedEvent, isFalse);
    expect(post.sourceName, isNull);
    expect(post.sourceHost, isNull);
    expect(post.displayDescription, 'Ücretsiz açık hava buluşması.');
  });

  test('ticketUrl varsa effectiveTicketUrl doğrudan bilet satış linkini tercih eder', () {
    final post = _makePost(
      meta: const {
        'source_url': 'https://enjoyvent.com/tr/etkinlik/soon#2027-01-09',
        'ticket_url': 'https://www.bubilet.com.tr/etkinlik/soon?ref=locale',
        'price_type': 'paid',
      },
    );

    expect(post.ticketUrl, 'https://www.bubilet.com.tr/etkinlik/soon?ref=locale');
    expect(
      post.effectiveTicketUrl,
      'https://www.bubilet.com.tr/etkinlik/soon?ref=locale',
    );
    expect(post.ticketHost, 'bubilet.com.tr');
    expect(post.isTicketedEvent, isTrue);
  });

  test('Ücretli etkinlikte ticket_url yoksa sourceUrl yedek olarak kullanılır', () {
    final post = _makePost(
      meta: const {
        'source_url': 'https://etkinlik.io/etkinlik/316325/evgeny-grinko',
        'price_type': 'paid',
      },
    );

    expect(post.ticketUrl, isNull);
    expect(
      post.effectiveTicketUrl,
      'https://etkinlik.io/etkinlik/316325/evgeny-grinko',
    );
    expect(post.ticketHost, 'etkinlik.io');
    expect(post.isTicketedEvent, isTrue);
  });
}
