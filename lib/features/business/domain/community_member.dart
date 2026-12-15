import '../../../core/constants/business_categories.dart';

/// Topluluk yöneticisinin "Üyeler & Talepler" ekranında gördüğü üye/başvuru kaydı.
class CommunityMember {
  const CommunityMember({
    required this.userId,
    required this.fullName,
    this.email,
    required this.status,
    required this.joinedAt,
  });

  final String userId;
  final String fullName;
  final String? email;
  final CommunityMembershipStatus status;
  final DateTime joinedAt;

  bool get isPending => status == CommunityMembershipStatus.pending;
  bool get isActive => status == CommunityMembershipStatus.active;

  factory CommunityMember.fromJson(Map<String, dynamic> json) {
    return CommunityMember(
      userId: json['user_id'] as String,
      fullName: (json['full_name'] as String?)?.trim().isNotEmpty == true
          ? (json['full_name'] as String).trim()
          : 'Locale Üyesi',
      email: json['email'] as String?,
      status: CommunityMembershipStatus.fromValue(json['status'] as String?),
      joinedAt: DateTime.tryParse(json['joined_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
