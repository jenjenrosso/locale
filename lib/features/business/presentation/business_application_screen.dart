import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_mode_provider.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/business_categories.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/post_badges.dart';
import '../../cities/presentation/cities_providers.dart';
import '../domain/business.dart';
import 'business_providers.dart';

class BusinessApplicationScreen extends ConsumerStatefulWidget {
  const BusinessApplicationScreen({super.key, this.isEditProfileMode = false});

  final bool isEditProfileMode;

  @override
  ConsumerState<BusinessApplicationScreen> createState() =>
      _BusinessApplicationScreenState();
}

class _BusinessApplicationScreenState
    extends ConsumerState<BusinessApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _mapsUrlController = TextEditingController();
  final _instagramController = TextEditingController();
  final _addressController = TextEditingController();
  final _descriptionController = TextEditingController();

  BusinessCategory _category = BusinessCategory.topluluk;
  MembershipMode _membershipMode = MembershipMode.open;
  String? _selectedDistrict;
  bool _sameAsPhone = true;
  bool _acceptedTerms = false;
  bool _submitting = false;
  bool _initializedFromExisting = false;
  bool _editingPending = false;

  Uint8List? _pickedLogoBytes;
  String? _existingLogoUrl;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _whatsappController.dispose();
    _mapsUrlController.dispose();
    _instagramController.dispose();
    _addressController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _prefillIfNeeded(Business? existing, List<String> districts) {
    if (_initializedFromExisting) return;
    _initializedFromExisting = true;

    if (existing != null) {
      _nameController.text = existing.name;
      _phoneController.text = existing.phone;
      _whatsappController.text = existing.whatsappPhone ?? '';
      _sameAsPhone = existing.whatsappPhone != null &&
          existing.whatsappPhone == existing.phone;
      _mapsUrlController.text = existing.mapsUrl ?? '';
      _instagramController.text = existing.instagramHandle ?? '';
      _addressController.text = existing.address ?? '';
      _descriptionController.text = existing.description;
      final existingCat = existing.categoryEnum;
      _category = BusinessCategory.activeCommunityCategories.contains(existingCat)
          ? existingCat
          : BusinessCategory.topluluk;
      _membershipMode = existing.membershipModeEnum;
      _selectedDistrict = districts.contains(existing.district)
          ? existing.district
          : (districts.isNotEmpty ? districts.first : existing.district);
      _existingLogoUrl = existing.logoUrl;
      _acceptedTerms = true;
    } else if (districts.isNotEmpty) {
      _selectedDistrict = districts.first;
    }
  }

  Future<void> _pickLogo() async {
    try {
      final bytes = await ref
          .read(imageUploaderProvider)
          .pickAndCompressImage(maxDimension: 600);
      if (bytes != null && mounted) {
        setState(() => _pickedLogoBytes = bytes);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logo seçilemedi: $e')),
      );
    }
  }

  Future<void> _submit(Business? existing, String cityId) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedDistrict == null || _selectedDistrict!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen bir ilçe seçin.')),
      );
      return;
    }
    if (existing == null && !_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Devam etmek için KVKK ve Kullanım Koşullarını onaylamalısınız.',
          ),
        ),
      );
      return;
    }

    final user = ref.read(currentAuthUserProvider);
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce giriş yapmanız gerekiyor.')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      String? logoUrl = _existingLogoUrl;
      if (_pickedLogoBytes != null) {
        logoUrl = await ref.read(imageUploaderProvider).uploadBytes(
              bytes: _pickedLogoBytes!,
              bucket: 'business-logos',
            );
      }

      final whatsappValue =
          _sameAsPhone ? _phoneController.text.trim() : _whatsappController.text.trim();

      final repo = ref.read(businessRepositoryProvider);
      if (existing == null) {
        await repo.submitApplication(
          ownerUserId: user.id,
          cityId: cityId,
          district: _selectedDistrict!,
          name: _nameController.text,
          category: _category.value,
          phone: _phoneController.text,
          description: _descriptionController.text,
          whatsappPhone: whatsappValue.isEmpty ? null : whatsappValue,
          mapsUrl: _mapsUrlController.text,
          instagramHandle: _instagramController.text,
          address: _addressController.text,
          logoUrl: logoUrl,
          membershipMode: _membershipMode,
        );
      } else {
        await repo.updateBusiness(
          businessId: existing.id,
          district: _selectedDistrict!,
          name: _nameController.text,
          category: _category.value,
          phone: _phoneController.text,
          description: _descriptionController.text,
          whatsappPhone: whatsappValue.isEmpty ? null : whatsappValue,
          mapsUrl: _mapsUrlController.text,
          instagramHandle: _instagramController.text,
          address: _addressController.text,
          logoUrl: logoUrl,
          membershipMode: _membershipMode != existing.membershipModeEnum
              ? _membershipMode
              : null,
        );
      }

      ref.invalidate(myBusinessProvider);
      if (!mounted) return;

      if (existing?.isApproved ?? false) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Topluluk profil bilgileri güncellendi.')),
        );
        context.pop();
      } else {
        setState(() => _editingPending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Başvurun alındı! Onaylandığında etkinlik ve duyuru yayınlayabilirsin.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kaydedilemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myBusinessAsync = ref.watch(myBusinessProvider);
    final selectedCity = ref.watch(selectedCityProvider);
    final selectedCityId = selectedCity?.id ??
        ref.watch(selectedCityIdProvider) ??
        'istanbul';
    final districts = (selectedCity != null && selectedCity.districts.isNotEmpty)
        ? selectedCity.districts
        : const ['Merkez'];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditProfileMode
              ? 'Topluluk Profilini Düzenle'
              : 'Topluluk / Grup Başvurusu',
        ),
      ),
      body: myBusinessAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Hata: $e')),
        data: (existing) {
          _prefillIfNeeded(existing, districts);

          // Onaylı hesap başvuru rotasından açıldıysa doğrudan Kurumsal moda geçilir.
          if (existing != null &&
              existing.isApproved &&
              !widget.isEditProfileMode) {
            return _ApprovedInfoView(
              business: existing,
              onOpenDashboard: () async {
                await ref
                    .read(selectedAppModeProvider.notifier)
                    .switchToBusiness();
                if (!context.mounted) return;
                context.go('/biz/posts');
              },
            );
          }

          // İncelemedeki başvuru bilgi kartı.
          if (existing != null && existing.isPending && !_editingPending) {
            return _PendingStatusView(
              business: existing,
              onEdit: () => setState(() => _editingPending = true),
            );
          }

          final theme = Theme.of(context);
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              children: [
                if (existing != null && existing.isRejected) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: theme.colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Önceki Başvurun Reddedildi',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ],
                        ),
                        if (existing.rejectionReason != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Neden: ${existing.rejectionReason}',
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          'Bilgilerini düzeltip kaydettiğinde başvurun yeniden incelemeye alınır.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Logo yükleme alanı
                Center(
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _submitting ? null : _pickLogo,
                        child: Stack(
                          children: [
                            if (_pickedLogoBytes != null)
                              CircleAvatar(
                                radius: 42,
                                backgroundImage: MemoryImage(_pickedLogoBytes!),
                              )
                            else
                              BusinessAvatar(
                                name: _nameController.text.isEmpty
                                    ? 'L'
                                    : _nameController.text,
                                logoUrl: _existingLogoUrl,
                                radius: 42,
                              ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: CircleAvatar(
                                radius: 15,
                                backgroundColor: theme.colorScheme.primary,
                                child: const Icon(
                                  Icons.camera_alt_outlined,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _submitting ? null : _pickLogo,
                        child: const Text('Logo Seç (İsteğe Bağlı)'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _nameController,
                  enabled: !_submitting,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Topluluk / Etkinlik Grubu Adı *',
                    hintText: 'Örn. Pilates & Doğa Topluluğu',
                  ),
                  validator: (v) => Validators.requiredText(
                    v,
                    fieldName: 'Topluluk adı',
                    minLength: 2,
                    maxLength: 60,
                  ),
                ),
                const SizedBox(height: 12),

                DropdownButtonFormField<BusinessCategory>(
                  initialValue: BusinessCategory.activeCommunityCategories
                          .contains(_category)
                      ? _category
                      : BusinessCategory.topluluk,
                  decoration: const InputDecoration(labelText: 'Kategori *'),
                  items: [
                    for (final c in BusinessCategory.activeCommunityCategories)
                      DropdownMenuItem(
                        value: c,
                        child: Row(
                          children: [
                            Icon(c.icon, size: 18),
                            const SizedBox(width: 10),
                            Text(c.label),
                          ],
                        ),
                      ),
                  ],
                  onChanged: _submitting
                      ? null
                      : (v) {
                          if (v != null) setState(() => _category = v);
                        },
                ),
                const SizedBox(height: 14),

                // Topluluk / Üye Katılım Kuralı
                Card(
                  color: const Color(0xFFF6FAFC),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _membershipMode.icon,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Üyelik Katılım Kuralı',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<MembershipMode>(
                          segments: [
                            for (final mode in MembershipMode.values)
                              ButtonSegment<MembershipMode>(
                                value: mode,
                                icon: Icon(mode.icon, size: 16),
                                label: Text(mode.label),
                              ),
                          ],
                          selected: {_membershipMode},
                          onSelectionChanged: _submitting
                              ? null
                              : (selection) => setState(
                                    () => _membershipMode = selection.first,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _membershipMode.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                DropdownButtonFormField<String>(
                  initialValue: districts.contains(_selectedDistrict)
                      ? _selectedDistrict
                      : districts.first,
                  decoration: InputDecoration(
                    labelText: 'İlçe (${selectedCity?.name ?? 'Şehir'}) *',
                  ),
                  items: [
                    for (final d in districts)
                      DropdownMenuItem(value: d, child: Text(d)),
                  ],
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _selectedDistrict = v),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _phoneController,
                  enabled: !_submitting,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'İletişim Telefonu *',
                    hintText: '0555 123 45 67',
                    prefixIcon: Icon(Icons.call_outlined),
                  ),
                  validator: (v) => Validators.phone(v, required: true),
                ),
                const SizedBox(height: 6),

                CheckboxListTile(
                  value: _sameAsPhone,
                  onChanged: _submitting
                      ? null
                      : (val) => setState(() => _sameAsPhone = val ?? true),
                  title: const Text('WhatsApp numarası telefonla aynı'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                ),

                if (!_sameAsPhone) ...[
                  TextFormField(
                    controller: _whatsappController,
                    enabled: !_submitting,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'WhatsApp Numarası (İsteğe Bağlı)',
                      hintText: '0555 123 45 67',
                      prefixIcon: Icon(Icons.chat_outlined),
                    ),
                    validator: (v) => Validators.phone(v, required: false),
                  ),
                  const SizedBox(height: 14),
                ],

                TextFormField(
                  controller: _mapsUrlController,
                  enabled: !_submitting,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Buluşma / Mekan Harita Linki (İsteğe Bağlı)',
                    hintText: 'https://maps.google.com/?q=...',
                    prefixIcon: Icon(Icons.map_outlined),
                  ),
                  validator: (v) => Validators.optionalHttpUrl(
                    v,
                    fieldName: 'Google Haritalar linki',
                  ),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _instagramController,
                  enabled: !_submitting,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Instagram Kullanıcı Adı (İsteğe Bağlı)',
                    hintText: 'ornek_topluluk',
                    prefixText: '@',
                  ),
                ),
                const SizedBox(height: 10),

                TextFormField(
                  controller: _addressController,
                  enabled: !_submitting,
                  maxLength: 250,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Buluşma Noktası / Adres (İsteğe Bağlı)',
                  ),
                ),
                const SizedBox(height: 10),

                TextFormField(
                  controller: _descriptionController,
                  enabled: !_submitting,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Kısa Tanıtım (İsteğe Bağlı)',
                    hintText:
                        'Topluluğunuzun faaliyetleri, buluşma günleri ve katılım bilgileri hakkında kısa bilgi...',
                  ),
                  validator: (v) => Validators.optionalText(
                    v,
                    fieldName: 'Tanıtım',
                    maxLength: 500,
                  ),
                ),

                if (existing == null) ...[
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: _acceptedTerms,
                    onChanged: _submitting
                        ? null
                        : (v) => setState(() => _acceptedTerms = v ?? false),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('Okudum ve kabul ediyorum: '),
                        GestureDetector(
                          onTap: () =>
                              ExternalLauncher.openWebUrl(AppConfig.kvkkUrl),
                          child: Text(
                            'KVKK Aydınlatma Metni',
                            style: TextStyle(
                              color: theme.colorScheme.primary,
                              decoration: TextDecoration.underline,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Text(' ve '),
                        GestureDetector(
                          onTap: () =>
                              ExternalLauncher.openWebUrl(AppConfig.termsUrl),
                          child: Text(
                            'Kullanım Koşulları',
                            style: TextStyle(
                              color: theme.colorScheme.primary,
                              decoration: TextDecoration.underline,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed:
                      _submitting ? null : () => _submit(existing, selectedCityId),
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          existing == null
                              ? 'Başvuruyu Gönder'
                              : existing.isRejected
                                  ? 'Güncelle ve Tekrar Gönder'
                                  : 'Değişiklikleri Kaydet',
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

class _PendingStatusView extends StatelessWidget {
  const _PendingStatusView({
    required this.business,
    required this.onEdit,
  });

  final Business business;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 32,
                  backgroundColor: Color(0xFFFFF8EB),
                  child: Icon(
                    Icons.hourglass_top_rounded,
                    size: 32,
                    color: Color(0xFFB54708),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Başvurunuz İncelemede',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '"${business.name}" için topluluk hesabı başvurunuz alındı. '
                  'Onaylandığında etkinlik ve duyuru yayınlayabilirsiniz (genellikle 24 saat içinde).',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Başvuru Bilgilerini Düzenle'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovedInfoView extends StatelessWidget {
  const _ApprovedInfoView({
    required this.business,
    required this.onOpenDashboard,
  });

  final Business business;
  final VoidCallback onOpenDashboard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Icon(
                    Icons.verified_rounded,
                    size: 32,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '${business.name} Onaylı!',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Topluluk hesabın aktif. Topluluk panelinden hemen etkinlik ve duyuru yayınlayabilirsin.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: onOpenDashboard,
                  child: const Text('Topluluk Paneline Git'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
