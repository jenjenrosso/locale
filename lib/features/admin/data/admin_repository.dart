import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/business_categories.dart';
import '../../business/domain/business.dart';
import '../../feed/domain/feed_post.dart';
import '../domain/admin_overview_metrics.dart';
import '../domain/admin_report.dart';

class AdminRepository {
  AdminRepository(this._client);

  final SupabaseClient _client;

  /// Yönetici "Genel Bakış" ekranı için tüm canlı sistem verilerini toplar.
  Future<AdminOverviewMetrics> fetchOverviewMetrics() async {
    final results = await Future.wait<dynamic>([
      _client
          .from('posts')
          .select(
            'id, business_id, title, type, district, status, starts_at, '
            'expires_at, view_count, whatsapp_click_count, call_click_count, '
            'directions_click_count, share_count, meta, created_at, updated_at',
          ),
      _client
          .from('businesses')
          .select('id, name, owner_user_id, verification_status'),
      _client.from('profiles').select('id'),
      _client.from('reports').select('id, status'),
    ]);

    final postRows = (results[0] as List<dynamic>)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final bizRows = (results[1] as List<dynamic>)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final profileRows = results[2] as List<dynamic>;
    final reportRows = (results[3] as List<dynamic>)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final bizNameById = <String, String>{};
    final approvedBizIds = <String>{};
    var ownedApproved = 0;
    var ghostApproved = 0;
    var pendingBiz = 0;
    var rejectedBiz = 0;

    for (final b in bizRows) {
      final id = b['id'] as String;
      bizNameById[id] = (b['name'] as String?) ?? 'Kurum';
      final status = b['verification_status'] as String? ?? 'pending';
      if (status == 'approved') {
        approvedBizIds.add(id);
        if (b['owner_user_id'] == null) {
          ghostApproved++;
        } else {
          ownedApproved++;
        }
      } else if (status == 'pending') {
        pendingBiz++;
      } else if (status == 'rejected') {
        rejectedBiz++;
      }
    }

    final nowUtc = DateTime.now().toUtc();
    var activePosts = 0;
    var activeCampaigns = 0;
    var activeEvents = 0;
    var activeAnnouncements = 0;
    var activeJobs = 0;
    var expiredOrClosed = 0;
    var removed = 0;

    var totalViews = 0;
    var totalWhatsapp = 0;
    var totalCalls = 0;
    var totalDirections = 0;
    var totalShares = 0;

    var autoSyncedActive = 0;
    DateTime? lastAutoSyncAt;
    final districtCounts = <String, int>{};
    final activePostCandidates = <AdminTopPost>[];

    for (final p in postRows) {
      final status = p['status'] as String? ?? 'active';
      final businessId = p['business_id'] as String? ?? '';
      final startsAt = DateTime.tryParse(p['starts_at'] as String? ?? '')?.toUtc();
      final expiresAt = DateTime.tryParse(p['expires_at'] as String? ?? '')?.toUtc();
      final createdAt = DateTime.tryParse(p['created_at'] as String? ?? '')?.toUtc();
      final updatedAt = DateTime.tryParse(p['updated_at'] as String? ?? '')?.toUtc();

      final views = (p['view_count'] as num?)?.toInt() ?? 0;
      final wa = (p['whatsapp_click_count'] as num?)?.toInt() ?? 0;
      final calls = (p['call_click_count'] as num?)?.toInt() ?? 0;
      final dirs = (p['directions_click_count'] as num?)?.toInt() ?? 0;
      final shares = (p['share_count'] as num?)?.toInt() ?? 0;

      totalViews += views;
      totalWhatsapp += wa;
      totalCalls += calls;
      totalDirections += dirs;
      totalShares += shares;

      final meta = p['meta'] is Map
          ? Map<String, dynamic>.from(p['meta'] as Map)
          : const <String, dynamic>{};
      final sourceUrl = (meta['source_url'] as String?)?.trim();
      final isAutoSynced = sourceUrl != null && sourceUrl.isNotEmpty;

      if (isAutoSynced) {
        final ts = updatedAt ?? createdAt;
        if (ts != null &&
            (lastAutoSyncAt == null || ts.isAfter(lastAutoSyncAt))) {
          lastAutoSyncAt = ts;
        }
      }

      final isCurrentlyActive = status == 'active' &&
          approvedBizIds.contains(businessId) &&
          (startsAt == null || !startsAt.isAfter(nowUtc)) &&
          (expiresAt != null && expiresAt.isAfter(nowUtc));

      if (status == 'removed') {
        removed++;
      } else if (!isCurrentlyActive) {
        expiredOrClosed++;
      } else {
        activePosts++;
        final postType = PostType.fromValue(p['type'] as String?);
        switch (postType) {
          case PostType.campaign:
            activeCampaigns++;
          case PostType.event:
            activeEvents++;
          case PostType.announcement:
            activeAnnouncements++;
          case PostType.job:
            activeJobs++;
        }

        if (isAutoSynced) {
          autoSyncedActive++;
        }

        final district = (p['district'] as String? ?? 'Merkez').trim();
        districtCounts[district] = (districtCounts[district] ?? 0) + 1;

        activePostCandidates.add(
          AdminTopPost(
            id: p['id'] as String,
            title: (p['title'] as String? ?? '').trim(),
            businessName: bizNameById[businessId] ?? 'Kurum',
            postType: postType,
            district: district,
            viewCount: views,
            totalActions: wa + calls + dirs + shares,
            isAutoSynced: isAutoSynced,
          ),
        );
      }
    }

    // İlçeleri aktif ilan sayısına göre azalan sırala.
    final sortedDistrictEntries = districtCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedDistrictMap = <String, int>{
      for (final e in sortedDistrictEntries) e.key: e.value,
    };

    // En yüksek etkileşimli ilk 5 aktif ilanı seç.
    activePostCandidates.sort((a, b) {
      final scoreA = a.totalActions * 5 + a.viewCount;
      final scoreB = b.totalActions * 5 + b.viewCount;
      if (scoreB != scoreA) return scoreB.compareTo(scoreA);
      return a.title.compareTo(b.title);
    });

    var openReports = 0;
    var resolvedReports = 0;
    for (final r in reportRows) {
      final st = r['status'] as String? ?? 'open';
      if (st == 'open') {
        openReports++;
      } else {
        resolvedReports++;
      }
    }

    return AdminOverviewMetrics(
      activePostsCount: activePosts,
      activeCampaignCount: activeCampaigns,
      activeEventCount: activeEvents,
      activeAnnouncementCount: activeAnnouncements,
      activeJobCount: activeJobs,
      expiredOrClosedPostsCount: expiredOrClosed,
      removedPostsCount: removed,
      totalViews: totalViews,
      totalWhatsappClicks: totalWhatsapp,
      totalCallClicks: totalCalls,
      totalDirectionsClicks: totalDirections,
      totalShares: totalShares,
      approvedBusinessesCount: ownedApproved + ghostApproved,
      ownedApprovedBusinessesCount: ownedApproved,
      ghostApprovedBusinessesCount: ghostApproved,
      pendingBusinessesCount: pendingBiz,
      rejectedBusinessesCount: rejectedBiz,
      registeredUsersCount: profileRows.length,
      openReportsCount: openReports,
      resolvedReportsCount: resolvedReports,
      autoSyncedActiveEventsCount: autoSyncedActive,
      lastAutoSyncAt: lastAutoSyncAt,
      activePostsByDistrict: sortedDistrictMap,
      topActivePosts: activePostCandidates.take(5).toList(),
    );
  }

