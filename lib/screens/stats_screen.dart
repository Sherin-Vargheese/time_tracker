import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/timer_provider.dart';
import '../database/database.dart';
import 'package:intl/intl.dart';

enum StatsPeriod { daily, weekly, monthly }

final statsPeriodProvider = NotifierProvider<StatsPeriodNotifier, StatsPeriod>(StatsPeriodNotifier.new);

class StatsPeriodNotifier extends Notifier<StatsPeriod> {
  @override
  StatsPeriod build() => StatsPeriod.daily;
  
  void setPeriod(StatsPeriod period) => state = period;
}

class StatRowData {
  final String label;
  final double workHours;
  final double breakHours;
  final int daysWorked;
  final bool isCurrent;

  StatRowData(this.label, this.workHours, this.breakHours, {this.daysWorked = 0, this.isCurrent = false});
}

final statsDataProvider = FutureProvider.autoDispose<List<StatRowData>>((ref) async {
  final db = ref.watch(databaseProvider);
  final period = ref.watch(statsPeriodProvider);
  
  final now = DateTime.now();
  final List<StatRowData> data = [];

  if (period == StatsPeriod.daily) {
    final currentWeekday = now.weekday;
    final endDay = currentWeekday > 5 ? 5 : currentWeekday;
    
    for (int i = endDay; i >= 1; i--) {
      final date = DateTime(now.year, now.month, now.day).subtract(Duration(days: currentWeekday - i));
      final entries = await db.getEntriesInRange(date, date.add(const Duration(days: 1)));
      
      double work = 0;
      double breaks = 0;
      for (var e in entries) {
        final d = (e.endTime ?? (DateTime.now().day == date.day ? DateTime.now() : e.startTime)).difference(e.startTime).inSeconds / 3600.0;
        if (e.type == EntryType.work) work += d; else breaks += d;
      }
      data.add(StatRowData(
        DateFormat('EEEE, MMM d').format(date), 
        work, 
        breaks,
        isCurrent: date.day == now.day && date.month == now.month,
      ));
    }
  } else if (period == StatsPeriod.weekly) {
    for (int i = 0; i < 4; i++) {
      final weekStart = now.subtract(Duration(days: now.weekday - 1 + (i * 7)));
      final weekEnd = weekStart.add(const Duration(days: 4));
      
      final entries = await db.getEntriesInRange(
        DateTime(weekStart.year, weekStart.month, weekStart.day), 
        DateTime(weekEnd.year, weekEnd.month, weekEnd.day).add(const Duration(days: 1))
      );
      
      Set<String> uniqueDays = {};
      double work = 0;
      double breaks = 0;
      for (var e in entries) {
        final d = (e.endTime ?? DateTime.now()).difference(e.startTime).inSeconds / 3600.0;
        if (e.type == EntryType.work) {
          work += d;
          uniqueDays.add(DateFormat('yyyy-MM-dd').format(e.startTime));
        } else {
          breaks += d;
        }
      }
      data.add(StatRowData(
        "${DateFormat('MMM d').format(weekStart)} - ${DateFormat('MMM d').format(weekEnd)}", 
        work, 
        breaks, 
        daysWorked: uniqueDays.length,
        isCurrent: i == 0,
      ));
    }
  } else {
    for (int i = 0; i < 6; i++) {
      final date = DateTime(now.year, now.month - i, 1);
      final nextMonth = DateTime(date.year, date.month + 1, 1);
      final entries = await db.getEntriesInRange(date, nextMonth);
      
      Set<String> uniqueDays = {};
      double work = 0;
      double breaks = 0;
      for (var e in entries) {
        final d = (e.endTime ?? DateTime.now()).difference(e.startTime).inSeconds / 3600.0;
        if (e.type == EntryType.work) {
          work += d;
          uniqueDays.add(DateFormat('yyyy-MM-dd').format(e.startTime));
        } else {
          breaks += d;
        }
      }
      data.add(StatRowData(
        DateFormat('MMMM yyyy').format(date), 
        work, 
        breaks, 
        daysWorked: uniqueDays.length,
        isCurrent: date.month == now.month && date.year == now.year,
      ));
    }
  }

  return data;
});

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  String _formatDuration(double decimalHours) {
    final totalSeconds = (decimalHours * 3600).round();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    return "${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(statsPeriodProvider);
    final statsAsync = ref.watch(statsDataProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Work Statistics'),
      ),
      body: Column(
        children: [
          const SizedBox(height: 15),
          Center(
            child: SegmentedButton<StatsPeriod>(
              showSelectedIcon: false, // Remove tick mark
              segments: const [
                ButtonSegment(value: StatsPeriod.daily, label: Text('Days')),
                ButtonSegment(value: StatsPeriod.weekly, label: Text('Weeks')),
                ButtonSegment(value: StatsPeriod.monthly, label: Text('Months')),
              ],
              selected: {period},
              onSelectionChanged: (val) => ref.read(statsPeriodProvider.notifier).setPeriod(val.first),
            ),
          ),
          const SizedBox(height: 15),
          Expanded(
            child: statsAsync.when(
              data: (data) => ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: data.length,
                itemBuilder: (context, index) => _buildStatCard(context, data[index], period),
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, s) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, StatRowData row, StatsPeriod period) {
    const primaryGreen = Color(0xFF278B4F);
    const nearWhite = Color(0xFFF8FEF9);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: nearWhite,
        borderRadius: BorderRadius.circular(20),
        border: row.isCurrent 
            ? Border.all(color: primaryGreen.withOpacity(0.5), width: 2)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  row.label,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: row.isCurrent ? primaryGreen : Colors.black87,
                  ),
                ),
                if (row.isCurrent)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: primaryGreen,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      "CURRENT",
                      style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (period != StatsPeriod.daily)
                  _buildMiniStat("Days", "${row.daysWorked}", Colors.grey),
                _buildMiniStat("Work Time", _formatDuration(row.workHours), Colors.blue),
                _buildMiniStat("Break Time", _formatDuration(row.breakHours), const Color(0xFFF4A261)), // Medium Orange
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 15,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}
