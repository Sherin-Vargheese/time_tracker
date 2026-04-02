import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/database.dart';
import '../services/timer_logic.dart';

final databaseProvider = Provider((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

class TimerState {
  final TimeEntry? activeEntry;
  final List<TimeEntry> todayEntries;
  final Duration totalWorkToday;
  final Duration totalBreakToday;

  TimerState({
    this.activeEntry,
    this.todayEntries = const [],
    this.totalWorkToday = Duration.zero,
    this.totalBreakToday = Duration.zero,
  });

  TimerState copyWith({
    TimeEntry? activeEntry,
    bool clearActive = false,
    List<TimeEntry>? todayEntries,
    Duration? totalWorkToday,
    Duration? totalBreakToday,
  }) {
    return TimerState(
      activeEntry: clearActive ? null : (activeEntry ?? this.activeEntry),
      todayEntries: todayEntries ?? this.todayEntries,
      totalWorkToday: totalWorkToday ?? this.totalWorkToday,
      totalBreakToday: totalBreakToday ?? this.totalBreakToday,
    );
  }
}

class TimerNotifier extends Notifier<TimerState> {
  Timer? _ticker;
  late AppDatabase _db;
  StreamSubscription? _subscription;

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
    _subscription?.cancel();
    _subscription = _db.watchDayEntries(DateTime.now()).listen((entries) async {
      // Always fetch fresh active entry when DB changes
      final active = await _db.getActiveEntry();
      _updateTotals(entries, active);
    });
  }

  void _updateTotals(List<TimeEntry> entries, TimeEntry? active) {
    Duration work = Duration.zero;
    Duration breaks = Duration.zero;

    for (var entry in entries) {
      final duration = entry.endTime != null
          ? entry.endTime!.difference(entry.startTime)
          : DateTime.now().difference(entry.startTime);

      if (entry.type == EntryType.work) {
        work += duration;
      } else {
        breaks += duration;
      }
    }

    state = state.copyWith(
      activeEntry: active,
      clearActive: active == null,
      todayEntries: entries,
      totalWorkToday: work,
      totalBreakToday: breaks,
    );

    if (active != null) {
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
      _updateTotals(state.todayEntries, state.activeEntry);
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  Future<void> startWork() async {
    await TimerLogic.startWork(_db);
  }

  Future<void> startBreak() async {
    await TimerLogic.startBreak(_db);
  }

  Future<void> stopAll() async {
    await TimerLogic.stopAll(_db);
  }

  Future<void> resumeWork() async {
    await TimerLogic.resumeWork(_db);
  }

  Future<void> restartDay() async {
    await _db.clearDayEntries(DateTime.now());
    _stopTicker();
    state = TimerState();
  }
}

final timerProvider = NotifierProvider<TimerNotifier, TimerState>(TimerNotifier.new);