  Future<List<Business>> fetchPendingBusinesses() async {
    final rows = await _client
        .from('businesses')
        .select()
        .eq('verification_status', 'pending')
        .order('created_at', ascending: true);

    return (rows as List<dynamic>)
        .map((row) => Business.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<List<Business>> fetchAllBusinesses() async {
    final rows = await _client
        .from('businesses')
        .select()
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((row) => Business.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<List<FeedPost>> fetchAllActivePosts() async {
    final rows = await _client
        .from('feed_posts')
        .select()
        .order('created_at', ascending: false)
        .limit(250);

    return (rows as List<dynamic>)
        .map((row) => FeedPost.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<void> removePost(String postId) async {
    await _client
        .from('posts')
        .update({'status': 'removed'})
        .eq('id', postId);
  }

  /// Yönetici adına sahipsiz (hayalet) resmi kurum veya işletme ekler.
  Future<Business> createGhostBusiness({
    required String cityId,
    required String district,
    required String name,
    required BusinessCategory category,
    required String phone,
    String description = '',
    String? whatsappPhone,
    String? mapsUrl,
    String? instagramHandle,
    String? address,
  }) async {
    String? cleanOptional(String? v) {
      final trimmed = v?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    }

    final payload = <String, dynamic>{
      'owner_user_id': null,
      'city_id': cityId,
      'district': district.trim(),
      'name': name.trim(),
      'description': description.trim(),
      'category': category.value,
      'phone': phone.trim(),
      'whatsapp_phone': cleanOptional(whatsappPhone),
      'maps_url': cleanOptional(mapsUrl),
      'instagram_handle': cleanOptional(instagramHandle)?.replaceFirst('@', ''),
      'address': cleanOptional(address),
      'verification_status': 'approved',
    };

    final row = await _client
        .from('businesses')
        .insert(payload)
        .select()
        .single();

    return Business.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> setCityActive({
    required String cityId,
    required bool isActive,
  }) async {
    await _client
        .from('cities')
        .update({'is_active': isActive})
        .eq('id', cityId);
  }

  Future<void> reviewBusiness({
    required String businessId,
    required bool approve,
    String? rejectionReason,
  }) async {
    await _client.rpc(
      'admin_review_business',
      params: {
        'p_business_id': businessId,
        'p_approve': approve,
        'p_rejection_reason': rejectionReason?.trim(),
      },
    );
  }

  Future<List<AdminReport>> fetchOpenReports() async {
    final rows = await _client
        .from('admin_reports_view')
        .select()
        .eq('status', 'open')
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map(
          (row) => AdminReport.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<void> resolveReport({
    required String reportId,
    required bool removePost,
  }) async {
    await _client.rpc(
      'admin_resolve_report',
      params: {
        'p_report_id': reportId,
        'p_remove_post': removePost,
      },
    );
  }
}
