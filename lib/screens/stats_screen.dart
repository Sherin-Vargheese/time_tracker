import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../providers/timer_provider.dart';
import '../database/database.dart';

enum StatsPeriod { daily, weekly, monthly }

final statsPeriodProvider = NotifierProvider<StatsPeriodNotifier, StatsPeriod>(StatsPeriodNotifier.new);

class StatsPeriodNotifier extends Notifier<StatsPeriod> {
  @override
  StatsPeriod build() => StatsPeriod.daily;
  void setPeriod(StatsPeriod period) => state = period;
}

final selectedDateProvider = NotifierProvider<SelectedDateNotifier, DateTime>(SelectedDateNotifier.new);

class SelectedDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => DateTime.now();
  void setDate(DateTime date) => state = date;
}

// Helper to get week start and end
(DateTime, DateTime) _getWeekRange(DateTime date) {
  final startOfWeek = date.subtract(Duration(days: date.weekday - 1));
  final endOfWeek = startOfWeek.add(const Duration(days: 6));
  return (
    DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day),
    DateTime(endOfWeek.year, endOfWeek.month, endOfWeek.day, 23, 59, 59)
  );
}

final weekEntriesProvider = StreamProvider.autoDispose<List<TimeEntry>>((ref) {
  final db = ref.watch(databaseProvider);
  final selectedDate = ref.watch(selectedDateProvider);
  final range = _getWeekRange(selectedDate);
  return db.watchEntriesInRange(range.$1, range.$2);
});

final weekStatsProvider = Provider.autoDispose<AsyncValue<({double work, double breaks, int days})>>((ref) {
  final entriesAsync = ref.watch(weekEntriesProvider);
  final selectedDate = ref.watch(selectedDateProvider);
  final range = _getWeekRange(selectedDate);
  final now = DateTime.now();
  final isTodayInRange = now.isAfter(range.$1) && now.isBefore(range.$2);

  return entriesAsync.whenData((entries) {
    double work = 0;
    double breaks = 0;
    Set<String> uniqueDays = {};
    
    final todayStr = DateFormat('yyyy-MM-dd').format(now);

    if (isTodayInRange) {
      final timerState = ref.watch(timerProvider);
      
      for (var e in entries) {
        final eDateStr = DateFormat('yyyy-MM-dd').format(e.startTime);
        if (eDateStr != todayStr) {
          final d = (e.endTime ?? e.startTime).difference(e.startTime).inSeconds / 3600.0;
          if (e.type == EntryType.work) {
            work += d;
            uniqueDays.add(eDateStr);
          } else {
            breaks += d;
          }
        }
      }
      
      // Add live today's totals
      work += timerState.totalWorkToday.inSeconds / 3600.0;
      breaks += timerState.totalBreakToday.inSeconds / 3600.0;
      if (timerState.totalWorkToday > Duration.zero) {
        uniqueDays.add(todayStr);
      }
    } else {
      for (var e in entries) {
        final d = (e.endTime ?? e.startTime).difference(e.startTime).inSeconds / 3600.0;
        if (e.type == EntryType.work) {
          work += d;
          uniqueDays.add(DateFormat('yyyy-MM-dd').format(e.startTime));
        } else {
          breaks += d;
        }
      }
    }
    
    return (work: work, breaks: breaks, days: uniqueDays.length);
  });
});

final monthEntriesProvider = StreamProvider.autoDispose<List<TimeEntry>>((ref) {
  final db = ref.watch(databaseProvider);
  final selectedDate = ref.watch(selectedDateProvider);
  final rangeStart = DateTime(selectedDate.year, selectedDate.month, 1);
  final nextMonth = DateTime(selectedDate.year, selectedDate.month + 1, 1);
  final rangeEnd = nextMonth.subtract(const Duration(seconds: 1));
  return db.watchEntriesInRange(rangeStart, rangeEnd);
});

