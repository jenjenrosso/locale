import 'package:material_ui/material_ui.dart';

/// Kurumsal hesap kategorileri (veritabanındaki check constraint ile birebir).
enum BusinessCategory {
  topluluk('topluluk', 'Etkinlik Grubu / Topluluk', Icons.groups_2_outlined),
  sporSalonu('spor_salonu', 'Spor / Doğa / Pilates', Icons.fitness_center_outlined),
  universiteKulubu(
    'universite_kulubu',
    'Üniversite Kulübü',
    Icons.school_outlined,
  ),
  stk('stk', 'Dernek / STK', Icons.volunteer_activism_outlined),
  etkinlikMekani(
    'etkinlik_mekani',
    'Etkinlik Mekânı / Sahne',
    Icons.theater_comedy_outlined,
  ),
  kurum('kurum', 'Kurum / Belediye', Icons.account_balance_outlined),
  // Aşağıdaki eski ticari kategoriler yalnızca geriye dönük veritabanı uyumluluğu içindir.
  kafe('kafe', 'Kafe', Icons.coffee_outlined),
  restoran('restoran', 'Restoran', Icons.restaurant_outlined),
  magaza('magaza', 'Mağaza', Icons.storefront_outlined),
  diger('diger', 'Diğer', Icons.groups_outlined);

  const BusinessCategory(this.value, this.label, this.icon);

  final String value;
  final String label;
  final IconData icon;

  /// Aktif arayüzde başvuru ve filtreleme için gösterilen topluluk / etkinlik grubu kategorileri.
  static const List<BusinessCategory> activeCommunityCategories = [
    BusinessCategory.topluluk,
    BusinessCategory.sporSalonu,
    BusinessCategory.universiteKulubu,
    BusinessCategory.stk,
    BusinessCategory.etkinlikMekani,
    BusinessCategory.kurum,
  ];

  /// Topluluk dizininde öne çıkan etkinlik grubu / topluluk kategorileri.
  bool get isCommunityLike => activeCommunityCategories.contains(this);

  static BusinessCategory fromValue(String? value) {
    return BusinessCategory.values.firstWhere(
      (c) => c.value == value,
      orElse: () => BusinessCategory.topluluk,
    );
  }
}

/// İlan ve içerik türleri.
enum PostType {
  event('event', 'Etkinlikler', 'Etkinlik', Icons.event_outlined),
  announcement(
    'announcement',
    'Duyurular',
    'Duyuru',
    Icons.campaign_outlined,
  ),
  // Geriye dönük veritabanı uyumluluğu için korunur, aktif UI'da gösterilmez.
  campaign('campaign', 'Kampanyalar', 'Kampanya', Icons.local_offer_outlined),
  job('job', 'İş İlanları', 'İş İlanı', Icons.work_outline);

  const PostType(this.value, this.tabLabel, this.singularLabel, this.icon);

  final String value;
  final String tabLabel;
  final String singularLabel;
  final IconData icon;

  /// Aktif kullanıcı arayüzündeki sekmeler:
  /// Solda Etkinlikler, sağda Duyurular.
  static const List<PostType> activeUiTypes = [
    PostType.event,
    PostType.announcement,
  ];

  static PostType fromValue(String? value) {
    return PostType.values.firstWhere(
      (t) => t.value == value,
      orElse: () => PostType.event,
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
  ),
  sports(
    'Spor / Doğa',
    Icons.directions_run_rounded,
    [
      'spor',
      'maraton',
      'koşu',
      'kosu',
      'yürüyüş',
      'yuruyus',
      'bisiklet',
      'pilates',
      'yoga',
      'doğa',
      'doga',
      'trail',
      'turnuva',
      'trekking',
    ],
  );

  const EventTopicFilter(this.label, this.icon, this.keywords);

  final String label;
  final IconData icon;
  final List<String> keywords;
}
