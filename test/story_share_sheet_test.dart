import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:locale/app/theme.dart';
import 'package:locale/features/feed/domain/feed_post.dart';
import 'package:locale/features/feed/presentation/widgets/story_share_sheet.dart';
import 'package:material_ui/material_ui.dart';

FeedPost _sampleEventPost({
  String cityName = 'İzmir',
  String district = 'Konak',
  String title = 'Seninle Evlenir Miyim?',
  String? locationName = 'Ahmed Adnan Saygun Sanat Merkezi',
  String? priceType = 'paid',
  String? priceText = '750 TL\'den başlayan',
}) {
  final now = DateTime.utc(2027, 1, 8, 16, 0);
  return FeedPost(
    id: 'post-story-12345678',
    businessId: 'biz-1',
    cityId: 'izmir',
    cityName: cityName,
    district: district,
    type: 'event',
    title: title,
    description: 'İki perde komedi tiyatro oyunu.',
    imageUrl: null,
    status: 'active',
    startsAt: now.subtract(const Duration(days: 5)),
    expiresAt: now.add(const Duration(hours: 3)),
    eventStartAt: now,
    meta: {
      'location_name': ?locationName,
      'price_type': ?priceType,
      'price_text': ?priceText,
    },
    createdAt: now.subtract(const Duration(days: 5)),
    businessName: 'İzmir Kültür & Etkinlik Rehberi',
    businessCategory: 'event_venue',
    businessDistrict: district,
    businessPhone: '02320000000',
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('StoryCardCanvas renders all 3 styles without overflow', (
    tester,
  ) async {
    final post = _sampleEventPost(
      cityName: 'İzmir',
      title:
          'Uluslararası Çok Uzun Başlıklı Kültür Sanat ve Müzik Festivali Özel Gala Gecesi',
    );

    for (final style in StoryCardStyle.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.individual(),
          home: Scaffold(
            body: Center(
              child: FittedBox(
                child: StoryCardCanvas(post: post, style: style),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('İZMİR'), findsWidgets);
      expect(find.textContaining('8 Ocak Cuma • 19:00'), findsOneWidget);
      expect(
        find.textContaining('Ahmed Adnan Saygun Sanat Merkezi'),
        findsOneWidget,
      );
      expect(find.text('750 TL\'den başlayan'), findsOneWidget);
    }
  });

  testWidgets('showStoryShareSheet switches styles and triggers text share', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.62;
    addTearDown(tester.view.reset);

    var textShared = false;
    final post = _sampleEventPost(
      cityName: 'Çanakkale',
      district: 'Kepez',
      locationName: 'Kepez Turhan Mildon Kültür ve Sanat Merkezi',
      priceType: 'free',
      priceText: null,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.individual(),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showStoryShareSheet(
                  context: context,
                  post: post,
                  onShareText: () async {
                    textShared = true;
                  },
                ),
                child: const Text('Open Share'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Share'));
    await tester.pumpAndSettle();

    expect(find.text('Hikaye Kartı Paylaş'), findsOneWidget);
    expect(find.text('Klasik'), findsOneWidget);
    expect(find.text('Editorial'), findsOneWidget);
    expect(find.text('Gece Camı'), findsOneWidget);
    expect(find.text('Ücretsiz'), findsOneWidget);
    expect(find.textContaining('ÇANAKKALE • ETKİNLİK'), findsOneWidget);

    await tester.tap(find.text('Editorial'));
    await tester.pumpAndSettle();
    expect(find.text('ÇANAKKALE'), findsWidgets);

    await tester.tap(find.text('Gece Camı'));
    await tester.pumpAndSettle();
    expect(find.textContaining('locale uygulamasında keşfet'), findsOneWidget);

    await tester.tap(find.text('Metin & Link Olarak Paylaş'));
    await tester.pumpAndSettle();
    expect(textShared, isTrue);
  });
}
