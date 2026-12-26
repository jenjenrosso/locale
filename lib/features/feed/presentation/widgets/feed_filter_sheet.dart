import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/constants/business_categories.dart';
import '../../../cities/presentation/cities_providers.dart';
import '../feed_providers.dart';
import '../location_providers.dart';

/// Keşfet ekranı için çoklu filtre alt penceresi (Sıralama, İlçe,
/// Ücretli/Ücretsiz, Tarih, Etkinlik Kategorisi ve Kurum Kategorisi).
Future<void> showFeedFilterSheet({
  required BuildContext context,
  required PostType postType,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _FeedFilterSheet(postType: postType),
  );
}

class _FeedFilterSheet extends ConsumerStatefulWidget {
  const _FeedFilterSheet({required this.postType});

  final PostType postType;

  @override
  ConsumerState<_FeedFilterSheet> createState() => _FeedFilterSheetState();
}

class _FeedFilterSheetState extends ConsumerState<_FeedFilterSheet> {
  String? _district;
  BusinessCategory? _businessCategory;
  EventDateFilter _eventDate = EventDateFilter.all;
  EventPriceFilter _eventPrice = EventPriceFilter.all;
  EventTopicFilter? _eventTopic;
  AnnouncementAudienceFilter _announcementAudience =
      AnnouncementAudienceFilter.all;
  WorkType? _workType;
  bool _sortNearest = false;

  @override
  void initState() {
    super.initState();
    _district = ref.read(selectedDistrictProvider);
    _businessCategory = ref.read(selectedBusinessCategoryProvider);
    _eventDate = ref.read(selectedEventDateFilterProvider);
    _eventPrice = ref.read(selectedEventPriceFilterProvider);
    _eventTopic = ref.read(selectedEventTopicFilterProvider);
    _announcementAudience =
        ref.read(selectedAnnouncementAudienceFilterProvider);
    _workType = ref.read(selectedWorkTypeFilterProvider);
    _sortNearest = ref.read(sortByNearestProvider);
  }

  int get _activeCount {
    var count = 0;
    if (_sortNearest) count++;
    if (_district != null) count++;
    if (_businessCategory != null) count++;
    if (widget.postType == PostType.event) {
      if (_eventDate != EventDateFilter.all) count++;
      if (_eventPrice != EventPriceFilter.all) count++;
      if (_eventTopic != null) count++;
    } else if (widget.postType == PostType.announcement) {
      if (_announcementAudience != AnnouncementAudienceFilter.all) count++;
    } else if (widget.postType == PostType.job) {
      if (_workType != null) count++;
    }
    return count;
  }

  void _clearDraft() {
    setState(() {
      _sortNearest = false;
      _district = null;
      _businessCategory = null;
      if (widget.postType == PostType.event) {
        _eventDate = EventDateFilter.all;
        _eventPrice = EventPriceFilter.all;
        _eventTopic = null;
      } else if (widget.postType == PostType.announcement) {
        _announcementAudience = AnnouncementAudienceFilter.all;
      } else if (widget.postType == PostType.job) {
        _workType = null;
      }
    });
  }

