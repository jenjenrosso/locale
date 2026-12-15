import '../../../core/constants/business_categories.dart';

/// Yönetici "Genel Bakış" ekranında gösterilen en çok etkileşim alan aktif ilan özeti.
class AdminTopPost {
  const AdminTopPost({
    required this.id,
    required this.title,
    required this.businessName,
    required this.postType,
    required this.district,
    required this.viewCount,
    required this.totalActions,
    required this.isAutoSynced,
  });

  final String id;
  final String title;
  final String businessName;
  final PostType postType;
  final String district;
  final int viewCount;
  final int totalActions;
  final bool isAutoSynced;
}

/// Locale Yönetici (3. Arayüz) canlı sistem ve performans özeti.
class AdminOverviewMetrics {
  const AdminOverviewMetrics({
    required this.activePostsCount,
    required this.activeCampaignCount,
    required this.activeEventCount,
    this.activeAnnouncementCount = 0,
    required this.activeJobCount,
    required this.expiredOrClosedPostsCount,
    required this.removedPostsCount,
    required this.totalViews,
    required this.totalWhatsappClicks,
    required this.totalCallClicks,
    required this.totalDirectionsClicks,
    required this.totalShares,
    required this.approvedBusinessesCount,
    required this.ownedApprovedBusinessesCount,
    required this.ghostApprovedBusinessesCount,
    required this.pendingBusinessesCount,
    required this.rejectedBusinessesCount,
    required this.registeredUsersCount,
    required this.openReportsCount,
    required this.resolvedReportsCount,
    required this.autoSyncedActiveEventsCount,
    required this.lastAutoSyncAt,
    required this.activePostsByDistrict,
    required this.topActivePosts,
  });

  final int activePostsCount;
  final int activeCampaignCount;
  final int activeEventCount;
  final int activeAnnouncementCount;
  final int activeJobCount;
  final int expiredOrClosedPostsCount;
  final int removedPostsCount;

  final int totalViews;
  final int totalWhatsappClicks;
  final int totalCallClicks;
  final int totalDirectionsClicks;
  final int totalShares;

  final int approvedBusinessesCount;
  final int ownedApprovedBusinessesCount;
  final int ghostApprovedBusinessesCount;
  final int pendingBusinessesCount;
  final int rejectedBusinessesCount;

  final int registeredUsersCount;
  final int openReportsCount;
  final int resolvedReportsCount;

  final int autoSyncedActiveEventsCount;
  final DateTime? lastAutoSyncAt;

  final Map<String, int> activePostsByDistrict;
  final List<AdminTopPost> topActivePosts;

  int get totalActions =>
      totalWhatsappClicks +
      totalCallClicks +
      totalDirectionsClicks +
      totalShares;

  double get conversionRatePercent =>
      totalViews > 0 ? (totalActions / totalViews) * 100 : 0;

  int get totalModerationQueue => pendingBusinessesCount + openReportsCount;
}
