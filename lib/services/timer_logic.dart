import 'package:drift/drift.dart';
import '../database/database.dart';

class TimerLogic {
  static Future<void> startWork(AppDatabase db) async {
    final active = await db.getActiveEntry();
    if (active != null) return;

    await db.insertEntry(TimeEntriesCompanion.insert(
      type: EntryType.work,
      startTime: DateTime.now(),
    ));
  }

  static Future<void> startBreak(AppDatabase db) async {
    final active = await db.getActiveEntry();
    if (active == null || active.type != EntryType.work) return;

    await db.updateEntry(active.copyWith(
      endTime: Value(DateTime.now()),
      durationInSeconds: DateTime.now().difference(active.startTime).inSeconds,
    ));

    await db.insertEntry(TimeEntriesCompanion.insert(
      type: EntryType.breakTime,
      startTime: DateTime.now(),
    ));
  }

  static Future<void> resumeWork(AppDatabase db) async {
    final active = await db.getActiveEntry();
    if (active == null || active.type != EntryType.breakTime) return;

    await db.updateEntry(active.copyWith(
      endTime: Value(DateTime.now()),
      durationInSeconds: DateTime.now().difference(active.startTime).inSeconds,
    ));

    await db.insertEntry(TimeEntriesCompanion.insert(
      type: EntryType.work,
      startTime: DateTime.now(),
    ));
  }

  static Future<void> stopAll(AppDatabase db) async {
    final active = await db.getActiveEntry();
    if (active == null) return;

    await db.updateEntry(active.copyWith(
      endTime: Value(DateTime.now()),
      durationInSeconds: DateTime.now().difference(active.startTime).inSeconds,
    ));
  }
}
