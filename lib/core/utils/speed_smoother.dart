/// Lightweight display-only exponential moving average (EMA) smoother for
/// instantaneous GPS speed.
///
/// Notes:
/// - Does NOT apply any artificial positive calibration offset to mimic a
///   vehicle speedometer (car dashboards over-read by regulation UN ECE R39).
/// - Is NEVER fed into section average speed calculations (`v = s / t`).
/// - Seeds immediately on the first valid sample so initial readings are exact.
final class SpeedSmoother {
  SpeedSmoother({this.alpha = 0.65, this.deadbandKmh = 1.5});

  final double alpha;
  final double deadbandKmh;
  double? _value;

  double? get current => _value;

  double add(double rawKmh) {
    if (!rawKmh.isFinite || rawKmh < 0) {
      return _value ?? 0.0;
    }
    if (rawKmh < deadbandKmh) {
      _value = 0.0;
      return 0.0;
    }
    final previous = _value;
    if (previous == null || previous < deadbandKmh) {
      _value = rawKmh;
    } else {
      _value = alpha * rawKmh + (1.0 - alpha) * previous;
    }
    return _value!;
  }

  void reset() {
    _value = null;
  }
}
