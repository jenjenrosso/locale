import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/business_categories.dart';
import '../domain/community_member.dart';
import '../domain/event_rsvp.dart';

/// Topluluk üyelikleri, katılım talepleri ve onay akışları için Supabase katmanı.
class CommunityMembershipRepository {
  CommunityMembershipRepository(this._client);

  final SupabaseClient _client;

  /// Giriş yapmış kullanıcının tüm topluluk üyelik durumları (`businessId -> status`).
  Future<Map<String, CommunityMembershipStatus>> fetchMyMemberships(
    String userId,
  ) async {
    try {
      final rows = await _client
          .from('community_memberships')
          .select('business_id, status')
          .eq('user_id', userId);

      final result = <String, CommunityMembershipStatus>{};
      for (final raw in (rows as List<dynamic>)) {
        final row = Map<String, dynamic>.from(raw as Map);
        final bizId = row['business_id'] as String?;
        if (bizId == null) continue;
        result[bizId] = CommunityMembershipStatus.fromValue(
          row['status'] as String?,
        );
      }
      return result;
    } catch (_) {
      // Migration 006 henüz canlıya alınmadıysa uygulamayı bozmaz.
      return <String, CommunityMembershipStatus>{};
    }
  }

  /// Topluluğa katılır (`open` ise anında `active`, `approval` ise `pending` döner).
  Future<CommunityMembershipStatus> joinCommunity(String businessId) async {
    final res = await _client.rpc(
      'join_community',
      params: {'p_business_id': businessId},
    );
    return CommunityMembershipStatus.fromValue(res as String?);
  }

  /// Topluluktan ayrılır veya bekleyen katılım talebini iptal eder.
  Future<void> leaveCommunity(String businessId) async {
    await _client.rpc(
      'leave_community',
      params: {'p_business_id': businessId},
    );
  }

  /// Topluluk yöneticisi: bekleyen katılım talebini onaylar.
  Future<void> approveMember({
    required String businessId,
    required String userId,
  }) async {
    await _client.rpc(
      'approve_community_member',
      params: {'p_business_id': businessId, 'p_user_id': userId},
    );
  }

  /// Topluluk yöneticisi: bekleyen katılım talebini reddeder.
  Future<void> rejectRequest({
    required String businessId,
    required String userId,
  }) async {
    await _client.rpc(
      'reject_community_request',
      params: {'p_business_id': businessId, 'p_user_id': userId},
    );
  }

  /// Topluluk yöneticisi: aktif bir üyeyi topluluktan çıkarır.
  Future<void> removeMember({
    required String businessId,
    required String userId,
  }) async {
    await _client.rpc(
      'remove_community_member',
      params: {'p_business_id': businessId, 'p_user_id': userId},
    );
  }

  /// Topluluk yöneticisi: katılım modunu (`open` <-> `approval`) günceller.
  Future<void> updateMembershipMode({
    required String businessId,
    required MembershipMode mode,
  }) async {
    await _client.rpc(
      'update_business_membership_mode',
      params: {'p_business_id': businessId, 'p_mode': mode.value},
    );
  }

