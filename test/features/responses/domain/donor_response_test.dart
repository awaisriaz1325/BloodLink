import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('status wire names', () {
    expect(ResponseStatus.fromWire('en_route'), ResponseStatus.enRoute);
    expect(ResponseStatus.enRoute.wire, 'en_route');
    expect(ResponseStatus.offered.wire, 'offered');
    expect(ResponseStatus.fromWire('x'), isNull);
    expect(ResponseStatus.fromWire(null), isNull);
    for (final s in ResponseStatus.values) {
      expect(ResponseStatus.fromWire(s.wire), s);
    }
  });

  test('status labels', () {
    expect(ResponseStatus.offered.label, 'Waiting for confirmation');
    expect(ResponseStatus.enRoute.label, 'On my way');
  });

  test('WhatsApp needs digits only', () {
    const card = ContactCard(name: 'Sara', phone: '+923001234567');
    expect(card.whatsAppDigits, '923001234567');
  });
}
