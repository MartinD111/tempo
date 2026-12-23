import '../../domain/section_engine.dart';

/// Result of the smart pacing calculation for an active highway section.
class PacingGuidance {
  const PacingGuidance({
    required this.isOverLimit,
    required this.isRecoverable,
    required this.targetSpeedKmh,
    required this.reserveKmh,
  });

  /// True when current average speed exceeds the speed limit.
  final bool isOverLimit;

  /// True when slowing down to at least [minSafeHighwaySpeedKmh] (60 km/h)
  /// can still bring the final section average back at or below the limit.
  final bool isRecoverable;

  /// Exact target speed in km/h required over the remaining distance.
  /// Clamped to at least [minSafeHighwaySpeedKmh] when displayed.
  final int targetSpeedKmh;

  /// Positive speed margin below limit when under or equal to limit.
  final int reserveKmh;

  static const int minSafeHighwaySpeedKmh = 60;
}

/// Pure mathematical smart pacing calculator.
///
/// Given:
/// - `D_total` = [totalLengthMeters]
/// - `V_limit` = [speedLimitKmh]
/// - `T_elapsed` = [elapsedSeconds]
/// - `D_rem` = [remainingMeters]
///
/// Formulas:
/// - Minimum legal total time: `T_min = D_total / V_limit`
/// - Remaining time budget: `T_rem = T_min - T_elapsed`
/// - Required target speed: `V_target = D_rem / T_rem`
abstract final class PacingCalculator {
  static PacingGuidance calculate({
    required double totalLengthMeters,
    required int speedLimitKmh,
    required double elapsedSeconds,
    required double remainingMeters,
    required double currentAverageKmh,
  }) {
    final limitMps = speedLimitKmh / 3.6;
    final minLegalSeconds = totalLengthMeters / limitMps;
    final remainingBudgetSeconds = minLegalSeconds - elapsedSeconds;

    if (roundKmh(currentAverageKmh) <= speedLimitKmh) {
      final reserve = (speedLimitKmh - roundKmh(currentAverageKmh)).clamp(0, 999);
      return PacingGuidance(
        isOverLimit: false,
        isRecoverable: true,
        targetSpeedKmh: speedLimitKmh,
        reserveKmh: reserve,
      );
    }

    if (remainingMeters <= 10.0 || remainingBudgetSeconds <= 0.5) {
      return const PacingGuidance(
        isOverLimit: true,
        isRecoverable: false,
        targetSpeedKmh: PacingGuidance.minSafeHighwaySpeedKmh,
        reserveKmh: 0,
      );
    }

    final requiredMps = remainingMeters / remainingBudgetSeconds;
    final requiredKmh = requiredMps * 3.6;

    if (requiredKmh < PacingGuidance.minSafeHighwaySpeedKmh) {
      return const PacingGuidance(
        isOverLimit: true,
        isRecoverable: false,
        targetSpeedKmh: PacingGuidance.minSafeHighwaySpeedKmh,
        reserveKmh: 0,
      );
    }

    final clampedTarget = requiredKmh
        .floor()
        .clamp(PacingGuidance.minSafeHighwaySpeedKmh, speedLimitKmh);

    return PacingGuidance(
      isOverLimit: true,
      isRecoverable: true,
      targetSpeedKmh: clampedTarget,
      reserveKmh: 0,
    );
  }
}
