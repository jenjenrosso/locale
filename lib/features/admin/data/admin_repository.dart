import 'package:supabase_flutter/supabase_flutter.dart';

import '../../business/domain/business.dart';
import '../domain/admin_report.dart';

class AdminRepository {
  AdminRepository(this._client);

  final SupabaseClient _client;

  Future<List<Business>> fetchPendingBusinesses() async {
    final rows = await _client
        .from('businesses')
        .select()
        .eq('verification_status', 'pending')
        .order('created_at', ascending: true);

    return (rows as List<dynamic>)
        .map((row) => Business.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<void> reviewBusiness({
    required String businessId,
    required bool approve,
    String? rejectionReason,
  }) async {
    await _client.rpc(
      'admin_review_business',
      params: {
        'p_business_id': businessId,
        'p_approve': approve,
        'p_rejection_reason': rejectionReason?.trim(),
      },
    );
  }

  Future<List<AdminReport>> fetchOpenReports() async {
    final rows = await _client
        .from('admin_reports_view')
        .select()
        .eq('status', 'open')
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map(
          (row) => AdminReport.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<void> resolveReport({
    required String reportId,
    required bool removePost,
  }) async {
    await _client.rpc(
      'admin_resolve_report',
      params: {
        'p_report_id': reportId,
        'p_remove_post': removePost,
      },
    );
  }
}
