import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/business_review.dart';

class BusinessReviewRepository {
  BusinessReviewRepository(this._client);

  final SupabaseClient _client;

  static const String _webBaseUrl = 'https://jenjenrosso.github.io/locale/';

  /// İşletme afişindeki QR kodunun içine gömülecek evrensel web bağlantısı.
  static String buildQrCheckinUrl({
    required String businessId,
    required String qrToken,
  }) {
    return '$_webBaseUrl#/business/$businessId?checkin=$qrToken';
  }

  /// Kameradan veya linkten gelen QR metnini çözümler.
  /// Desteklenen biçimler:
  /// - `https://jenjenrosso.github.io/locale/#/business/<uuid>?checkin=<token>`
  /// - `https://jenjenrosso.github.io/locale/business/<uuid>?checkin=<token>`
  /// - `locale://checkin/<uuid>/<token>`
  static QrCheckinPayload? parseQrPayload(String rawValue) {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;

    // 1. Özel uygulama şeması: locale://checkin/<businessId>/<token>
    if (uri.scheme == 'locale' && uri.host == 'checkin') {
      final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segs.length >= 2) {
        return QrCheckinPayload(businessId: segs[0], qrToken: segs[1]);
      }
      return null;
    }

    // 2. Hash fragment içi rota: #/business/<id>?checkin=<token>
    if (uri.fragment.isNotEmpty) {
      final fragUri = Uri.tryParse(
        uri.fragment.startsWith('/') ? uri.fragment : '/${uri.fragment}',
      );
      if (fragUri != null) {
        final token = fragUri.queryParameters['checkin']?.trim();
        final segs = fragUri.pathSegments;
        final bizIdx = segs.indexOf('business');
        if (bizIdx != -1 &&
            bizIdx + 1 < segs.length &&
            token != null &&
            token.isNotEmpty) {
          return QrCheckinPayload(
            businessId: segs[bizIdx + 1],
            qrToken: token,
          );
        }
      }
    }

    // 3. Doğrudan path: /business/<id>?checkin=<token>
    final token = uri.queryParameters['checkin']?.trim();
    final segs = uri.pathSegments;
    final bizIdx = segs.indexOf('business');
    if (bizIdx != -1 &&
        bizIdx + 1 < segs.length &&
        token != null &&
        token.isNotEmpty) {
      return QrCheckinPayload(
        businessId: segs[bizIdx + 1],
        qrToken: token,
      );
    }

    return null;
  }

  /// İşletme sahibi veya admin için sabit QR token'ı getirir (yoksa oluşturur).
  Future<String> getOrCreateQrToken(String businessId) async {
    final res = await _client.rpc(
      'get_or_create_business_qr_token',
      params: {'p_business_id': businessId},
    );
    return res as String;
  }

  /// İşletmenin doğrulanmış ziyaretçi puan özetini ve mevcut kullanıcının oyunu çeker.
  Future<BusinessRatingSummary> fetchRatingSummary(
    String businessId, {
    String? currentUserId,
  }) async {
    try {
      final rows = await _client
          .from('business_reviews')
          .select('user_id, rating, tags')
          .eq('business_id', businessId);

      final list = rows as List<dynamic>;
      if (list.isEmpty) return BusinessRatingSummary.empty;

      var ratingSum = 0;
      final tagCounts = <ReviewTag, int>{};
      int? myRating;
      var myTags = <ReviewTag>[];

      for (final raw in list) {
        final row = Map<String, dynamic>.from(raw as Map);
        final rating = (row['rating'] as num?)?.toInt() ?? 0;
        if (rating < 1 || rating > 5) continue;
        ratingSum += rating;

        final rawTags = (row['tags'] as List<dynamic>? ?? const []);
        final parsedTags = <ReviewTag>[];
        for (final t in rawTags) {
          final tag = ReviewTag.fromValue(t as String?);
          if (tag != null) {
            parsedTags.add(tag);
            tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
          }
        }

        if (currentUserId != null && row['user_id'] == currentUserId) {
          myRating = rating;
          myTags = parsedTags;
        }
      }

      final count = list.length;
      return BusinessRatingSummary(
        reviewCount: count,
        averageRating: count > 0 ? ratingSum / count : 0,
        tagCounts: tagCounts,
        myRating: myRating,
        myTags: myTags,
      );
    } catch (_) {
      // Migration henüz canlıya alınmadıysa profil ekranını bozmaz.
      return BusinessRatingSummary.empty;
    }
  }

  /// QR + GPS doğrulaması sonrası puanı güvenli RPC ile kaydeder/günceller.
  Future<void> submitVerifiedReview({
    required String businessId,
    required String qrToken,
    required int rating,
    required List<ReviewTag> tags,
    required String verifiedVia,
  }) async {
    await _client.rpc(
      'submit_verified_business_review',
      params: {
        'p_business_id': businessId,
        'p_qr_token': qrToken,
        'p_rating': rating,
        'p_tags': tags.take(3).map((t) => t.value).toList(),
        'p_verified_via': verifiedVia,
      },
    );
  }

  /// Doğrulanmış QR ziyaret / kampanya kullanım kaydı ekler.
  Future<void> recordCheckin({
    required String businessId,
    required String qrToken,
    String? postId,
    required String verifiedVia,
  }) async {
    await _client.rpc(
      'record_business_checkin',
      params: {
        'p_business_id': businessId,
        'p_qr_token': qrToken,
        'p_post_id': postId,
        'p_verified_via': verifiedVia,
      },
    );
  }

  /// İşletme sahibinin doğrulanmış QR ziyaret (check-in) sayısını döndürür.
  Future<int> fetchBusinessCheckinCount(String businessId) async {
    try {
      final rows = await _client
          .from('business_checkins')
          .select('id')
          .eq('business_id', businessId);
      return (rows as List<dynamic>).length;
    } catch (_) {
      return 0;
    }
  }

  /// Kullanıcının takip ettiği işletme kimliklerini döndürür.
  Future<Set<String>> fetchFollowedBusinessIds(String userId) async {
    try {
      final rows = await _client
          .from('business_follows')
          .select('business_id')
          .eq('user_id', userId);
      return (rows as List<dynamic>)
          .map((e) => (e as Map)['business_id'] as String)
          .toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> followBusiness({
    required String userId,
    required String businessId,
  }) async {
    await _client.from('business_follows').upsert({
      'user_id': userId,
      'business_id': businessId,
    });
  }

  Future<void> unfollowBusiness({
    required String userId,
    required String businessId,
  }) async {
    await _client
        .from('business_follows')
        .delete()
        .eq('user_id', userId)
        .eq('business_id', businessId);
  }
}
