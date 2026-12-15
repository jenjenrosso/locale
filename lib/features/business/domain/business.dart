import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/constants/business_categories.dart';
import '../../../core/utils/geo_utils.dart';

part 'business.freezed.dart';
part 'business.g.dart';

@freezed
abstract class Business with _$Business {
  const Business._();

  const factory Business({
    required String id,
    String? ownerUserId,
    required String cityId,
    required String district,
    required String name,
    @Default('') String description,
    required String category,
    String? logoUrl,
    required String phone,
    String? whatsappPhone,
    String? mapsUrl,
    String? instagramHandle,
    String? address,
    @Default('pending') String verificationStatus,
    @Default('open') String membershipMode,
    String? rejectionReason,
    DateTime? approvedAt,
    required DateTime createdAt,
  }) = _Business;

  factory Business.fromJson(Map<String, dynamic> json) =>
      _$BusinessFromJson(json);

  BusinessCategory get categoryEnum => BusinessCategory.fromValue(category);
  MembershipMode get membershipModeEnum =>
      MembershipMode.fromValue(membershipMode);

  bool get isApproved => verificationStatus == 'approved';
  bool get isPending => verificationStatus == 'pending';
  bool get isRejected => verificationStatus == 'rejected';
  bool get requiresApprovalToJoin =>
      membershipModeEnum == MembershipMode.approval;

  /// İşletmenin haritada gösterilecek koordinatı (`mapsUrl` -> bilinen mekan/ilçe).
  GeoPoint? get coordinates {
    final fromUrl = GeoUtils.parseCoordinatesFromUrl(mapsUrl);
    if (fromUrl != null) return fromUrl;

    if (cityId == 'canakkale') {
      return GeoUtils.resolveKnownCanakkaleLocation(
        businessName: name,
        address: address,
        district: district,
      )?.point;
    }
    return null;
  }

  bool get hasExactCoordinates {
    if (GeoUtils.parseCoordinatesFromUrl(mapsUrl) != null) return true;
    if (cityId == 'canakkale') {
      return GeoUtils.resolveKnownCanakkaleLocation(
            businessName: name,
            address: address,
            district: district,
          )?.isExact ??
          false;
    }
    return false;
  }
}
