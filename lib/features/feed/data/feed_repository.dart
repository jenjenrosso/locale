import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/business_categories.dart';
import '../../../core/utils/date_formatters.dart';
import '../domain/feed_post.dart';

class FeedRepository {
  FeedRepository(this._client);

  static const int pageSize = 20;

  final SupabaseClient _client;

  Future<List<FeedPost>> fetchFeedPosts({
    required String cityId,
    required PostType type,
    String? district,
    BusinessCategory? businessCategory,
    EventDateFilter eventDateFilter = EventDateFilter.all,
    EventPriceFilter eventPriceFilter = EventPriceFilter.all,
    EventTopicFilter? eventTopicFilter,
    AnnouncementAudienceFilter announcementAudienceFilter =
        AnnouncementAudienceFilter.all,
    WorkType? workType,
    String? searchQuery,
    int page = 0,
  }) async {
    var query = _client
        .from('feed_posts')
        .select()
        .eq('city_id', cityId)
        .eq('type', type.value);

    final q = searchQuery?.trim();
    if (q != null && q.isNotEmpty) {
      final safe = q.replaceAll(',', ' ');
      query = query.or(
        'title.ilike.%$safe%,description.ilike.%$safe%,business_name.ilike.%$safe%',
      );
    }

    if (district != null && district.isNotEmpty) {
      query = query.eq('district', district);
    }

    if (businessCategory != null) {
      query = query.eq('business_category', businessCategory.value);
    }

    if (type == PostType.event) {
      if (eventDateFilter != EventDateFilter.all) {
        final range = eventDateFilter == EventDateFilter.today
            ? DateFormatters.todayRangeUtc()
            : DateFormatters.thisWeekendRangeUtc();
        query = query
            .gte('event_start_at', range.start.toIso8601String())
            .lt('event_start_at', range.end.toIso8601String());
      }
      if (eventPriceFilter.value != null) {
        query = query.filter('meta->>price_type', 'eq', eventPriceFilter.value);
      }
      if (eventTopicFilter != null && eventTopicFilter.keywords.isNotEmpty) {
        final clauses = <String>[];
        for (final kw in eventTopicFilter.keywords) {
          clauses.add('title.ilike.%$kw%');
          clauses.add('description.ilike.%$kw%');
        }
        if (eventTopicFilter == EventTopicFilter.sports) {
          clauses.add('business_category.eq.${BusinessCategory.sporSalonu.value}');
        }
        query = query.or(clauses.join(','));
      }
    }

    if (type == PostType.announcement &&
        announcementAudienceFilter.value != null) {
      query = query.eq('audience', announcementAudienceFilter.value!);
    }

    if (type == PostType.job && workType != null) {
      query = query.filter('meta->>work_type', 'eq', workType.value);
    }

    final from = page * pageSize;
    final to = from + pageSize - 1;

    final orderedQuery = type == PostType.event
        ? query.order('event_start_at', ascending: true)
        : query.order('created_at', ascending: false);

    final rows = await orderedQuery.range(from, to);

    return (rows as List<dynamic>)
        .map((row) => FeedPost.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<FeedPost?> fetchPostById(String postId) async {
    final row = await _client
        .from('feed_posts')
        .select()
        .eq('id', postId)
        .maybeSingle();

    if (row == null) return null;
    return FeedPost.fromJson(Map<String, dynamic>.from(row));
  }

  Future<List<FeedPost>> fetchPostsByBusiness(String businessId) async {
    final rows = await _client
        .from('feed_posts')
        .select()
        .eq('business_id', businessId)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((row) => FeedPost.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<void> incrementView(String postId) async {
    await _client.rpc('increment_post_view', params: {'p_post_id': postId});
  }

  Future<void> incrementAction(String postId, String action) async {
    await _client.rpc(
      'increment_post_action',
      params: {'p_post_id': postId, 'p_action': action},
    );
  }

  Future<void> reportPost({
    required String postId,
    required String reason,
    String note = '',
  }) async {
    await _client.rpc(
      'report_post',
      params: {
        'p_post_id': postId,
        'p_reason': reason,
        'p_note': note.trim(),
      },
    );
  }
}
