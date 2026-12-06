import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/constants/business_categories.dart';
import '../../../core/constants/report_reasons.dart';

part 'admin_report.freezed.dart';
part 'admin_report.g.dart';

/// `public.admin_reports_view` üzerinden dönen yönetici şikayet satırı.
@freezed
abstract class AdminReport with _$AdminReport {
  const AdminReport._();

  const factory AdminReport({
    required String id,
    required String postId,
    String? reporterUserId,
    required String reason,
    @Default('') String note,
    required String status,
    required DateTime createdAt,
    required String postTitle,
    required String postType,
    required String postStatus,
    String? postImageUrl,
    required String postDescription,
    required String businessId,
    required String businessName,
  }) = _AdminReport;

  factory AdminReport.fromJson(Map<String, dynamic> json) =>
      _$AdminReportFromJson(json);

  ReportReason get reasonEnum => ReportReason.fromValue(reason);
  PostType get postTypeEnum => PostType.fromValue(postType);
}
