import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';
import '../database/database.dart';
import '../services/timer_logic.dart';

final databaseProvider = Provider((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

class TimerState {
  final TimeEntry? activeEntry;
  final TimeEntry? orphanedEntry;
  final List<TimeEntry> todayEntries;
  final Duration totalWorkToday;
  final Duration totalBreakToday;
  final DateTime? goHomeTime;
  final bool isInitialized;
  final bool isResolvingOrphaned;

  TimerState({
    this.activeEntry,
    this.orphanedEntry,
    this.todayEntries = const [],
    this.totalWorkToday = Duration.zero,
    this.totalBreakToday = Duration.zero,
    this.goHomeTime,
    this.isInitialized = false,
    this.isResolvingOrphaned = false,
  });

  TimerState copyWith({
    TimeEntry? activeEntry,
    TimeEntry? orphanedEntry,
    bool clearActive = false,
    bool clearOrphaned = false,
    List<TimeEntry>? todayEntries,
    Duration? totalWorkToday,
    Duration? totalBreakToday,
    DateTime? goHomeTime,
    bool clearGoHomeTime = false,
    bool? isInitialized,
    bool? isResolvingOrphaned,
  }) {
    return TimerState(
      activeEntry: clearActive ? null : (activeEntry ?? this.activeEntry),
      orphanedEntry: clearOrphaned ? null : (orphanedEntry ?? this.orphanedEntry),
      todayEntries: todayEntries ?? this.todayEntries,
      totalWorkToday: totalWorkToday ?? this.totalWorkToday,
      totalBreakToday: totalBreakToday ?? this.totalBreakToday,
      goHomeTime: clearGoHomeTime ? null : (goHomeTime ?? this.goHomeTime),
      isInitialized: isInitialized ?? this.isInitialized,
      isResolvingOrphaned: isResolvingOrphaned ?? this.isResolvingOrphaned,
    );
  }
}

class TimerNotifier extends Notifier<TimerState> {
  static const Duration workTarget = Duration(hours: 8);
  Timer? _ticker;
  late AppDatabase _db;
  StreamSubscription? _subscription;
  DateTime? _lastWatchedDate;

  @override
  TimerState build() {
    _db = ref.watch(databaseProvider);
    
    // Start listening to database changes
    _init();
    
    ref.onDispose(() {
      _ticker?.cancel();
      _subscription?.cancel();
    });

    return TimerState();
  }

  void _init() {
    final now = DateTime.now();
    _lastWatchedDate = DateTime(now.year, now.month, now.day);
    _subscription?.cancel();
    _subscription = _db.watchDayEntries(_lastWatchedDate!).listen((entries) async {
      // Always fetch fresh active entry when DB changes
      final active = await _db.getActiveEntry();
      _updateTotals(entries, active);
    });
  }

  void _checkDateAndRefresh() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_lastWatchedDate != today) {
      _init();
    }
  }

  void _updateTotals(List<TimeEntry> entries, TimeEntry? active) {
    // If the day changed, refresh the subscription first
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_lastWatchedDate != today) {
      _init();
      return;
    }

    Duration work = Duration.zero;
    Duration breaks = Duration.zero;
    TimeEntry? todayActive;
    TimeEntry? orphaned;

    // We use a set of IDs to avoid double counting if active is in entries
    final countedIds = <int>{};

    for (var entry in entries) {
      final duration = entry.endTime != null
          ? entry.endTime!.difference(entry.startTime)
          : DateTime.now().difference(entry.startTime);

      if (entry.type == EntryType.work) {
        work += duration;
      } else {
        breaks += duration;
      }
      countedIds.add(entry.id);
    }

    if (active != null) {
      final isToday = active.startTime.year == today.year &&
          active.startTime.month == today.month &&
          active.startTime.day == today.day;
      
      if (isToday) {
        todayActive = active;
        if (!countedIds.contains(active.id)) {
          final duration = DateTime.now().difference(active.startTime);
          if (active.type == EntryType.work) {
            work += duration;
          } else {
            breaks += duration;
          }
        }
      } else {
        // Entry from a previous day is orphaned
        orphaned = active;
      }
    }

    DateTime? goHomeTime;
    if (work > Duration.zero) {
      if (work >= workTarget) {
        goHomeTime = null;
      } else {
        final remaining = workTarget - work;
        goHomeTime = DateTime.now().add(remaining);
      }
    }

    state = state.copyWith(
      activeEntry: todayActive,
      orphanedEntry: orphaned,
      clearActive: todayActive == null,
      clearOrphaned: orphaned == null,
      todayEntries: entries,
      totalWorkToday: work,
      totalBreakToday: breaks,
      goHomeTime: goHomeTime,
      clearGoHomeTime: goHomeTime == null,
      isInitialized: true,
    );

    // Start ticker if there is an active entry OR if we need to update goHomeTime live
    if (todayActive != null || (work > Duration.zero && work < workTarget)) {
      if (_ticker == null || !_ticker!.isActive) {
        _startTicker();
      }
    } else {
      _stopTicker();
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      _updateTotals(state.todayEntries, state.activeEntry ?? state.orphanedEntry);
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void setResolvingOrphaned(bool value) {
    state = state.copyWith(isResolvingOrphaned: value);
  }

  Future<void> resolveOrphanedEntry(DateTime endTime) async {
    final entry = state.orphanedEntry;
    if (entry == null) return;

    await _db.updateEntry(entry.copyWith(
      endTime: Value(endTime),
      durationInSeconds: endTime.difference(entry.startTime).inSeconds,
    ));
    
    // Refreshing state
    final entries = await _db.getEntriesInRange(_lastWatchedDate!, _lastWatchedDate!.add(const Duration(days: 1)));
    final active = await _db.getActiveEntry();
    _updateTotals(entries, active);
    
    // Reset resolving flag
    state = state.copyWith(isResolvingOrphaned: false);
  }

  Future<void> startWork() async {
    _checkDateAndRefresh();
    // Do not start new work if there's an orphaned entry pending resolution
    // Instead, the UI will see the state and show the dialog
    if (state.orphanedEntry != null) return;
    await TimerLogic.startWork(_db);
  }

  Future<void> startBreak() async {
    _checkDateAndRefresh();
    await TimerLogic.startBreak(_db);
  }

  Future<void> stopAll() async {
    _checkDateAndRefresh();
    await TimerLogic.stopAll(_db);
  }

  Future<void> resumeWork() async {
    _checkDateAndRefresh();
    await TimerLogic.resumeWork(_db);
  }

  Future<void> restartDay() async {
    await _db.clearDayEntries(DateTime.now());
    _stopTicker();
    state = TimerState();
    _init(); // Re-init to watch the current date fresh
  }

  Future<bool> hasOverlap(DateTime start, DateTime end, {int? excludeId}) async {
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = startDay.add(const Duration(days: 1));
    final entries = await _db.getEntriesInRange(startDay, endDay);
    
    for (var entry in entries) {
      if (excludeId != null && entry.id == excludeId) continue;
      
      final entryEnd = entry.endTime ?? DateTime.now();
      
      // Check if [start, end] overlaps with [entry.startTime, entryEnd]
      if (start.isBefore(entryEnd) && end.isAfter(entry.startTime)) {
        return true;
      }
    }
    return false;
  }

  Future<void> addManualEntry(EntryType type, DateTime start, DateTime end) async {
    final now = DateTime.now();
    // If the end time is essentially 'now' or in the future, start a live timer instead
    final isLive = end.isAfter(now.subtract(const Duration(minutes: 1)));

    if (isLive) {
      await _db.insertEntry(TimeEntriesCompanion.insert(
        type: type,
        startTime: start,
      ));
    } else {
      await _db.insertEntry(TimeEntriesCompanion.insert(
        type: type,
        startTime: start,
        endTime: Value(end),
        durationInSeconds: Value(end.difference(start).inSeconds),
      ));
    }
  }

  Future<void> updateManualEntry(TimeEntry entry, EntryType type, DateTime start, DateTime? end) async {
    if (end == null) {
      // Keep it live
      await _db.updateEntry(entry.copyWith(
        type: type,
        startTime: start,
        endTime: const Value.absent(), // Do not change endTime (keep it null)
        durationInSeconds: 0, // Duration is calculated live
      ));
    } else {
      await _db.updateEntry(entry.copyWith(
        type: type,
        startTime: start,
        endTime: Value(end),
        durationInSeconds: end.difference(start).inSeconds,
      ));
    }
  }

  Future<void> deleteManualEntry(TimeEntry entry) async {
    await _db.deleteEntry(entry);
  }
}

final timerProvider = NotifierProvider<TimerNotifier, TimerState>(TimerNotifier.new);
