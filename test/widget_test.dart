import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:locale/app/theme.dart';
import 'package:locale/core/widgets/setup_required_screen.dart';
import 'package:locale/features/feed/domain/feed_post.dart';
import 'package:locale/features/feed/presentation/widgets/post_card.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('SetupRequiredScreen kurulum talimatını gösterir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const SetupRequiredScreen(),
      ),
    );

    expect(find.text('Supabase Kurulumu Gerekli'), findsOneWidget);
    expect(
      find.text('flutter run --dart-define-from-file=env.json'),
      findsOneWidget,
    );
  });

  testWidgets('PostCard iş ilanı kapak, rozet ve detaylarını gösterir', (
    tester,
  ) async {
    final now = DateTime.now().toUtc();
    final jobPost = FeedPost(
      id: 'post-1',
      businessId: 'biz-1',
      cityId: 'canakkale',
      cityName: 'Çanakkale',
      district: 'Merkez',
      type: 'job',
      title: 'Part-Time Barista',
      description: 'Esnek vardiya ile öğrenci dostu çalışma ortamı.',
      status: 'active',
      startsAt: now.subtract(const Duration(hours: 2)),
      expiresAt: now.add(const Duration(days: 5)),
      meta: const {
        'work_type': 'part_time',
        'salary_text': 'Saatlik + bahşiş',
      },
      createdAt: now,
      businessName: 'Kordon Kavurma & Kahve',
      businessCategory: 'kafe',
      businessDistrict: 'Merkez',
      businessPhone: '+905551112233',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: PostCard(
            post: jobPost,
            isSaved: false,
            onTap: () {},
            onToggleSave: () {},
          ),
        ),
      ),
    );

    expect(find.text('Part-Time Barista'), findsOneWidget);
    expect(find.text('Part-time'), findsOneWidget);
    expect(find.text('Kafe'), findsOneWidget);
    expect(find.text('Kordon Kavurma & Kahve'), findsOneWidget);
    expect(find.text('Saatlik + bahşiş'), findsOneWidget);
  });
}