final monthStatsProvider = Provider.autoDispose<AsyncValue<({double work, double breaks, int days})>>((ref) {
  final entriesAsync = ref.watch(monthEntriesProvider);
  final selectedDate = ref.watch(selectedDateProvider);
  final now = DateTime.now();
  final isCurrentMonth = selectedDate.year == now.year && selectedDate.month == now.month;

  return entriesAsync.whenData((entries) {
    double work = 0;
    double breaks = 0;
    Set<String> uniqueDays = {};
    
    final todayStr = DateFormat('yyyy-MM-dd').format(now);

    if (isCurrentMonth) {
      final timerState = ref.watch(timerProvider);
      
      for (var e in entries) {
        final eDateStr = DateFormat('yyyy-MM-dd').format(e.startTime);
        if (eDateStr != todayStr) {
          final d = (e.endTime ?? e.startTime).difference(e.startTime).inSeconds / 3600.0;
          if (e.type == EntryType.work) {
            work += d;
            uniqueDays.add(eDateStr);
          } else {
            breaks += d;
          }
        }
      }
      
      // Add live today's totals
      work += timerState.totalWorkToday.inSeconds / 3600.0;
      breaks += timerState.totalBreakToday.inSeconds / 3600.0;
      if (timerState.totalWorkToday > Duration.zero) {
        uniqueDays.add(todayStr);
      }
    } else {
      for (var e in entries) {
        final d = (e.endTime ?? e.startTime).difference(e.startTime).inSeconds / 3600.0;
        if (e.type == EntryType.work) {
          work += d;
          uniqueDays.add(DateFormat('yyyy-MM-dd').format(e.startTime));
        } else {
          breaks += d;
        }
      }
    }
    
    return (work: work, breaks: breaks, days: uniqueDays.length);
  });
});

class StatSummaryData {
  final String label;
  final double workHours;
  final double breakHours;
  final int daysWorked;
  final bool isCurrent;

  StatSummaryData(this.label, this.workHours, this.breakHours, {this.daysWorked = 0, this.isCurrent = false});
}

