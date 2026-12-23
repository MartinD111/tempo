part of 'section_engine.dart';

/// Time-weighted GPS speed across observed intervals of a manual drive.
final class TripSpeedAverage {
  TripSpeedAverage({this.offsetKmh = 0});

  final double offsetKmh;
  static const _maxGapMs = 4000;
  PositionFix? _anchor;
  bool? _usesMonotonic;
  int? _integratedThroughMs;
  int _observedMs = 0;
  double _speedTime = 0;

  double? get kmh => _observedMs == 0
      ? null
      : _shown(_speedTime / _observedMs * 3.6, offsetKmh);

  void add(PositionFix fix, {required int nowMs}) {
    final receiptAge = fix.receivedMs - fix.timestampMs;
    if (!fix._hasReportedPosition ||
        !fix._hasSpeed ||
        fix._time < 0 ||
        fix.timestampMs > nowMs ||
        receiptAge < 0 ||
        receiptAge > PositionFix._maxReceiptAgeMs) {
      breakContinuity();
      return;
    }

    final usesMonotonic = fix.monotonicMs != null;
    _usesMonotonic ??= usesMonotonic;
    final integratedThrough = _integratedThroughMs;
    if (_usesMonotonic != usesMonotonic ||
        (integratedThrough != null && fix._time < integratedThrough)) {
      breakContinuity();
      return;
    }

    final last = _anchor;
    if (last != null &&
        fix.timestampMs == last.timestampMs &&
        fix.monotonicMs == last.monotonicMs) {
      return;
    }
    _anchor = fix;
    if (last == null) return;

    final duration = fix._time - last._time;
    final wallDuration = fix.timestampMs - last.timestampMs;
    if (duration <= 0 ||
        duration > _maxGapMs ||
        wallDuration <= 0 ||
        (duration - wallDuration).abs() > 1000) {
      return;
    }
    _speedTime += (last.speedMps + fix.speedMps) * 0.5 * duration;
    _observedMs += duration;
    _integratedThroughMs = fix._time;
  }

  // Keep the last integrated endpoint across a break to avoid overlapping intervals.
  void breakContinuity() => _anchor = null;

  void reset() {
    breakContinuity();
    _usesMonotonic = null;
    _integratedThroughMs = null;
    _observedMs = 0;
    _speedTime = 0;
  }
}
