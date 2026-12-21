import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/core/theme/app_theme.dart';
import 'package:sekcijsko_merjenje/core/utils/geo_math.dart';
import 'package:sekcijsko_merjenje/core/utils/pacing_calculator.dart';
import 'package:sekcijsko_merjenje/core/utils/slovenian_formatters.dart';

void main() {
  group('GeoMath', () {
    test('rejects opposite highway lane headings beyond ±45°', () {
      // A1 Podmilj -> Ločica (smer Maribor) heading is 104.7°, opposite lane is 284.7°
      expect(GeoMath.isHeadingAligned(104.7, 104.7), isTrue);
      expect(GeoMath.isHeadingAligned(140.0, 104.7), isTrue);
      expect(GeoMath.isHeadingAligned(65.0, 104.7), isTrue);
      expect(GeoMath.isHeadingAligned(284.7, 104.7), isFalse);
      expect(GeoMath.isHeadingAligned(350.0, 10.0), isTrue); // wrap-around 0°/360°
    });

    test('computes realistic distance across A1 Logatec - Vrhnika corridor', () {
      final meters = GeoMath.distanceMeters(
        45.912661,
        14.260541,
        45.963363,
        14.305087,
      );
      expect(meters, greaterThan(6400));
      expect(meters, lessThan(7300));
    });

    test('projects midpoint progress accurately along polyline', () {
      final poly = <List<double>>[
        <double>[46.1886, 14.8861],
        <double>[46.1835, 14.8490],
        <double>[46.1765, 14.7960],
      ];
      final mid = GeoMath.interpolatePolyline(poly, 0.5);
      final progressed = GeoMath.progressAlongPolylineMeters(
        mid.lat,
        mid.lng,
        poly,
        7200,
      );
      expect(progressed, closeTo(3600, 50));
    });
  });

  group('PacingCalculator', () {
    test('reports safe reserve when average speed is below limit', () {
      final res = PacingCalculator.calculate(
        totalLengthMeters: 7200,
        speedLimitKmh: 100,
        elapsedSeconds: 180,
        remainingMeters: 2400,
        currentAverageKmh: 96,
      );
      expect(res.isOverLimit, isFalse);
      expect(res.isRecoverable, isTrue);
      expect(res.reserveKmh, 4);
    });

    test('calculates exact required recovery speed when over limit', () {
      // Total 7.2 km at 100 km/h -> T_min = 259.2 s
      // Suppose 5.1 km driven at 104 km/h -> T_elapsed = 176.538 s
      // Remaining = 2.1 km, T_rem = 82.662 s -> V_target = 91.45 km/h -> 91 km/h
      const elapsed = 5100 / (104 / 3.6);
      final res = PacingCalculator.calculate(
        totalLengthMeters: 7200,
        speedLimitKmh: 100,
        elapsedSeconds: elapsed,
        remainingMeters: 2100,
        currentAverageKmh: 104,
      );
      expect(res.isOverLimit, isTrue);
      expect(res.isRecoverable, isTrue);
      expect(res.targetSpeedKmh, 91);
    });

    test('warns unrecoverable when required speed drops below 60 km/h', () {
      // Total 7.2 km at 100 km/h -> T_min = 259.2 s
      // 6.8 km driven at 130 km/h -> T_elapsed = 188.3 s, T_rem = 70.9 s
      // Remaining 0.4 km -> required speed = 20.3 km/h (< 60 km/h)
      const elapsed = 6800 / (130 / 3.6);
      final res = PacingCalculator.calculate(
        totalLengthMeters: 7200,
        speedLimitKmh: 100,
        elapsedSeconds: elapsed,
        remainingMeters: 400,
        currentAverageKmh: 130,
      );
      expect(res.isOverLimit, isTrue);
      expect(res.isRecoverable, isFalse);
      expect(res.targetSpeedKmh, PacingGuidance.minSafeHighwaySpeedKmh);
    });
  });

  group('Semantic colors & SlovenianFormatters', () {
    test('evaluates ±2 km/h borderline band correctly', () {
      expect(GlassThemeTokens.statusFor(97.9, 100), SpeedStatus.safe);
      expect(GlassThemeTokens.statusFor(98.0, 100), SpeedStatus.warn);
      expect(GlassThemeTokens.statusFor(102.0, 100), SpeedStatus.warn);
      expect(GlassThemeTokens.statusFor(102.1, 100), SpeedStatus.over);
    });

    test('formats Slovenian decimals and timestamps', () {
      expect(SlovenianFormatters.km1(7.2), '7,2');
      expect(SlovenianFormatters.durationMinSec(75), '1 min 15 s');
      final now = DateTime(2026, 12, 21, 14, 0);
      expect(
        SlovenianFormatters.historyTimestamp(
          DateTime(2026, 12, 21, 8, 14),
          now: now,
        ),
        'Danes, 08:14',
      );
      expect(
        SlovenianFormatters.historyTimestamp(
          DateTime(2026, 12, 20, 17, 52),
          now: now,
        ),
        'Včeraj, 17:52',
      );
    });
  });
}
