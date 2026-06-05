import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

part 'database.g.dart';

enum EntryType { work, breakTime }

class TimeEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get type => text().map(const EnumNameConverter<EntryType>(EntryType.values))();
  DateTimeColumn get startTime => dateTime()();
  DateTimeColumn get endTime => dateTime().nullable()();
  IntColumn get durationInSeconds => integer().withDefault(const Constant(0))();
}

@DriftDatabase(tables: [TimeEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'db.sqlite'));
      return NativeDatabase(file);
    });
  }

  // Queries
  Future<List<TimeEntry>> getAllEntries() => select(timeEntries).get();
  
  Future<int> insertEntry(TimeEntriesCompanion entry) => 
      into(timeEntries).insert(entry);

  Future updateEntry(TimeEntry entry) => update(timeEntries).replace(entry);

  Future<int> deleteEntry(TimeEntry entry) => delete(timeEntries).delete(entry);

  Stream<List<TimeEntry>> watchDayEntries(DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    
    return (select(timeEntries)
      ..where((t) => t.startTime.isBetweenValues(startOfDay, endOfDay))
      ..orderBy([(t) => OrderingTerm.desc(t.startTime)]))
      .watch();
  }

  Future<List<TimeEntry>> getEntriesInRange(DateTime start, DateTime end) {
    return (select(timeEntries)
      ..where((t) => t.startTime.isBetweenValues(start, end))
      ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
      .get();
  }

  Stream<List<TimeEntry>> watchEntriesInRange(DateTime start, DateTime end) {
    return (select(timeEntries)
      ..where((t) => t.startTime.isBetweenValues(start, end))
      ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
      .watch();
  }

  Future<TimeEntry?> getActiveEntry() {
    return (select(timeEntries)
      ..where((t) => t.endTime.isNull())
      ..limit(1))
      .getSingleOrNull();
  }

  Future<void> stopAllActiveEntries() async {
    final now = DateTime.now();
    final activeEntries = await (select(timeEntries)..where((t) => t.endTime.isNull())).get();
    
    for (var entry in activeEntries) {
      await updateEntry(entry.copyWith(
        endTime: Value(now),
        durationInSeconds: now.difference(entry.startTime).inSeconds,
      ));
    }
  }

  Future<void> clearDayEntries(DateTime date) async {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    
    await (delete(timeEntries)
      ..where((t) => t.startTime.isBetweenValues(startOfDay, endOfDay)))
      .go();
  }
}
