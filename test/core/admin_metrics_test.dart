import 'package:flutter_test/flutter_test.dart';
import 'package:locale/app/app_mode_provider.dart';
import 'package:locale/features/admin/domain/admin_overview_metrics.dart';

void main() {
  test('AppMode yardımcıları 3 çalışma arayüzünü doğru ayırt eder', () {
    expect(AppMode.individual.isIndividual, isTrue);
    expect(AppMode.individual.isBusiness, isFalse);
    expect(AppMode.individual.isAdmin, isFalse);

    expect(AppMode.business.isBusiness, isTrue);
    expect(AppMode.business.isAdmin, isFalse);

    expect(AppMode.admin.isAdmin, isTrue);
    expect(AppMode.admin.isIndividual, isFalse);
  });

  test('AdminOverviewMetrics toplam aksiyon, dönüşüm ve kuyruk hesabı doğru', () {
    const metrics = AdminOverviewMetrics(
      activePostsCount: 65,
      activeCampaignCount: 3,
      activeEventCount: 60,
      activeJobCount: 2,
      expiredOrClosedPostsCount: 4,
      removedPostsCount: 1,
      totalViews: 200,
      totalWhatsappClicks: 12,
      totalCallClicks: 8,
      totalDirectionsClicks: 15,
      totalShares: 5,
      approvedBusinessesCount: 6,
      ownedApprovedBusinessesCount: 2,
      ghostApprovedBusinessesCount: 4,
      pendingBusinessesCount: 2,
      rejectedBusinessesCount: 0,
      registeredUsersCount: 18,
      openReportsCount: 1,
      resolvedReportsCount: 3,
      autoSyncedActiveEventsCount: 59,
      lastAutoSyncAt: null,
      activePostsByDistrict: {'Merkez': 55, 'Kepez': 10},
      topActivePosts: [],
    );

    expect(metrics.totalActions, 40);
    expect(metrics.conversionRatePercent, closeTo(20.0, 0.001));
    expect(metrics.totalModerationQueue, 3);
  });

  test('AdminOverviewMetrics sıfır görüntülenmede sıfıra bölme yapmaz', () {
    const empty = AdminOverviewMetrics(
      activePostsCount: 0,
      activeCampaignCount: 0,
      activeEventCount: 0,
      activeJobCount: 0,
      expiredOrClosedPostsCount: 0,
      removedPostsCount: 0,
      totalViews: 0,
      totalWhatsappClicks: 0,
      totalCallClicks: 0,
      totalDirectionsClicks: 0,
      totalShares: 0,
      approvedBusinessesCount: 0,
      ownedApprovedBusinessesCount: 0,
      ghostApprovedBusinessesCount: 0,
      pendingBusinessesCount: 0,
      rejectedBusinessesCount: 0,
      registeredUsersCount: 0,
      openReportsCount: 0,
      resolvedReportsCount: 0,
      autoSyncedActiveEventsCount: 0,
      lastAutoSyncAt: null,
      activePostsByDistrict: {},
      topActivePosts: [],
    );

    expect(empty.totalActions, 0);
    expect(empty.conversionRatePercent, 0.0);
    expect(empty.totalModerationQueue, 0);
  });
}
