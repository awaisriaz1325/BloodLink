import 'package:bloodlink/features/admin/domain/report.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';

abstract interface class AdminRepository {
  /// The most recent requests in any status, newest first.
  Stream<List<BloodRequest>> watchRecentRequests();

  /// Changes only what is given. [status] may only close an open request
  /// (fulfilled or cancelled); the rules refuse anything else.
  Future<void> moderate(
    String requestId, {
    bool? verified,
    bool? flagged,
    RequestStatus? status,
  });

  Stream<List<RequestReport>> watchOpenReports();

  Future<void> resolveReport(String reportId);

  /// Any signed-in user with a profile. Fails if they already reported it.
  Future<void> report({
    required String requestId,
    required String reporterUid,
    required ReportReason reason,
  });
}
