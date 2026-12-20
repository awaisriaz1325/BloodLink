import 'package:bloodlink/features/shake/domain/shake_detector.dart';
import 'package:flutter_test/flutter_test.dart';

final _t0 = DateTime(2026, 12, 20, 12);
DateTime _ms(int ms) => _t0.add(Duration(milliseconds: ms));

void main() {
  test('two strong jolts 250 ms–1 s apart make a shake', () {
    final d = ShakeDetector();
    expect(d.add(18, 0, 0, _ms(0)), isFalse);
    expect(d.add(0, 17, 0, _ms(400)), isTrue);
  });

  test('gentle movement never counts', () {
    final d = ShakeDetector();
    for (var i = 0; i < 50; i++) {
      expect(d.add(6, 6, 6, _ms(i * 100)), isFalse); // about 10 m/s²
    }
  });

  test('one long jolt (readings too close) is not a shake', () {
    final d = ShakeDetector();
    expect(d.add(20, 0, 0, _ms(0)), isFalse);
    expect(d.add(20, 0, 0, _ms(100)), isFalse);
    expect(d.add(20, 0, 0, _ms(200)), isFalse);
  });

  test('jolts more than 1 s apart start over', () {
    final d = ShakeDetector();
    expect(d.add(20, 0, 0, _ms(0)), isFalse);
    expect(d.add(20, 0, 0, _ms(1500)), isFalse); // new first jolt
    expect(d.add(20, 0, 0, _ms(1900)), isTrue);
  });

  test('3 s of quiet after a shake', () {
    final d = ShakeDetector();
    d
      ..add(20, 0, 0, _ms(0))
      ..add(20, 0, 0, _ms(400));
    expect(d.add(20, 0, 0, _ms(1000)), isFalse);
    expect(d.add(20, 0, 0, _ms(1500)), isFalse);
    expect(d.add(20, 0, 0, _ms(3500)), isFalse);
    expect(d.add(20, 0, 0, _ms(3900)), isTrue);
  });
}
