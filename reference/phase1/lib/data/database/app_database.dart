import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Persisted local record of a completed Slovenian average-speed section.
class SectionRecords extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sectionId => text()();
  TextColumn get highway => text()();
  TextColumn get sectionName => text()();
  TextColumn get direction => text()();
  RealColumn get averageSpeedKmh => real()();
  IntColumn get speedLimitKmh => integer()();
  IntColumn get lengthMeters => integer()();
  IntColumn get durationSeconds => integer()();
  DateTimeColumn get completedAt => dateTime()();
}

@DriftDatabase(tables: [SectionRecords])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'sekcijsko_merjenje_db');
  }

  Stream<List<SectionRecord>> watchAllRecords() {
    return (select(sectionRecords)
          ..orderBy(<OrderingTerm Function(SectionRecords)>[
            (SectionRecords t) => OrderingTerm.desc(t.completedAt),
            (SectionRecords t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  Future<List<SectionRecord>> getAllRecords() {
    return (select(sectionRecords)
          ..orderBy(<OrderingTerm Function(SectionRecords)>[
            (SectionRecords t) => OrderingTerm.desc(t.completedAt),
            (SectionRecords t) => OrderingTerm.desc(t.id),
          ]))
        .get();
  }

  Future<int> insertRecord(SectionRecordsCompanion entry) {
    return into(sectionRecords).insert(entry);
  }

  Future<int> deleteRecordById(int id) {
    return (delete(sectionRecords)..where((SectionRecords t) => t.id.equals(id)))
        .go();
  }

  Future<int> deleteAllRecords() {
    return delete(sectionRecords).go();
  }
}
