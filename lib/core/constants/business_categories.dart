import 'package:material_ui/material_ui.dart';

/// Kurumsal hesap kategorileri (veritabanındaki check constraint ile birebir).
enum BusinessCategory {
  kafe('kafe', 'Kafe', Icons.coffee_outlined),
  restoran('restoran', 'Restoran', Icons.restaurant_outlined),
  magaza('magaza', 'Mağaza', Icons.storefront_outlined),
  etkinlikMekani(
    'etkinlik_mekani',
    'Etkinlik Mekânı',
    Icons.theater_comedy_outlined,
  ),
  sporSalonu('spor_salonu', 'Spor Salonu', Icons.fitness_center_outlined),
  topluluk('topluluk', 'Topluluk / Kulüp', Icons.groups_2_outlined),
  kurum('kurum', 'Kurum / Belediye', Icons.account_balance_outlined),
  universiteKulubu(
    'universite_kulubu',
    'Üniversite Kulübü',
    Icons.school_outlined,
  ),
  stk('stk', 'Dernek / STK', Icons.volunteer_activism_outlined),
  diger('diger', 'Diğer', Icons.business_outlined);

  const BusinessCategory(this.value, this.label, this.icon);

  final String value;
  final String label;
  final IconData icon;

  /// Topluluk dizininde öncelikli olarak öne çıkan topluluk/kulüp/kurum kategorileri.
  bool get isCommunityLike =>
      this == BusinessCategory.topluluk ||
      this == BusinessCategory.universiteKulubu ||
      this == BusinessCategory.stk ||
      this == BusinessCategory.sporSalonu ||
      this == BusinessCategory.kurum;

  static BusinessCategory fromValue(String? value) {
    return BusinessCategory.values.firstWhere(
      (c) => c.value == value,
      orElse: () => BusinessCategory.diger,
    );
  }
}

/// İlan ve içerik türleri.
enum PostType {
  campaign('campaign', 'Kampanyalar', 'Kampanya', Icons.local_offer_outlined),
  event('event', 'Etkinlikler', 'Etkinlik', Icons.event_outlined),
  announcement(
    'announcement',
    'Duyurular',
    'Duyuru',
    Icons.campaign_outlined,
  ),
  job('job', 'İş İlanları', 'İş İlanı', Icons.work_outline);

  const PostType(this.value, this.tabLabel, this.singularLabel, this.icon);

  final String value;
  final String tabLabel;
  final String singularLabel;
  final IconData icon;

  /// Aktif kullanıcı arayüzündeki sekme sırası:
  /// Solda Kampanyalar, ortada Etkinlikler, en sağda Duyurular (`job` geriye dönük korunur).
  static const List<PostType> activeUiTypes = [
    PostType.campaign,
    PostType.event,
    PostType.announcement,
  ];

  static PostType fromValue(String? value) {
    return PostType.values.firstWhere(
      (t) => t.value == value,
      orElse: () => PostType.campaign,
    );
  }
}

/// Duyuru hedef kitlesi (`posts.audience`).
enum PostAudience {
  public(
    'public',
    'Herkese Açık',
    'Şehirdeki tüm Locale kullanıcıları görebilir',
    Icons.public_rounded,
  ),
  members(
    'members',
    'Sadece Üyelere',
    'Yalnızca topluluğuna katılmış onaylı üyeler görebilir',
    Icons.lock_person_outlined,
  );

  const PostAudience(this.value, this.label, this.description, this.icon);

  final String value;
  final String label;
  final String description;
  final IconData icon;

  static PostAudience fromValue(String? value) {
    return value == 'members' ? PostAudience.members : PostAudience.public;
  }
}

/// Duyurular sekmesi hedef kitle filtresi.
enum AnnouncementAudienceFilter {
  all('Tümü', null),
  publicOnly('Herkese Açık', 'public'),
  membersOnly('Sadece Üyelere', 'members');

  const AnnouncementAudienceFilter(this.label, this.value);

  final String label;
  final String? value;
}

/// Topluluk / Kurum katılım kuralı (`businesses.membership_mode`).
enum MembershipMode {
  open(
    'open',
    'Açık Katılım',
    'İsteyen herkes onaysız tek tıkla katılabilir',
    Icons.lock_open_rounded,
  ),
  approval(
    'approval',
    'Yönetici Onaylı',
    'Katılım talepleri topluluk yöneticisinin onayıyla kabul edilir',
    Icons.verified_user_outlined,
  );

  const MembershipMode(this.value, this.label, this.description, this.icon);

  final String value;
  final String label;
  final String description;
  final IconData icon;

  static MembershipMode fromValue(String? value) {
    return value == 'approval' ? MembershipMode.approval : MembershipMode.open;
  }
}

/// Kullanıcının bir topluluktaki üyelik durumu (`community_memberships.status`).
enum CommunityMembershipStatus {
  none,
  pending,
  active,
  removed;

  static CommunityMembershipStatus fromValue(String? value) {
    return switch (value) {
      'active' => CommunityMembershipStatus.active,
      'pending' => CommunityMembershipStatus.pending,
      'removed' => CommunityMembershipStatus.removed,
      _ => CommunityMembershipStatus.none,
    };
  }
}

/// İş ilanı çalışma tipleri (`meta.work_type`).
enum WorkType {
  partTime('part_time', 'Part-time'),
  fullTime('full_time', 'Tam Zamanlı'),
  daily('daily', 'Günlük');

  const WorkType(this.value, this.label);

  final String value;
  final String label;

  static WorkType? fromValue(String? value) {
    if (value == null) return null;
    for (final item in WorkType.values) {
      if (item.value == value) return item;
    }
    return null;
  }
}

/// Etkinlik hızlı tarih filtresi.
enum EventDateFilter {
  all('Tümü'),
  today('Bugün'),
  thisWeekend('Bu Hafta Sonu');

  const EventDateFilter(this.label);

  final String label;
}

/// Etkinlik ücret durumu filtresi (`meta.price_type`).
enum EventPriceFilter {
  all('Tümü', null),
  free('Ücretsiz', 'free'),
  paid('Ücretli', 'paid');

  const EventPriceFilter(this.label, this.value);

  final String label;
  final String? value;
}

/// Etkinlik içerik türü filtresi (başlık ve açıklama üzerinden eşleşme).
enum EventTopicFilter {
  concert(
    'Konser / Müzik',
    Icons.music_note_outlined,
    ['konser', 'müzik', 'muzik', 'dinleti', 'resital', 'koro', 'orkestra'],
  ),
  theater(
    'Tiyatro',
    Icons.theater_comedy_outlined,
    ['tiyatro', 'sahne', 'oyun', 'perde', 'kabare'],
  ),
  exhibition(
    'Sergi / Sanat',
    Icons.palette_outlined,
    ['sergi', 'sanat', 'müze', 'muze', 'galeri', 'resim', 'fotoğraf'],
  ),
  standup(
    'Stand-up',
    Icons.mic_none_rounded,
    ['stand-up', 'stand up', 'komedi', 'gösteri'],
  ),
  family(
    'Çocuk & Aile',
    Icons.family_restroom_outlined,
    ['çocuk', 'cocuk', 'aile', 'sirk', 'kukla', 'masal'],
  ),
  workshop(
    'Atölye / Söyleşi',
    Icons.groups_outlined,
    ['atölye', 'atolye', 'söyleşi', 'soylesi', 'panel', 'konferans', 'seminer'],
  );

  const EventTopicFilter(this.label, this.icon, this.keywords);

  final String label;
  final IconData icon;
  final List<String> keywords;
}
