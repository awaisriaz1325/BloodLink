/// Why a user reported a request. No free text, so nobody can paste
/// contact details or abuse into a report.
enum ReportReason {
  fake('Looks fake or spam'),
  wrongDetails('Wrong hospital or details'),
  contactInPost('Asks for money or private contact'),
  other('Something else');

  const ReportReason(this.title);

  final String title;

  /// The value stored in Firestore (matches the security rules).
  String get wire => switch (this) {
    fake => 'fake',
    wrongDetails => 'wrong_details',
    contactInPost => 'contact_in_post',
    other => 'other',
  };

  static ReportReason? fromWire(String? value) {
    for (final r in values) {
      if (r.wire == value) return r;
    }
    return null;
  }
}

/// An open report, as the admin sees it.
class RequestReport {
  const RequestReport({
    required this.id,
    required this.requestId,
    required this.reporterUid,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String requestId;
  final String reporterUid;
  final ReportReason reason;
  final DateTime createdAt;

  /// One report per person per request: the document id says so.
  static String idFor(String requestId, String reporterUid) =>
      '${requestId}_$reporterUid';
}
