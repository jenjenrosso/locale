import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/image_uploader.dart';
import '../data/business_repository.dart';
import '../domain/business.dart';
import '../domain/business_post.dart';

final businessRepositoryProvider = Provider<BusinessRepository>((ref) {
  return BusinessRepository(ref.watch(supabaseClientProvider));
});

final imageUploaderProvider = Provider<ImageUploader>((ref) {
  return ImageUploader(ref.watch(supabaseClientProvider));
});

final businessByIdProvider = FutureProvider.family<Business?, String>(
  (ref, businessId) async {
    return ref.watch(businessRepositoryProvider).fetchBusinessById(businessId);
  },
);

/// Giriş yapmış kullanıcının (varsa) kendi kurumsal hesabı.
final myBusinessProvider = FutureProvider<Business?>((ref) async {
  final user = ref.watch(currentAuthUserProvider);
  if (user == null) return null;
  return ref.watch(businessRepositoryProvider).fetchMyBusiness(user.id);
});

/// İşletme panelinde gösterilen tüm ilanlar (yayında + süresi dolmuş + kapatılmış + kaldırılmış).
final myBusinessPostsProvider = FutureProvider<List<BusinessPost>>((ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null) return const [];
  return ref.watch(businessRepositoryProvider).fetchMyPosts(business.id);
});
