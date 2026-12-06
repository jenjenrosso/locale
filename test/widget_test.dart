import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:locale/app/app.dart';
import 'package:locale/app/theme.dart';
import 'package:locale/core/supabase/supabase_provider.dart';
import 'package:locale/features/feed/domain/feed_post.dart';
import 'package:locale/features/feed/presentation/widgets/post_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('env tanımlı değilken SetupRequiredScreen gösterilir', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const LocaleApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Supabase Kurulumu Gerekli'), findsOneWidget);
  });

  testWidgets('PostCard kampanya, etkinlik ve iş ilanı rozetlerini gösterir', (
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
    expect(find.text('Kordon Kavurma & Kahve'), findsOneWidget);
    expect(find.text('Saatlik + bahşiş'), findsOneWidget);
  });
}
