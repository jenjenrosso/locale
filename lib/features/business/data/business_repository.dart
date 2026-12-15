import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/business_categories.dart';
import '../domain/business.dart';
import '../domain/business_post.dart';

class BusinessRepository {
  BusinessRepository(this._client);

  final SupabaseClient _client;

  Future<Business?> fetchBusinessById(String businessId) async {
    final row = await _client
        .from('businesses')
        .select()
        .eq('id', businessId)
        .maybeSingle();
    if (row == null) return null;
    return Business.fromJson(Map<String, dynamic>.from(row));
  }

  Future<Business?> fetchMyBusiness(String userId) async {
    final row = await _client
        .from('businesses')
        .select()
        .eq('owner_user_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return Business.fromJson(Map<String, dynamic>.from(row));
  }

  Future<List<Business>> fetchApprovedBusinessesByCity(String cityId) async {
    final rows = await _client
        .from('businesses')
        .select()
        .eq('city_id', cityId)
        .eq('verification_status', 'approved')
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((row) => Business.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<Business> submitApplication({
    required String ownerUserId,
    required String cityId,
    required String district,
    required String name,
    required String category,
    required String phone,
    String description = '',
    String? whatsappPhone,
    String? mapsUrl,
    String? instagramHandle,
    String? address,
    String? logoUrl,
    MembershipMode? membershipMode,
  }) async {
    final payload = <String, dynamic>{
      'owner_user_id': ownerUserId,
      'city_id': cityId,
      'district': district,
      'name': name.trim(),
      'description': description.trim(),
      'category': category,
      'phone': phone.trim(),
      'whatsapp_phone': _nullable(whatsappPhone),
      'maps_url': _nullable(mapsUrl),
      'instagram_handle': _cleanInstagram(instagramHandle),
      'address': _nullable(address),
      'logo_url': _nullable(logoUrl),
      if (membershipMode != null && membershipMode != MembershipMode.open)
        'membership_mode': membershipMode.value,
    };

    final row = await _client
        .from('businesses')
        .insert(payload)
        .select()
        .single();

    return Business.fromJson(Map<String, dynamic>.from(row));
  }

  Future<Business> updateBusiness({
    required String businessId,
    required String district,
    required String name,
    required String category,
    required String phone,
    String description = '',
    String? whatsappPhone,
    String? mapsUrl,
    String? instagramHandle,
    String? address,
    String? logoUrl,
    MembershipMode? membershipMode,
  }) async {
    final payload = <String, dynamic>{
      'district': district,
      'name': name.trim(),
      'description': description.trim(),
      'category': category,
      'phone': phone.trim(),
      'whatsapp_phone': _nullable(whatsappPhone),
      'maps_url': _nullable(mapsUrl),
      'instagram_handle': _cleanInstagram(instagramHandle),
      'address': _nullable(address),
      'logo_url': _nullable(logoUrl),
      if (membershipMode != null) 'membership_mode': membershipMode.value,
    };

    final row = await _client
        .from('businesses')
        .update(payload)
        .eq('id', businessId)
        .select()
        .single();

    return Business.fromJson(Map<String, dynamic>.from(row));
  }

  Future<List<BusinessPost>> fetchMyPosts(String businessId) async {
    final rows = await _client
        .from('posts')
        .select()
        .eq('business_id', businessId)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map(
          (row) =>
              BusinessPost.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<BusinessPost> createPost({
    required String businessId,
    required String cityId,
    required String district,
    required PostType type,
    required String title,
    required String description,
    required DateTime expiresAt,
    DateTime? eventStartAt,
    String? imageUrl,
    Map<String, dynamic> meta = const {},
    PostAudience audience = PostAudience.public,
  }) async {
    final payload = <String, dynamic>{
      'business_id': businessId,
      'city_id': cityId,
      'district': district,
      'type': type.value,
      'title': title.trim(),
      'description': description.trim(),
      'image_url': _nullable(imageUrl),
      'starts_at': DateTime.now().toUtc().toIso8601String(),
      'expires_at': expiresAt.toUtc().toIso8601String(),
      'event_start_at': eventStartAt?.toUtc().toIso8601String(),
      'meta': meta,
      if (type == PostType.announcement || audience == PostAudience.members)
        'audience': audience.value,
    };

    final row = await _client.from('posts').insert(payload).select().single();
    return BusinessPost.fromJson(Map<String, dynamic>.from(row));
  }

  Future<BusinessPost> updatePost({
    required String postId,
    required String district,
    required String title,
    required String description,
    required DateTime expiresAt,
    DateTime? eventStartAt,
    String? imageUrl,
    Map<String, dynamic> meta = const {},
    PostAudience? audience,
  }) async {
    final payload = <String, dynamic>{
      'district': district,
      'title': title.trim(),
      'description': description.trim(),
      'image_url': _nullable(imageUrl),
      'expires_at': expiresAt.toUtc().toIso8601String(),
      'event_start_at': eventStartAt?.toUtc().toIso8601String(),
      'meta': meta,
      if (audience != null) 'audience': audience.value,
    };

    final row = await _client
        .from('posts')
        .update(payload)
        .eq('id', postId)
        .select()
        .single();
    return BusinessPost.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> closePost(String postId) async {
    await _client
        .from('posts')
        .update({'status': 'closed'})
        .eq('id', postId);
  }

  String? _nullable(String? v) {
    final trimmed = v?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  String? _cleanInstagram(String? v) {
    final cleaned = v?.trim().replaceFirst(RegExp(r'^@+'), '');
    return (cleaned == null || cleaned.isEmpty) ? null : cleaned;
  }
}
