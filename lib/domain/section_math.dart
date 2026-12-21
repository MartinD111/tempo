part of 'section_engine.dart';

/// Mathematical diagnostics only. Never suggest acceleration or show "credit".
abstract final class SectionMath {
  static bool _valid(
    double total,
    double covered,
    double seconds,
    double speed,
  ) =>
      total.isFinite &&
      covered.isFinite &&
      seconds.isFinite &&
      speed.isFinite &&
      covered > 0 &&
      covered < total &&
      seconds > 0 &&
      speed > 0;

  static double? threshold(
    double total,
    double covered,
    double seconds,
    double limit,
  ) {
    if (!_valid(total, covered, seconds, limit)) return null;
    final budget = 3.6 * total / limit - seconds;
    if (budget <= 0) return null;
    final value = 3.6 * (total - covered) / budget;
    return value.isFinite && value < limit ? value : null;
  }

  static int? conservative(
    double total,
    double covered,
    double seconds,
    double limit,
  ) {
    final value = threshold(total, covered, seconds, limit);
    if (value == null || value < math.max(60, 0.75 * limit)) return null;
    return value.floor();
  }

  static double? prediction(
    double total,
    double covered,
    double seconds,
    double speed,
  ) {
    if (!_valid(total, covered, seconds, speed)) return null;
    final value = 3.6 * total / (seconds + 3.6 * (total - covered) / speed);
    return value.isFinite ? value : null;
  }
}
