import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A single completed average-speed section measurement stored locally on device.
@immutable
class DriveHistoryRecord {
  const DriveHistoryRecord({
    required this.id,
    required this.sectionId,
    required this.highway,
    required this.sectionName,
    required this.direction,
    required this.averageSpeedKmh,
    required this.speedLimitKmh,
    required this.lengthMeters,
    required this.durationSeconds,
    required this.completedAt,
  });

  final String id;
  final String sectionId;
  final String highway;
  final String sectionName;
  final String direction;
  final double averageSpeedKmh;
  final int speedLimitKmh;
  final int lengthMeters;
  final int durationSeconds;
  final DateTime completedAt;

  bool get isWithinLimit => averageSpeedKmh.round() <= speedLimitKmh;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'sectionId': sectionId,
    'highway': highway,
    'sectionName': sectionName,
    'direction': direction,
    'averageSpeedKmh': averageSpeedKmh,
    'speedLimitKmh': speedLimitKmh,
    'lengthMeters': lengthMeters,
    'durationSeconds': durationSeconds,
    'completedAt': completedAt.toUtc().toIso8601String(),
  };

  factory DriveHistoryRecord.fromJson(Map<String, Object?> json) {
    return DriveHistoryRecord(
      id: json['id']! as String,
      sectionId: json['sectionId'] as String? ?? '',
      highway: json['highway'] as String? ?? '',
      sectionName: json['sectionName'] as String? ?? '',
      direction: json['direction'] as String? ?? '',
      averageSpeedKmh: (json['averageSpeedKmh']! as num).toDouble(),
      speedLimitKmh: (json['speedLimitKmh']! as num).toInt(),
      lengthMeters: (json['lengthMeters'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      completedAt: DateTime.parse(json['completedAt']! as String).toLocal(),
    );
  }
}

/// On-device local drive history persisted in [SharedPreferences].
/// No data ever leaves the user's phone.
class DriveHistoryStore extends ChangeNotifier {
  static const String storageKey = 'tempo_drive_history_v1';
  static const int maxRecords = 200;

  SharedPreferences? _prefs;
  final List<DriveHistoryRecord> _records = <DriveHistoryRecord>[];
  bool _loaded = false;
  bool _disposed = false;

  bool get loaded => _loaded;
  List<DriveHistoryRecord> get records =>
      List<DriveHistoryRecord>.unmodifiable(_records);

  int get total => _records.length;

  int get withinLimitCount =>
      _records.where((DriveHistoryRecord r) => r.isWithinLimit).length;

  int get overLimitCount => total - withinLimitCount;

  int? get compliancePercent =>
      total > 0 ? ((withinLimitCount / total) * 100).round() : null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load([SharedPreferences? prefs]) async {
    try {
      final p = prefs ?? _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      final raw = p.getString(storageKey);
      _records.clear();
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List<Object?>) {
          for (final item in decoded) {
            if (item is Map<String, Object?>) {
              try {
                _records.add(DriveHistoryRecord.fromJson(item));
              } on Exception {
                // Skip individual malformed rows without losing the rest.
              }
            }
          }
        }
      }
      _records.sort(
        (DriveHistoryRecord a, DriveHistoryRecord b) =>
            b.completedAt.compareTo(a.completedAt),
      );
      if (_records.length > maxRecords) {
        _records.removeRange(maxRecords, _records.length);
      }
    } on Exception {
      // Keep in-memory state if storage is temporarily unavailable.
    } finally {
      _loaded = true;
      _notify();
    }
  }

  Future<void> add(DriveHistoryRecord record) async {
    _records.insert(0, record);
    if (_records.length > maxRecords) {
      _records.removeRange(maxRecords, _records.length);
    }
    _notify();
    await _persist();
  }

  Future<void> deleteById(String id) async {
    _records.removeWhere((DriveHistoryRecord r) => r.id == id);
    _notify();
    await _persist();
  }

  Future<void> clearAll() async {
    _records.clear();
    _notify();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      final encoded = jsonEncode(
        _records.map((DriveHistoryRecord r) => r.toJson()).toList(),
      );
      await p.setString(storageKey, encoded);
    } on Exception {
      // Ignore storage write errors in non-critical UI history.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
