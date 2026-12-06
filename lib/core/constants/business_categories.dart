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

  static BusinessCategory fromValue(String? value) {
    return BusinessCategory.values.firstWhere(
      (c) => c.value == value,
      orElse: () => BusinessCategory.diger,
    );
  }
}

/// İlan türleri (3 çekirdek modül).
enum PostType {
  campaign('campaign', 'Kampanyalar', 'Kampanya', Icons.local_offer_outlined),
  event('event', 'Etkinlikler', 'Etkinlik', Icons.event_outlined),
  job('job', 'İş İlanları', 'İş İlanı', Icons.work_outline);

  const PostType(this.value, this.tabLabel, this.singularLabel, this.icon);

  final String value;
  final String tabLabel;
  final String singularLabel;
  final IconData icon;

  static PostType fromValue(String? value) {
    return PostType.values.firstWhere(
      (t) => t.value == value,
      orElse: () => PostType.campaign,
    );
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
