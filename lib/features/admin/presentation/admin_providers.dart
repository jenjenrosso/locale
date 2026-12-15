import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../../business/domain/business.dart';
import '../../feed/domain/feed_post.dart';
import '../data/admin_repository.dart';
import '../domain/admin_overview_metrics.dart';
import '../domain/admin_report.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(ref.watch(supabaseClientProvider));
});

final adminOverviewProvider = FutureProvider<AdminOverviewMetrics>((ref) async {
  return ref.watch(adminRepositoryProvider).fetchOverviewMetrics();
});

final pendingBusinessesProvider = FutureProvider<List<Business>>((ref) async {
  return ref.watch(adminRepositoryProvider).fetchPendingBusinesses();
});

final openReportsProvider = FutureProvider<List<AdminReport>>((ref) async {
  return ref.watch(adminRepositoryProvider).fetchOpenReports();
});

final adminAllActivePostsProvider = FutureProvider<List<FeedPost>>((ref) async {
  return ref.watch(adminRepositoryProvider).fetchAllActivePosts();
});

final adminAllBusinessesProvider = FutureProvider<List<Business>>((ref) async {
  return ref.watch(adminRepositoryProvider).fetchAllBusinesses();
});
