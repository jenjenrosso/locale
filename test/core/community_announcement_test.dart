import 'package:flutter_test/flutter_test.dart';
import 'package:locale/core/constants/business_categories.dart';
import 'package:locale/core/utils/geo_utils.dart';
import 'package:locale/features/business/domain/business.dart';
import 'package:locale/features/business/domain/business_post.dart';
import 'package:locale/features/business/domain/community_member.dart';
import 'package:locale/features/business/domain/event_rsvp.dart';
import 'package:locale/features/cities/domain/city.dart';
import 'package:locale/features/feed/domain/feed_post.dart';

void main() {
  test('Keşfet sekmeleri yalnızca Etkinlikler · Duyurular (işletme kampanyası yok)', () {
    expect(
      PostType.activeUiTypes,
      const [
        PostType.event,
        PostType.announcement,
      ],
    );
    expect(PostType.activeUiTypes.map((e) => e.tabLabel).toList(), [
      'Etkinlikler',
      'Duyurular',
    ]);
  });

  test('Aktif topluluk kategorileri ticari işletmeleri dışarıda bırakır', () {
    expect(
      BusinessCategory.activeCommunityCategories.contains(BusinessCategory.topluluk),
      isTrue,
    );
    expect(
      BusinessCategory.activeCommunityCategories.contains(BusinessCategory.sporSalonu),
      isTrue,
    );
    expect(
      BusinessCategory.activeCommunityCategories.contains(BusinessCategory.kafe),
      isFalse,
    );
    expect(
      BusinessCategory.activeCommunityCategories.contains(BusinessCategory.restoran),
      isFalse,
    );
    expect(
      BusinessCategory.activeCommunityCategories.contains(BusinessCategory.magaza),
      isFalse,
    );
  });

  test('81 İl City modeli plaka, merkez koordinat ve Türkçe arama normalizasyonunu destekler', () {
    const izmir = City(
      id: 'izmir',
      name: 'İzmir',
      plateCode: 35,
      districts: ['Bornova', 'Karşıyaka', 'Konak'],
      isActive: true,
      sortOrder: 4,
      centerLat: 38.4237,
      centerLng: 27.1428,
    );
    expect(izmir.plateLabel, '35');
    expect(izmir.centerPoint.lat, closeTo(38.4237, 0.0001));
    expect(izmir.centerPoint.lng, closeTo(27.1428, 0.0001));
    expect(GeoUtils.normalizeTr('Şanlıurfa'), 'sanliurfa');
    expect(GeoUtils.normalizeTr('İstanbul'), 'istanbul');
    expect(GeoUtils.normalizeTr('Çanakkale'), 'canakkale');
  });

  test('PostAudience ve FeedPost / BusinessPost hedef kitle yardımcıları doğru çalışır', () {
    expect(PostAudience.fromValue('members'), PostAudience.members);
    expect(PostAudience.fromValue('public'), PostAudience.public);
    expect(PostAudience.fromValue(null), PostAudience.public);

    final now = DateTime.now().toUtc();
    final memberPost = FeedPost(
      id: 'p1',
      businessId: 'b1',
      cityId: 'canakkale',
      cityName: 'Çanakkale',
      district: 'Merkez',
      type: 'announcement',
      title: 'Sadece Üyelere: Mat Siparişi',
      description: 'Toplu mat siparişi için formu Cuma gününe kadar doldurun.',
      status: 'active',
      startsAt: now,
      expiresAt: now.add(const Duration(days: 7)),
      createdAt: now,
      businessName: 'Çanakkale Pilates Topluluğu',
      businessCategory: 'topluluk',
      businessDistrict: 'Merkez',
      businessPhone: '05551112233',
      audience: 'members',
    );
    expect(memberPost.postType, PostType.announcement);
    expect(memberPost.isMembersOnly, isTrue);
    expect(memberPost.categoryEnum, BusinessCategory.topluluk);
    expect(memberPost.categoryEnum.isCommunityLike, isTrue);

    final bizPost = BusinessPost(
      id: 'p2',
      businessId: 'b1',
      cityId: 'canakkale',
      district: 'Merkez',
      type: 'announcement',
      title: 'Kış Dönemi Kayıtları',
      description: 'Yeni dönem pilates kayıtları açıldı.',
      status: 'active',
      startsAt: now,
      expiresAt: now.add(const Duration(days: 10)),
      createdAt: now,
    );
    expect(bizPost.audienceEnum, PostAudience.public);
    expect(bizPost.isMembersOnly, isFalse);
  });

  test('MembershipMode ve Business katılım kuralı doğru çözülür', () {
    expect(MembershipMode.fromValue('approval'), MembershipMode.approval);
    expect(MembershipMode.fromValue('open'), MembershipMode.open);
    expect(MembershipMode.fromValue(null), MembershipMode.open);

    final approvalCommunity = Business(
      id: 'b1',
      cityId: 'canakkale',
      district: 'Merkez',
      name: 'Çanakkale Pilates Topluluğu',
      category: 'topluluk',
      phone: '05551112233',
      verificationStatus: 'approved',
      membershipMode: 'approval',
      createdAt: DateTime.now().toUtc(),
    );
    expect(approvalCommunity.requiresApprovalToJoin, isTrue);
    expect(approvalCommunity.categoryEnum.isCommunityLike, isTrue);

    final openCafe = Business(
      id: 'b2',
      cityId: 'canakkale',
      district: 'Merkez',
      name: 'Kordon Kahve',
      category: 'kafe',
      phone: '05551112233',
      verificationStatus: 'approved',
      createdAt: DateTime.now().toUtc(),
    );
    expect(openCafe.requiresApprovalToJoin, isFalse);
    expect(openCafe.categoryEnum.isCommunityLike, isFalse);
  });

  test('CommunityMember.fromJson bekleyen ve aktif üyeleri doğru ayrıştırır', () {
    final pending = CommunityMember.fromJson({
      'user_id': 'u1',
      'full_name': 'Ayşe Yılmaz',
      'email': 'ayse@example.com',
      'status': 'pending',
      'joined_at': '2026-12-15T10:00:00Z',
    });
    expect(pending.isPending, isTrue);
    expect(pending.isActive, isFalse);

    final fallbackName = CommunityMember.fromJson({
      'user_id': 'u2',
      'full_name': '   ',
      'status': 'active',
      'joined_at': '2026-12-15T10:00:00Z',
    });
    expect(fallbackName.fullName, 'Locale Üyesi');
    expect(fallbackName.isActive, isTrue);
  });

  test('EventRsvpSummary ve EventAttendee JSON dönüşümü doğru çalışır', () {
    final summary = EventRsvpSummary.fromJson({'going': true, 'count': 14});
    expect(summary.isGoing, isTrue);
    expect(summary.count, 14);

    final attendee = EventAttendee.fromJson({
      'user_id': 'u-99',
      'full_name': '  ',
      'email': 'test@example.com',
      'rsvp_at': '2026-12-26T10:00:00Z',
    });
    expect(attendee.fullName, 'Locale Üyesi');
    expect(attendee.email, 'test@example.com');
  });

  test('CommunityChatLink davet URL doğrulaması ve kilitli/açık durumu doğru çalışır', () {
    expect(
      CommunityChatLink.validateInviteUrl('https://chat.whatsapp.com/AbCdEf123'),
      isNull,
    );
    expect(
      CommunityChatLink.validateInviteUrl('https://t.me/+xyz123_abc'),
      isNull,
    );
    expect(
      CommunityChatLink.validateInviteUrl('https://discord.gg/localeTR'),
      isNull,
    );
    expect(CommunityChatLink.validateInviteUrl(''), isNull);
    expect(
      CommunityChatLink.validateInviteUrl('http://chat.whatsapp.com/insecure'),
      isNotNull,
    );
    expect(
      CommunityChatLink.validateInviteUrl('https://evil.example.com/phish'),
      isNotNull,
    );

    final locked = CommunityChatLink.fromJson({
      'has_link': true,
      'url': null,
      'label': null,
    });
    expect(locked.hasLink, isTrue);
    expect(locked.isUnlocked, isFalse);

    final unlocked = CommunityChatLink.fromJson({
      'has_link': true,
      'url': 'https://chat.whatsapp.com/AbCdEf123',
      'label': 'Pilates Grubu',
    });
    expect(unlocked.isUnlocked, isTrue);
    expect(unlocked.platformName, 'WhatsApp');
    expect(unlocked.label, 'Pilates Grubu');
  });
}