  Future<void> _apply() async {
    if (_sortNearest && ref.read(userLocationProvider) == null) {
      final res =
          await ref.read(userLocationProvider.notifier).requestCurrentLocation();
      if (res != LocationRequestResult.granted) {
        _sortNearest = false;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Yakındakileri sıralamak için konum izni gerekli.'),
            ),
          );
        }
      }
    }
    ref.read(sortByNearestProvider.notifier).setEnabled(_sortNearest);
    ref.read(selectedDistrictProvider.notifier).select(_district);
    ref
        .read(selectedBusinessCategoryProvider.notifier)
        .select(_businessCategory);
    if (widget.postType == PostType.event) {
      ref.read(selectedEventDateFilterProvider.notifier).select(_eventDate);
      ref.read(selectedEventPriceFilterProvider.notifier).select(_eventPrice);
      ref.read(selectedEventTopicFilterProvider.notifier).select(_eventTopic);
    } else if (widget.postType == PostType.announcement) {
      ref
          .read(selectedAnnouncementAudienceFilterProvider.notifier)
          .select(_announcementAudience);
    } else if (widget.postType == PostType.job) {
      ref.read(selectedWorkTypeFilterProvider.notifier).select(_workType);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedCity = ref.watch(selectedCityProvider);
    final districts = selectedCity?.districts ?? const <String>[];
    final cityName = selectedCity?.name ?? 'Şehir';
    final activeCount = _activeCount;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Başlık satırı
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
            child: Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 22,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  '${widget.postType.tabLabel} — Filtrele',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: activeCount > 0 ? _clearDraft : null,
                  child: const Text('Temizle'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Kaydırılabilir filtre bölümleri
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 0. Sıralama (Yakınımdakiler)
                  const _SectionTitle(
                    icon: Icons.near_me_outlined,
                    title: 'Sıralama',
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Varsayılan'),
                        selected: !_sortNearest,
                        onSelected: (_) => setState(() => _sortNearest = false),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.near_me_outlined, size: 16),
                        label: const Text('Yakınımdakiler'),
                        selected: _sortNearest,
                        onSelected: (_) =>
                            setState(() => _sortNearest = !_sortNearest),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 1. Etkinlik: Ücret Durumu + Tarih
                  if (widget.postType == PostType.event) ...[
                    const _SectionTitle(
                      icon: Icons.confirmation_number_outlined,
                      title: 'Ücret Durumu',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final pf in EventPriceFilter.values)
                          ChoiceChip(
                            label: Text(pf.label),
                            selected: _eventPrice == pf,
                            onSelected: (_) => setState(() => _eventPrice = pf),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const _SectionTitle(
                      icon: Icons.calendar_today_outlined,
                      title: 'Tarih',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final df in EventDateFilter.values)
                          ChoiceChip(
                            label: Text(df.label),
                            selected: _eventDate == df,
                            onSelected: (_) => setState(() => _eventDate = df),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const _SectionTitle(
                      icon: Icons.theater_comedy_outlined,
                      title: 'Etkinlik Kategorisi',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text(AppStrings.allDistricts),
                          selected: _eventTopic == null,
                          onSelected: (_) => setState(() => _eventTopic = null),
                        ),
                        for (final topic in EventTopicFilter.values)
                          ChoiceChip(
                            avatar: Icon(topic.icon, size: 16),
                            label: Text(topic.label),
                            selected: _eventTopic == topic,
                            onSelected: (_) => setState(
                              () => _eventTopic =
                                  _eventTopic == topic ? null : topic,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ],

                  // 1.5 Duyurular: Hedef Kitle
                  if (widget.postType == PostType.announcement) ...[
                    const _SectionTitle(
                      icon: Icons.groups_outlined,
                      title: 'Hedef Kitle',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final af in AnnouncementAudienceFilter.values)
                          ChoiceChip(
                            label: Text(af.label),
                            selected: _announcementAudience == af,
                            onSelected: (_) =>
                                setState(() => _announcementAudience = af),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ],

                  // 2. İş İlanları: Çalışma Şekli
                  if (widget.postType == PostType.job) ...[
                    const _SectionTitle(
                      icon: Icons.schedule_outlined,
                      title: 'Çalışma Şekli',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text(AppStrings.allDistricts),
                          selected: _workType == null,
                          onSelected: (_) => setState(() => _workType = null),
                        ),
                        for (final wt in WorkType.values)
                          ChoiceChip(
                            label: Text(wt.label),
                            selected: _workType == wt,
                            onSelected: (_) => setState(
                              () => _workType = _workType == wt ? null : wt,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ],

                  // 3. İlçe (Tüm sekmelerde ortak)
                  if (districts.isNotEmpty) ...[
                    _SectionTitle(
                      icon: Icons.place_outlined,
                      title: 'İlçe ($cityName)',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text(AppStrings.allDistricts),
                          selected: _district == null,
                          onSelected: (_) => setState(() => _district = null),
                        ),
                        for (final d in districts)
                          ChoiceChip(
                            label: Text(d),
                            selected: _district == d,
                            onSelected: (_) => setState(
                              () => _district = _district == d ? null : d,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ],

                  // 4. Topluluk / Etkinlik Grubu Kategorisi
                  _SectionTitle(
                    icon: Icons.groups_outlined,
                    title: widget.postType == PostType.event
                        ? 'Düzenleyen / Topluluk Türü'
                        : 'Topluluk Türü',
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text(AppStrings.allDistricts),
                        selected: _businessCategory == null,
                        onSelected: (_) =>
                            setState(() => _businessCategory = null),
                      ),
                      for (final cat
                          in BusinessCategory.activeCommunityCategories)
                        ChoiceChip(
                          avatar: Icon(cat.icon, size: 16),
                          label: Text(cat.label),
                          selected: _businessCategory == cat,
                          onSelected: (_) => setState(
                            () => _businessCategory =
                                _businessCategory == cat ? null : cat,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Alt uygula butonu
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
            ),
            child: FilledButton(
              onPressed: _apply,
              child: Text(
                activeCount > 0
                    ? 'Sonuçları Göster ($activeCount filtre)'
                    : 'Sonuçları Göster',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 17, color: theme.colorScheme.primary),
        const SizedBox(width: 6),
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