final dayHistoryProvider = StreamProvider.autoDispose<List<TimeEntry>>((ref) {
  final db = ref.watch(databaseProvider);
  final date = ref.watch(selectedDateProvider);
  return db.watchDayEntries(date);
});

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(statsPeriodProvider);
    final selectedDate = ref.watch(selectedDateProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Performance Analysis'),
      ),
      body: Column(
        children: [
          const SizedBox(height: 12),
          _buildPeriodTabs(ref, period),
          const SizedBox(height: 12),
          Expanded(
            child: period == StatsPeriod.daily
                ? _buildDailyView(context, ref, selectedDate)
                : period == StatsPeriod.weekly
                    ? _buildWeeklyView(context, ref, selectedDate)
                    : _buildMonthlyView(context, ref, selectedDate),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodTabs(WidgetRef ref, StatsPeriod current) {
    return Center(
      child: SegmentedButton<StatsPeriod>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: StatsPeriod.daily, label: Text('Days')),
          ButtonSegment(value: StatsPeriod.weekly, label: Text('Weeks')),
          ButtonSegment(value: StatsPeriod.monthly, label: Text('Months')),
        ],
        selected: {current},
        onSelectionChanged: (val) => ref.read(statsPeriodProvider.notifier).setPeriod(val.first),
      ),
    );
  }

  Widget _buildDailyView(BuildContext context, WidgetRef ref, DateTime selectedDate) {
    const primaryGreen = Color(0xFF278B4F);
    final now = DateTime.now();
    final initialDate = selectedDate.isAfter(now) ? now : selectedDate;

    return SingleChildScrollView(
      child: Column(
        children: [
          Theme(
            data: Theme.of(context).copyWith(
              // Disable splash effects which often trigger the sound
              splashFactory: NoSplash.splashFactory,
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
              
              colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: primaryGreen,
                onPrimary: Colors.white,
              ),
              
              // Force the platform to one that has quieter defaults in Flutter
              platform: TargetPlatform.android,

              // Explicitly mute every possible button type again
              iconButtonTheme: IconButtonThemeData(
                style: IconButton.styleFrom(enableFeedback: false),
              ),
              textButtonTheme: TextButtonThemeData(
                style: TextButton.styleFrom(enableFeedback: false),
              ),
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ElevatedButton.styleFrom(enableFeedback: false),
              ),
            ),
            child: CalendarDatePicker(
              initialDate: initialDate,
              firstDate: DateTime(2023),
              lastDate: now,
              onDateChanged: (date) => ref.read(selectedDateProvider.notifier).setDate(date),
            ),
          ),
          const Divider(height: 1),
          ref.watch(dayHistoryProvider).when(
            data: (entries) {
              final isToday = DateUtils.isSameDay(selectedDate, DateTime.now());
              double work = 0;
              double breaks = 0;
              
              if (isToday) {
                final timerState = ref.watch(timerProvider);
                work = timerState.totalWorkToday.inSeconds / 3600.0;
                breaks = timerState.totalBreakToday.inSeconds / 3600.0;
              } else {
                for (var e in entries) {
                  final d = (e.endTime ?? e.startTime).difference(e.startTime).inSeconds / 3600.0;
                  if (e.type == EntryType.work) work += d; else breaks += d;
                }
              }
              return _buildTotalsAndList(context, entries, work, breaks, "Day Work", "Day Breaks");
            },
            loading: () => const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
            error: (e, s) => Center(child: Text('Error: $e')),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyView(BuildContext context, WidgetRef ref, DateTime selectedDate) {
    const primaryBlue = Colors.blue;
    final range = _getWeekRange(selectedDate);
    
    return SingleChildScrollView(
      child: Column(
        children: [
          _buildMonthWeekGrid(context, ref, selectedDate),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: primaryBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                "${DateFormat('MMM d').format(range.$1)} - ${DateFormat('MMM d').format(range.$2)}",
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: primaryBlue),
              ),
            ),
          ),
          ref.watch(weekStatsProvider).when(
            data: (stats) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildMiniStat("Weekly Work", _formatDuration(stats.work), primaryBlue),
                  _buildMiniStat("Weekly Breaks", _formatDuration(stats.breaks), Colors.orange),
                  _buildMiniStat("Days Worked", "${stats.days}", Colors.blueGrey),
                ],
              ),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, s) => Center(child: Text('Error: $e')),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildMonthlyView(BuildContext context, WidgetRef ref, DateTime selectedDate) {
    const primaryGreen = Color(0xFF278B4F);
    
    return SingleChildScrollView(
      child: Column(
        children: [
          _buildYearMonthGrid(context, ref, selectedDate),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              DateFormat('MMMM yyyy').format(selectedDate),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: primaryGreen),
            ),
          ),
          _buildMonthPieChart(ref, selectedDate),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildMonthWeekGrid(BuildContext context, WidgetRef ref, DateTime selectedDate) {
    final now = DateTime.now();
    final firstDayOfMonth = DateTime(selectedDate.year, selectedDate.month, 1);
    final lastDayOfMonth = DateTime(selectedDate.year, selectedDate.month + 1, 0);
    final calendarStart = firstDayOfMonth.subtract(Duration(days: firstDayOfMonth.weekday - 1));
    final List<List<DateTime>> weeks = [];
    DateTime currentDay = calendarStart;
    
    while (currentDay.isBefore(lastDayOfMonth) || currentDay.isAtSameMomentAs(lastDayOfMonth) || currentDay.weekday != 1) {
      if (currentDay.weekday == 1) weeks.add([]);
      weeks.last.add(currentDay);
      currentDay = currentDay.add(const Duration(days: 1));
      if (weeks.length >= 6 && currentDay.weekday == 1 && currentDay.isAfter(lastDayOfMonth)) break;
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => ref.read(selectedDateProvider.notifier).setDate(DateTime(selectedDate.year, selectedDate.month - 1, 1)),
              ),
              Text(DateFormat('MMMM yyyy').format(selectedDate), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: selectedDate.year >= now.year && selectedDate.month >= now.month ? null : () => ref.read(selectedDateProvider.notifier).setDate(DateTime(selectedDate.year, selectedDate.month + 1, 1)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S'].map((d) => SizedBox(width: 30, child: Center(child: Text(d, style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold))))).toList(),
          ),
        ),
        const SizedBox(height: 8),
        ...weeks.map((week) {
          final isSelectedWeek = week.any((d) => d.day == selectedDate.day && d.month == selectedDate.month && d.year == selectedDate.year);
          final isFutureWeek = week.first.isAfter(now);
          return GestureDetector(
            onTap: isFutureWeek ? null : () => ref.read(selectedDateProvider.notifier).setDate(week.first),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: isSelectedWeek ? Colors.blue.withOpacity(0.1) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: isSelectedWeek ? Border.all(color: Colors.blue.withOpacity(0.3)) : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: week.map((date) {
                  final isOtherMonth = date.month != selectedDate.month;
                  final isToday = date.day == now.day && date.month == now.month && date.year == now.year;
                  final isFutureDay = date.isAfter(now);
                  final defaultTextColor = Theme.of(context).colorScheme.onSurface;
                  
                  return SizedBox(
                    width: 30,
                    child: Center(
                      child: Text("${date.day}", 
                        style: TextStyle(
                          color: isFutureDay || (isOtherMonth && !isSelectedWeek) 
                            ? Colors.grey.withOpacity(0.4) 
                            : (isToday ? Colors.blue : defaultTextColor), 
                          fontWeight: isToday ? FontWeight.bold : FontWeight.normal, 
                          fontSize: 13
                        )
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          );
        }).toList(),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildYearMonthGrid(BuildContext context, WidgetRef ref, DateTime selectedDate) {
    final now = DateTime.now();
    final months = List.generate(12, (i) => DateTime(selectedDate.year, i + 1, 1));
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final surfaceVariant = Theme.of(context).colorScheme.surfaceVariant;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => ref.read(selectedDateProvider.notifier).setDate(DateTime(selectedDate.year - 1, selectedDate.month, 1)),
              ),
              Text("${selectedDate.year}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: selectedDate.year >= now.year ? null : () => ref.read(selectedDateProvider.notifier).setDate(DateTime(selectedDate.year + 1, selectedDate.month, 1)),
              ),
            ],
          ),
        ),
        GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, childAspectRatio: 2.2, crossAxisSpacing: 8, mainAxisSpacing: 8),
          itemCount: 12,
          itemBuilder: (context, index) {
            final monthDate = months[index];
            final isSelected = monthDate.month == selectedDate.month && monthDate.year == selectedDate.year;
            final isFuture = monthDate.year > now.year || (monthDate.year == now.year && monthDate.month > now.month);
            return GestureDetector(
              onTap: isFuture ? null : () => ref.read(selectedDateProvider.notifier).setDate(monthDate),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF278B4F) : surfaceVariant.withOpacity(0.3), 
                  borderRadius: BorderRadius.circular(8), 
                  border: Border.all(color: isSelected ? const Color(0xFF278B4F) : Colors.grey.withOpacity(0.2))
                ),
                child: Center(child: Text(DateFormat('MMM').format(monthDate), style: TextStyle(color: isSelected ? Colors.white : (isFuture ? Colors.grey.withOpacity(0.4) : onSurface), fontWeight: isSelected ? FontWeight.bold : FontWeight.normal))),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildMonthPieChart(WidgetRef ref, DateTime selectedDate) {
    return ref.watch(monthStatsProvider).when(
      data: (stats) {
        final work = stats.work;
        final breaks = stats.breaks;
        final uniqueDaysCount = stats.days;
        
        if (work == 0 && breaks == 0) return const SizedBox(height: 200, child: Center(child: Text("No data for this month", style: TextStyle(color: Colors.grey))));
        
        return Column(
          children: [
            SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2, centerSpaceRadius: 40,
                  sections: [
                    PieChartSectionData(color: const Color(0xFF278B4F), value: work, title: work > 0 ? '${(work / (work + breaks) * 100).toStringAsFixed(0)}%' : '', radius: 50, titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                    PieChartSectionData(color: Colors.orange, value: breaks, title: breaks > 0 ? '${(breaks / (work + breaks) * 100).toStringAsFixed(0)}%' : '', radius: 50, titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [_buildMiniStat("Total Work", _formatDuration(work), const Color(0xFF278B4F)), _buildMiniStat("Total Breaks", _formatDuration(breaks), Colors.orange), _buildMiniStat("Days Worked", "$uniqueDaysCount", Colors.blueGrey)]),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, s) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildTotalsAndList(BuildContext context, List<TimeEntry> entries, double work, double breaks, String workLabel, String breakLabel) {
    return Column(
      children: [
        Padding(padding: const EdgeInsets.all(16.0), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [_buildMiniStat(workLabel, _formatDuration(work), const Color(0xFF278B4F)), _buildMiniStat(breakLabel, _formatDuration(breaks), Colors.orange)])),
        const Divider(height: 1),
        if (entries.isEmpty) const Padding(padding: EdgeInsets.only(top: 40, bottom: 40), child: Center(child: Text("No entries for this day", style: TextStyle(color: Colors.grey)))) else ListView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), itemCount: entries.length, itemBuilder: (context, index) => _buildEntryTile(context, entries[index])),
      ],
    );
  }

  Widget _buildEntryTile(BuildContext context, TimeEntry entry) {
    final isWork = entry.type == EntryType.work;
    final duration = (entry.endTime ?? DateTime.now()).difference(entry.startTime);
    final surface = Theme.of(context).colorScheme.surface;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Card(
      elevation: 0, 
      color: surface, 
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12), 
        side: BorderSide(color: Colors.grey.withOpacity(0.2))
      ),
      child: ListTile(
        leading: Icon(isWork ? Icons.work_outline : Icons.coffee_outlined, color: isWork ? const Color(0xFF278B4F) : Colors.orange),
        title: Text(isWork ? "Work Session" : "Break Time", style: TextStyle(fontWeight: FontWeight.bold, color: onSurface)),
        subtitle: Text(
          "${DateFormat('HH:mm').format(entry.startTime)} - ${entry.endTime != null ? DateFormat('HH:mm').format(entry.endTime!) : 'Active'}",
          style: TextStyle(color: onSurface.withOpacity(0.7)),
        ),
        trailing: Text(
          _formatDuration(duration.inSeconds / 3600.0), 
          style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace', color: onSurface)
        ),
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w500)), const SizedBox(height: 4), Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 15, fontFamily: 'monospace'))]);
  }

  String _formatDuration(double decimalHours) {
    final totalSeconds = (decimalHours * 3600).round();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    return "${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
  }
}
