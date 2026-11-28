import 'package:flutter_test/flutter_test.dart';
import 'package:remotecontrol/services/win32_input_service.dart';

void main() {
  group('ScrollWheelAccumulator', () {
    test('one notch of pixels gives one wheel delta', () {
      final accumulator = ScrollWheelAccumulator();

      final units = accumulator.add(40, 40, 1.0, 0);

      expect(units.horizontal, 120);
      expect(units.vertical, 120);
    });

    test('scroll speed scales the units', () {
      final accumulator = ScrollWheelAccumulator();

      expect(accumulator.add(0, 40, 2.5, 0).vertical, 300);
      expect(accumulator.add(0, 40, 0.1, 0).vertical, 12);
    });

    test('keeps the sign of each axis', () {
      final accumulator = ScrollWheelAccumulator();

      final units = accumulator.add(-20, 10, 1.0, 0);

      expect(units.horizontal, -60);
      expect(units.vertical, 30);
    });

    test('rounds toward zero and carries the remainder to the next call', () {
      final accumulator = ScrollWheelAccumulator();

      // 0.1 px * 3 units/px = 0.3 units per call
      expect(accumulator.add(0, 0.1, 1.0, 0).vertical, 0);
      expect(accumulator.add(0, 0.1, 1.0, 0).vertical, 0);
      expect(accumulator.add(0, 0.1, 1.0, 0).vertical, 0);
      expect(accumulator.add(0, 0.1, 1.0, 0).vertical, 1);
    });

    test('negative remainders round toward zero too', () {
      final accumulator = ScrollWheelAccumulator();

      expect(accumulator.add(-0.25, 0, 1.0, 0).horizontal, 0);
      expect(accumulator.add(-0.25, 0, 1.0, 0).horizontal, -1);
    });

    test('axes keep separate remainders', () {
      final accumulator = ScrollWheelAccumulator();

      accumulator.add(0.2, 0, 1.0, 0);
      final units = accumulator.add(0, 0.2, 1.0, 0);

      expect(units.horizontal, 0);
      expect(units.vertical, 0);
      expect(accumulator.add(0.2, 0.2, 1.0, 0), (horizontal: 1, vertical: 1));
    });

    test('acceleration gain grows with the drag length', () {
      final accumulator = ScrollWheelAccumulator();

      // 20 px at acceleration 1: gain = 1 + 1 * 20 / 10 = 3, so 20 * 3 * 3 = 180
      expect(accumulator.add(0, 20, 1.0, 1.0).vertical, 180);
    });

    test('acceleration applies the same gain to both axes', () {
      final accumulator = ScrollWheelAccumulator();

      // 30x40 px is 50 px long: gain = 1 + 1 * 50 / 10 = 6
      final units = accumulator.add(30, 40, 1.0, 1.0);

      expect(units.horizontal, 30 * 6 * 3);
      expect(units.vertical, 40 * 6 * 3);
    });

    test('total units match the total distance over many small drags', () {
      final accumulator = ScrollWheelAccumulator();
      var total = 0;

      for (var i = 0; i < 400; i++) {
        total += accumulator.add(0, 0.1, 1.0, 0).vertical;
      }

      // 400 * 0.1 px = 40 px = one notch; floating point may lose the last unit.
      expect(total, inInclusiveRange(119, 120));
    });
  });
}