  /// Tek bir topluluğun aktif üye sayısı.
  Future<int> fetchBusinessMemberCount(String businessId) async {
    try {
      final res = await _client.rpc(
        'get_business_member_count',
        params: {'p_business_id': businessId},
      );
      return (res as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Bir şehirdeki tüm onaylı toplulukların aktif üye sayıları (tek sorguda).
  Future<Map<String, int>> fetchCityMemberCounts(String cityId) async {
    try {
      final rows = await _client.rpc(
        'get_business_member_counts',
        params: {'p_city_id': cityId},
      );
      final out = <String, int>{};
      for (final raw in (rows as List<dynamic>)) {
        final row = Map<String, dynamic>.from(raw as Map);
        final bizId = row['business_id'] as String?;
        if (bizId != null) {
          out[bizId] = (row['member_count'] as num?)?.toInt() ?? 0;
        }
      }
      return out;
    } catch (_) {
      return <String, int>{};
    }
  }

  /// Bir topluluğun şu an yayında olan "Sadece Üyelere" duyuru sayısı (kilitli önizleme için).
  Future<int> fetchMembersOnlyPostCount(String businessId) async {
    try {
      final res = await _client.rpc(
        'get_business_members_only_post_count',
        params: {'p_business_id': businessId},
      );
      return (res as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Topluluk yöneticisinin gördüğü bekleyen talepler + aktif üyeler listesi.
  Future<List<CommunityMember>> fetchMyBusinessMembers(
    String businessId,
  ) async {
    try {
      final rows = await _client.rpc(
        'get_my_business_members',
        params: {'p_business_id': businessId},
      );
      return (rows as List<dynamic>)
          .map(
            (r) => CommunityMember.fromJson(
              Map<String, dynamic>.from(r as Map),
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  // -------------------------------------------------------------------------
  // Faz 1: Etkinlik "Katılıyorum" (RSVP)
  // -------------------------------------------------------------------------

  Future<EventRsvpSummary> fetchEventRsvpSummary(String postId) async {
    try {
      final res = await _client.rpc(
        'get_event_rsvp_summary',
        params: {'p_post_id': postId},
      );
      if (res is Map) {
        return EventRsvpSummary.fromJson(Map<String, dynamic>.from(res));
      }
      return const EventRsvpSummary.empty();
    } catch (_) {
      // Migration 008 henüz uygulanmadıysa sessizce boş özet döndür.
      return const EventRsvpSummary.empty();
    }
  }

  Future<EventRsvpSummary> toggleEventRsvp(String postId) async {
    final res = await _client.rpc(
      'toggle_event_rsvp',
      params: {'p_post_id': postId},
    );
    return EventRsvpSummary.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<Map<String, int>> fetchBusinessEventRsvpCounts(
    String businessId,
  ) async {
    try {
      final rows = await _client.rpc(
        'get_business_event_rsvp_counts',
        params: {'p_business_id': businessId},
      );
      final out = <String, int>{};
      for (final raw in (rows as List<dynamic>)) {
        final row = Map<String, dynamic>.from(raw as Map);
        final postId = row['post_id'] as String?;
        if (postId != null) {
          out[postId] = (row['rsvp_count'] as num?)?.toInt() ?? 0;
        }
      }
      return out;
    } catch (_) {
      return <String, int>{};
    }
  }

  Future<List<EventAttendee>> fetchEventAttendees(String postId) async {
    final rows = await _client.rpc(
      'get_event_attendees',
      params: {'p_post_id': postId},
    );
    return (rows as List<dynamic>)
        .map(
          (r) => EventAttendee.fromJson(Map<String, dynamic>.from(r as Map)),
        )
        .toList();
  }

  // -------------------------------------------------------------------------
  // Faz 1: Sadece Üyelere Görünür Sohbet Grubu Linki
  // -------------------------------------------------------------------------

  Future<CommunityChatLink> fetchCommunityChatLink(String businessId) async {
    try {
      final res = await _client.rpc(
        'get_community_chat_link',
        params: {'p_business_id': businessId},
      );
      if (res is Map) {
        return CommunityChatLink.fromJson(Map<String, dynamic>.from(res));
      }
      return const CommunityChatLink.none();
    } catch (_) {
      return const CommunityChatLink.none();
    }
  }

  Future<CommunityChatLink> upsertCommunityChatLink({
    required String businessId,
    required String? url,
    String? label,
  }) async {
    final res = await _client.rpc(
      'upsert_community_chat_link',
      params: {
        'p_business_id': businessId,
        'p_url': url?.trim() ?? '',
        'p_label': (label?.trim().isEmpty ?? true) ? null : label!.trim(),
      },
    );
    return CommunityChatLink.fromJson(Map<String, dynamic>.from(res as Map));
  }
}
