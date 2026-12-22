import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/core/utils/speed_smoother.dart';

void main() {
  test('SpeedSmoother seeds first sample exactly, smooths noise, deadbands low speed, and resets', () {
    final s = SpeedSmoother(alpha: 0.65, deadbandKmh: 1.5);
    expect(s.current, isNull);
    expect(s.add(72.0), 72.0);

    final second = s.add(76.0);
    expect(second, closeTo(0.65 * 76.0 + 0.35 * 72.0, 1e-6));

    expect(s.add(0.8), 0.0);
    expect(s.current, 0.0);

    // Leaving deadband jumps immediately to valid speed instead of dragging from 0.
    expect(s.add(40.0), 40.0);

    s.reset();
    expect(s.current, isNull);
  });
}
