import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/business_categories.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/validators.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../feed/presentation/feed_providers.dart';
import '../domain/business.dart';
import '../domain/business_post.dart';
import 'business_providers.dart';

/// Ekran 7 argümanları: yeni ilan (isteğe bağlı ön seçili tür), düzenleme veya kopyalama.
class PostEditorArgs {
  const PostEditorArgs({
    this.editPost,
    this.duplicateFrom,
    this.initialType,
  });

  final BusinessPost? editPost;
  final BusinessPost? duplicateFrom;
  final PostType? initialType;

  bool get isEditing => editPost != null;
}

class PostEditorScreen extends ConsumerStatefulWidget {
  const PostEditorScreen({super.key, this.args});

  final PostEditorArgs? args;

  @override
  ConsumerState<PostEditorScreen> createState() => _PostEditorScreenState();
}

class _PostEditorScreenState extends ConsumerState<PostEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _discountBadgeController = TextEditingController();
  final _eventLocationController = TextEditingController();
  final _eventMapsUrlController = TextEditingController();
  final _eventPriceController = TextEditingController();
  final _salaryController = TextEditingController();

  PostType _postType = PostType.campaign;
  PostAudience _audience = PostAudience.public;
  String? _district;
  bool _eventIsFree = true;
  WorkType _workType = WorkType.partTime;

  late DateTime _expiresAt;
  DateTime? _eventStartAt;
  DateTime? _eventEndAt;

  Uint8List? _pickedImageBytes;
  String? _existingImageUrl;
  bool _initialized = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _postType = widget.args?.initialType ?? PostType.campaign;
    _expiresAt = _defaultExpiryFor(_postType);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _discountBadgeController.dispose();
    _eventLocationController.dispose();
    _eventMapsUrlController.dispose();
    _eventPriceController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  DateTime _defaultExpiryFor(PostType type) {
    final now = DateTime.now();
    return switch (type) {
      PostType.campaign => DateTime(now.year, now.month, now.day, 23, 59)
          .add(const Duration(days: 7)),
      PostType.announcement => DateTime(now.year, now.month, now.day, 23, 59)
          .add(const Duration(days: 14)),
      PostType.job => DateTime(now.year, now.month, now.day, 23, 59)
          .add(const Duration(days: 14)),
      PostType.event => now.add(const Duration(days: 3, hours: 6)),
    };
  }

  void _initFromBusinessAndArgs(Business business, List<String> districts) {
    if (_initialized) return;
    _initialized = true;

    final source = widget.args?.editPost ?? widget.args?.duplicateFrom;
    if (source != null) {
      _postType = source.postType;
      _audience = source.audienceEnum;
      _titleController.text = source.title;
      _descriptionController.text = source.description;
      _district = districts.contains(source.district)
          ? source.district
          : business.district;
      _existingImageUrl = source.imageUrl;

      final meta = source.meta;
      _discountBadgeController.text = (meta['discount_badge'] as String?) ?? '';
      _eventLocationController.text = (meta['location_name'] as String?) ?? '';
      _eventMapsUrlController.text =
          (meta['location_maps_url'] as String?) ?? '';
      _eventIsFree = (meta['price_type'] as String?) != 'paid';
      _eventPriceController.text = (meta['price_text'] as String?) ?? '';
      _workType = WorkType.fromValue(meta['work_type'] as String?) ??
          WorkType.partTime;
      _salaryController.text = (meta['salary_text'] as String?) ?? '';

      if (widget.args?.isEditing ?? false) {
        _expiresAt = source.expiresAt.toLocal();
        _eventStartAt = source.eventStartAt?.toLocal();
        _eventEndAt = source.type == 'event' ? source.expiresAt.toLocal() : null;
      } else {
        // Kopyala ve yeniden yayınla: taze geçerlilik tarihleri atanır.
        _expiresAt = _defaultExpiryFor(_postType);
        if (_postType == PostType.event) {
          final tomorrow = DateTime.now().add(const Duration(days: 2));
          _eventStartAt =
              DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 19, 0);
          _eventEndAt = null;
        }
      }
    } else {
      _district = districts.contains(business.district)
          ? business.district
          : (districts.isNotEmpty ? districts.first : business.district);
    }
  }

  Future<void> _pickImage() async {
    try {
      final bytes =
          await ref.read(imageUploaderProvider).pickAndCompressImage();
      if (bytes != null && mounted) {
        setState(() => _pickedImageBytes = bytes);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Görsel seçilemedi: $e')),
      );
    }
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final maxDays = _postType == PostType.campaign ? 14 : 30;
    final lastDate = now.add(Duration(days: maxDays));
    final initial = _expiresAt.isAfter(lastDate)
        ? lastDate
        : (_expiresAt.isBefore(now) ? now.add(const Duration(days: 1)) : _expiresAt);

    final picked = await showDatePicker(
      context: context,
      locale: const Locale('tr', 'TR'),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: lastDate,
      initialDate: initial,
    );
    if (picked != null && mounted) {
      setState(() {
        _expiresAt = DateTime(picked.year, picked.month, picked.day, 23, 59);
      });
    }
  }

  Future<void> _pickEventStartDateTime() async {
    final now = DateTime.now();
    final maxDate = now.add(const Duration(days: 90));
    final initialDate = _eventStartAt ?? now.add(const Duration(days: 1));

    final date = await showDatePicker(
      context: context,
      locale: const Locale('tr', 'TR'),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: maxDate,
      initialDate: initialDate.isAfter(maxDate) ? maxDate : initialDate,
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_eventStartAt ?? DateTime(2026, 1, 1, 19, 0)),
    );
    if (time == null || !mounted) return;

    setState(() {
      _eventStartAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (_eventEndAt != null && _eventEndAt!.isBefore(_eventStartAt!)) {
        _eventEndAt = null;
      }
    });
  }

  Future<void> _pickEventEndTime() async {
    if (_eventStartAt == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce etkinlik başlangıç zamanını seçin.')),
      );
      return;
    }
    final defaultEnd = _eventStartAt!.add(const Duration(hours: 3));
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_eventEndAt ?? defaultEnd),
    );
    if (time == null || !mounted) return;

    var candidate = DateTime(
      _eventStartAt!.year,
      _eventStartAt!.month,
      _eventStartAt!.day,
      time.hour,
      time.minute,
    );
    // Gece yarısını geçen etkinlikler (ör. 21:00 -> 01:00) için ertesi gün kabul edilir.
    if (!candidate.isAfter(_eventStartAt!)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    setState(() => _eventEndAt = candidate);
  }

  Future<void> _submit(Business business, int activeCount) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final isEditing = widget.args?.isEditing ?? false;
    if (!isEditing && activeCount >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aynı anda en fazla 5 aktif ilan yayınlanabilir. Yeni ilan için mevcut bir ilanı kapatın.',
          ),
        ),
      );
      return;
    }

    if (_postType == PostType.event && _eventStartAt == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Etkinlik başlangıç tarih ve saati zorunludur.')),
      );
      return;
    }

    final DateTime finalExpiresAt;
    if (_postType == PostType.event) {
      finalExpiresAt =
          _eventEndAt ?? _eventStartAt!.add(const Duration(hours: 6));
    } else {
      finalExpiresAt = _expiresAt;
    }

    if (!finalExpiresAt.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bitiş tarihi gelecekte olmalıdır.')),
      );
      return;
    }

    final meta = <String, dynamic>{};
    switch (_postType) {
      case PostType.campaign:
        final badge = _discountBadgeController.text.trim();
        if (badge.isNotEmpty) meta['discount_badge'] = badge;
      case PostType.event:
        meta['price_type'] = _eventIsFree ? 'free' : 'paid';
        if (_eventIsFree) {
          meta['price_text'] = 'Ücretsiz';
        } else if (_eventPriceController.text.trim().isNotEmpty) {
          meta['price_text'] = _eventPriceController.text.trim();
        }
        if (_eventLocationController.text.trim().isNotEmpty) {
          meta['location_name'] = _eventLocationController.text.trim();
        }
        if (_eventMapsUrlController.text.trim().isNotEmpty) {
          meta['location_maps_url'] = _eventMapsUrlController.text.trim();
        }
      case PostType.announcement:
        break;
      case PostType.job:
        meta['work_type'] = _workType.value;
        if (_salaryController.text.trim().isNotEmpty) {
          meta['salary_text'] = _salaryController.text.trim();
        }
    }

    setState(() => _submitting = true);
    try {
      String? imageUrl = _existingImageUrl;
      if (_pickedImageBytes != null) {
        imageUrl = await ref.read(imageUploaderProvider).uploadBytes(
              bytes: _pickedImageBytes!,
              bucket: 'post-images',
            );
      }

      final repo = ref.read(businessRepositoryProvider);
      if (isEditing) {
        await repo.updatePost(
          postId: widget.args!.editPost!.id,
          district: _district ?? business.district,
          title: _titleController.text,
          description: _descriptionController.text,
          expiresAt: finalExpiresAt,
          eventStartAt: _postType == PostType.event ? _eventStartAt : null,
          imageUrl: imageUrl,
          meta: meta,
          audience: _postType == PostType.announcement ? _audience : null,
        );
      } else {
        await repo.createPost(
          businessId: business.id,
          cityId: business.cityId,
          district: _district ?? business.district,
          type: _postType,
          title: _titleController.text,
          description: _descriptionController.text,
          expiresAt: finalExpiresAt,
          eventStartAt: _postType == PostType.event ? _eventStartAt : null,
          imageUrl: imageUrl,
          meta: meta,
          audience: _postType == PostType.announcement
              ? _audience
              : PostAudience.public,
        );
      }

      ref.invalidate(myBusinessPostsProvider);
      ref.invalidate(feedListProvider(_postType));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing ? 'İlan güncellendi.' : 'İlanın başarıyla yayınlandı!',
          ),
        ),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İlan kaydedilemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final businessAsync = ref.watch(myBusinessProvider);
    final myPostsAsync = ref.watch(myBusinessPostsProvider);
    final selectedCity = ref.watch(selectedCityProvider);
    final districts = selectedCity?.districts ??
        const [
          'Merkez',
          'Kepez',
          'Biga',
          'Gelibolu',
          'Çan',
          'Ezine',
          'Ayvacık',
          'Bozcaada',
          'Gökçeada',
          'Bayramiç',
          'Lapseki',
          'Yenice',
          'Eceabat',
        ];

    final isEditing = widget.args?.isEditing ?? false;
    final activeCount = (myPostsAsync.asData?.value ?? const <BusinessPost>[])
        .where((p) => p.isCurrentlyActive)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing
              ? 'İlanı Düzenle'
              : widget.args?.duplicateFrom != null
                  ? 'Kopyala ve Yeniden Yayınla'
                  : 'Yeni İlan Yayınla',
        ),
      ),
      body: businessAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Hata: $e')),
        data: (business) {
          if (business == null || !business.isApproved) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'İlan yayınlamak için onaylı bir kurumsal hesaba sahip olmalısınız.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          _initFromBusinessAndArgs(business, districts);
          final theme = Theme.of(context);

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              children: [
                // Aktif ilan kapasite göstergesi
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: activeCount >= 5 && !isEditing
                        ? theme.colorScheme.errorContainer
                        : theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        activeCount >= 5 && !isEditing
                            ? Icons.warning_amber_rounded
                            : Icons.campaign_outlined,
                        size: 20,
                        color: activeCount >= 5 && !isEditing
                            ? theme.colorScheme.onErrorContainer
                            : theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '$activeCount/5 aktif ilan kullanılıyor',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: activeCount >= 5 && !isEditing
                                ? theme.colorScheme.onErrorContainer
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // İlan Türü Seçimi
                Text(
                  'İlan Türü',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<PostType>(
                  segments: [
                    for (final type in (_postType == PostType.job
                        ? PostType.values
                        : PostType.activeUiTypes))
                      ButtonSegment<PostType>(
                        value: type,
                        icon: Icon(type.icon, size: 18),
                        label: Text(type.singularLabel),
                      ),
                  ],
                  selected: {_postType},
                  onSelectionChanged: isEditing || _submitting
                      ? null
                      : (selection) {
                          final next = selection.first;
                          setState(() {
                            _postType = next;
                            _expiresAt = _defaultExpiryFor(next);
                          });
                        },
                ),
                const SizedBox(height: 16),

                // Görsel Yükleme Alanı
                GestureDetector(
                  onTap: _submitting ? null : _pickImage,
                  child: Container(
                    height: 170,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: theme.colorScheme.outlineVariant),
                    ),
                    child: _pickedImageBytes != null
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.memory(_pickedImageBytes!, fit: BoxFit.cover),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: IconButton.filledTonal(
                                  onPressed: () => setState(() {
                                    _pickedImageBytes = null;
                                    _existingImageUrl = null;
                                  }),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ),
                            ],
                          )
                        : (_existingImageUrl != null &&
                                _existingImageUrl!.isNotEmpty)
                            ? Stack(
                                fit: StackFit.expand,
                                children: [
                                  CachedNetworkImage(
                                    imageUrl: _existingImageUrl!,
                                    fit: BoxFit.cover,
                                  ),
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: IconButton.filledTonal(
                                      onPressed: () => setState(
                                        () => _existingImageUrl = null,
                                      ),
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 36,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Fotoğraf Ekle (İsteğe Bağlı)',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Otomatik olarak optimize edilir (<200 KB)',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                  ),
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _titleController,
                  enabled: !_submitting,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: 'Başlık *',
                    hintText: switch (_postType) {
                      PostType.campaign => 'Örn. Öğrencilere Filtre Kahve %25 İndirimli',
                      PostType.event => 'Örn. Cumartesi Akustik Konser Gecesi',
                      PostType.announcement =>
                        'Örn. Kış Dönemi Pilates Kayıtları Başladı',
                      PostType.job => 'Örn. Part-Time Barista Aranıyor',
                    },
                  ),
                  validator: (v) => Validators.requiredText(
                    v,
                    fieldName: 'Başlık',
                    minLength: 3,
                    maxLength: 80,
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _descriptionController,
                  enabled: !_submitting,
                  maxLength: 2000,
                  maxLines: 5,
                  decoration: InputDecoration(
                    labelText: 'Açıklama *',
                    hintText: _postType == PostType.announcement
                        ? 'Duyuru detayları, kayıt/katılım bilgileri veya üyelere özel notları yazın...'
                        : 'Koşullar, saatler ve başvuru/katılım detaylarını yazın...',
                    alignLabelWithHint: true,
                  ),
                  validator: (v) => Validators.requiredText(
                    v,
                    fieldName: 'Açıklama',
                    minLength: 10,
                    maxLength: 2000,
                  ),
                ),
                const SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  initialValue: districts.contains(_district)
                      ? _district
                      : districts.first,
                  decoration: const InputDecoration(labelText: 'İlçe *'),
                  items: [
                    for (final d in districts)
                      DropdownMenuItem(value: d, child: Text(d)),
                  ],
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _district = v),
                ),
                const SizedBox(height: 16),

                // Türe Özel Alanlar
                if (_postType == PostType.campaign) ...[
                  TextFormField(
                    controller: _discountBadgeController,
                    enabled: !_submitting,
                    maxLength: 24,
                    decoration: const InputDecoration(
                      labelText: 'Kısa Fırsat Etiketi (İsteğe Bağlı)',
                      hintText: 'Örn. %25 İndirim, 1 Alana 1 Bedava',
                    ),
                  ),
                  const SizedBox(height: 10),
                  _DatePickerTile(
                    icon: Icons.event_available_outlined,
                    label: 'Kampanya Bitiş Tarihi (En fazla 14 gün) *',
                    valueText: DateFormatters.formatDate(_expiresAt),
                    onTap: _submitting ? null : _pickExpiryDate,
                  ),
                ],

                if (_postType == PostType.announcement) ...[
                  Card(
                    color: const Color(0xFFF0F9FF),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _audience.icon,
                                size: 18,
                                color: const Color(0xFF0E7490),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Hedef Kitle *',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<PostAudience>(
                            segments: [
                              for (final aud in PostAudience.values)
                                ButtonSegment<PostAudience>(
                                  value: aud,
                                  icon: Icon(aud.icon, size: 16),
                                  label: Text(aud.label),
                                ),
                            ],
                            selected: {_audience},
                            onSelectionChanged: _submitting
                                ? null
                                : (selection) => setState(
                                      () => _audience = selection.first,
                                    ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _audience.description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DatePickerTile(
                    icon: Icons.event_available_outlined,
                    label: 'Duyuru Bitiş Tarihi (En fazla 30 gün) *',
                    valueText: DateFormatters.formatDate(_expiresAt),
                    onTap: _submitting ? null : _pickExpiryDate,
                  ),
                ],

                if (_postType == PostType.event) ...[
                  _DatePickerTile(
                    icon: Icons.calendar_month_outlined,
                    label: 'Etkinlik Başlangıç Tarih ve Saati *',
                    valueText: _eventStartAt != null
                        ? DateFormatters.formatFullDateTime(_eventStartAt!)
                        : 'Tarih ve saat seçin',
                    onTap: _submitting ? null : _pickEventStartDateTime,
                  ),
                  const SizedBox(height: 10),
                  _DatePickerTile(
                    icon: Icons.schedule_outlined,
                    label: 'Etkinlik Bitiş Saati (İsteğe Bağlı)',
                    valueText: _eventEndAt != null
                        ? DateFormatters.formatFullDateTime(_eventEndAt!)
                        : 'Belirtilmezse başlangıçtan +6 saat sonra biter',
                    onTap: _submitting ? null : _pickEventEndTime,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _eventLocationController,
                    enabled: !_submitting,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Etkinlik Yeri (İsteğe Bağlı)',
                      hintText: 'Boş bırakılırsa işletme adresi kullanılır',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _eventMapsUrlController,
                    enabled: !_submitting,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Etkinlik Harita Linki (İsteğe Bağlı)',
                      hintText: 'https://maps.google.com/?q=...',
                    ),
                    validator: (v) => Validators.optionalHttpUrl(
                      v,
                      fieldName: 'Etkinlik harita linki',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ücretsiz Etkinlik'),
                    value: _eventIsFree,
                    onChanged: _submitting
                        ? null
                        : (v) => setState(() => _eventIsFree = v),
                  ),
                  if (!_eventIsFree) ...[
                    TextFormField(
                      controller: _eventPriceController,
                      enabled: !_submitting,
                      maxLength: 40,
                      decoration: const InputDecoration(
                        labelText: 'Giriş Ücreti *',
                        hintText: 'Örn. 150 TL / Öğrenci 100 TL',
                      ),
                      validator: (v) => Validators.requiredText(
                        v,
                        fieldName: 'Giriş ücreti',
                        minLength: 2,
                        maxLength: 40,
                      ),
                    ),
                  ],
                ],

                if (_postType == PostType.job) ...[
                  Text(
                    'Çalışma Şekli *',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final wt in WorkType.values)
                        ChoiceChip(
                          label: Text(wt.label),
                          selected: _workType == wt,
                          onSelected: _submitting
                              ? null
                              : (_) => setState(() => _workType = wt),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _salaryController,
                    enabled: !_submitting,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Ücret / Yan Haklar Notu (İsteğe Bağlı)',
                      hintText: 'Örn. Saatlik ücret + bahşiş + yemek',
                    ),
                  ),
                  const SizedBox(height: 10),
                  _DatePickerTile(
                    icon: Icons.event_available_outlined,
                    label: 'İlan Bitiş Tarihi (En fazla 30 gün) *',
                    valueText: DateFormatters.formatDate(_expiresAt),
                    onTap: _submitting ? null : _pickExpiryDate,
                  ),
                ],

                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _submitting
                      ? null
                      : () => _submit(business, activeCount),
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.publish_rounded),
                  label: Text(
                    isEditing ? 'Değişiklikleri Kaydet' : 'İlanı Yayınla',
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DatePickerTile extends StatelessWidget {
  const _DatePickerTile({
    required this.icon,
    required this.label,
    required this.valueText,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String valueText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            valueText,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        trailing: const Icon(Icons.edit_calendar_outlined),
        onTap: onTap,
      ),
    );
  }
}
