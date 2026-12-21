/// Slovenian locale formatters (zero external intl/network dependency).
abstract final class SlovenianFormatters {
  /// Formats a decimal with one digit and Slovenian comma, e.g. `7,2`.
  static String km1(double kilometers) {
    final safe = kilometers < 0 ? 0.0 : kilometers;
    return safe.toStringAsFixed(1).replaceAll('.', ',');
  }

  /// Formats meters into Slovenian kilometers with 1 decimal, e.g. `7,2`.
  static String metersToKm1(double meters) => km1(meters / 1000.0);

  /// Formats remaining seconds into `X min Y s`.
  static String durationMinSec(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = safe ~/ 60;
    final seconds = safe % 60;
    if (minutes == 0) {
      return '$seconds s';
    }
    return '$minutes min $seconds s';
  }

  /// Formats a timestamp for the history list (`Danes, 08:14`, `Včeraj, 17:52`, `18. 12., 16:05`).
  static String historyTimestamp(DateTime dateTime, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final target = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final diffDays = today.difference(target).inDays;

    final hh = dateTime.hour.toString().padLeft(2, '0');
    final mm = dateTime.minute.toString().padLeft(2, '0');
    final time = '$hh:$mm';

    if (diffDays == 0) return 'Danes, $time';
    if (diffDays == 1) return 'Včeraj, $time';
    return '${dateTime.day}. ${dateTime.month}., $time';
  }
}
