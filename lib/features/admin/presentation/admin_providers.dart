import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../../business/domain/business.dart';
import '../data/admin_repository.dart';
import '../domain/admin_report.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(ref.watch(supabaseClientProvider));
});

final pendingBusinessesProvider = FutureProvider<List<Business>>((ref) async {
  return ref.watch(adminRepositoryProvider).fetchPendingBusinesses();
});

final openReportsProvider = FutureProvider<List<AdminReport>>((ref) async {
  return ref.watch(adminRepositoryProvider).fetchOpenReports();
});
