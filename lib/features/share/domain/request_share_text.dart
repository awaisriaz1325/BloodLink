import 'package:bloodlink/features/requests/domain/blood_request.dart';

/// The text sent when a request is shared. It carries the request only:
/// never a phone number, name or location of a person.
String requestShareText(BloodRequest r, {required DateTime now}) {
  final units = '${r.units} ${r.units == 1 ? 'unit' : 'units'}';
  return 'Urgent blood request: ${r.bloodGroup.label}, $units at '
      '${r.hospitalName}. ${r.urgency.label} · ${r.timeLeftLabel(now)}.\n'
      'Shared from BloodLink, a donor network for Rawalpindi and Islamabad. '
      'Donors can offer help in the app.';
}
