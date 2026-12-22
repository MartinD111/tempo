import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/data/drive_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('DriveHistoryStore persists, computes summary, deletes, and clears', () async {
    final store = DriveHistoryStore();
    await store.load();
    expect(store.loaded, isTrue);
    expect(store.total, 0);
    expect(store.compliancePercent, isNull);

    final now = DateTime(2026, 12, 22, 14, 30);
    await store.add(
      DriveHistoryRecord(
        id: '1',
        sectionId: 'a1-logatec-vrhnika-lj',
        highway: 'A1',
        sectionName: 'Logatec – Vrhnika',
        direction: 'smer Ljubljana',
        averageSpeedKmh: 124.4,
        speedLimitKmh: 130,
        lengthMeters: 7187,
        durationSeconds: 208,
        completedAt: now,
      ),
    );
    await store.add(
      DriveHistoryRecord(
        id: '2',
        sectionId: 'a1-podmilj-locica-mb',
        highway: 'A1',
        sectionName: 'Podmilj – Ločica (Trojane)',
        direction: 'smer Maribor',
        averageSpeedKmh: 108.2,
        speedLimitKmh: 100,
        lengthMeters: 11827,
        durationSeconds: 393,
        completedAt: now.add(const Duration(minutes: 20)),
      ),
    );

    expect(store.total, 2);
    expect(store.withinLimitCount, 1);
    expect(store.overLimitCount, 1);
    expect(store.compliancePercent, 50);

    // Reload into a fresh store instance to verify SharedPreferences persistence.
    final reloaded = DriveHistoryStore();
    await reloaded.load();
    expect(reloaded.total, 2);
    expect(reloaded.records.first.id, '2');
    expect(reloaded.records.last.id, '1');

    await reloaded.deleteById('2');
    expect(reloaded.total, 1);
    expect(reloaded.compliancePercent, 100);

    await reloaded.clearAll();
    expect(reloaded.total, 0);
    final afterClear = DriveHistoryStore();
    await afterClear.load();
    expect(afterClear.total, 0);
  });
}
