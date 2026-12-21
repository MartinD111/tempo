import '../database/app_database.dart';
import '../models/drive_state.dart';

/// Local on-device repository for completed section history (zero network/cloud sync).
class HistoryRepository {
  HistoryRepository(this._database);

  final AppDatabase _database;

  Stream<List<SectionRecord>> watchHistory() => _database.watchAllRecords();

  Future<int> saveCompletedSection(CompletedSectionSummary summary) {
    return _database.insertRecord(
      SectionRecordsCompanion.insert(
        sectionId: summary.section.id,
        highway: summary.section.highway,
        sectionName: summary.section.name,
        direction: summary.section.direction,
        averageSpeedKmh: summary.finalAverageSpeedKmh,
        speedLimitKmh: summary.section.speedLimitKmh,
        lengthMeters: summary.section.lengthMeters,
        durationSeconds: summary.durationSeconds,
        completedAt: summary.completedAt,
      ),
    );
  }

  Future<void> deleteById(int id) => _database.deleteRecordById(id);

  Future<void> clearAll() => _database.deleteAllRecords();
}
