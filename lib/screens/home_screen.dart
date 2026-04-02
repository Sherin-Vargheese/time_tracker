import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/timer_provider.dart';
import '../database/database.dart';
import 'stats_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timerState = ref.watch(timerProvider);
    final notifier = ref.read(timerProvider.notifier);
    
    final hasEntries = timerState.todayEntries.isNotEmpty;
    final isActive = timerState.activeEntry != null;
    final isWorking = isActive && timerState.activeEntry!.type == EntryType.work;
    final isOnBreak = isActive && timerState.activeEntry!.type == EntryType.breakTime;
    final isCompleted = hasEntries && !isActive;

    // Specific colors from user request
    const primaryGreen = Color(0xFF278B4F);
    const highlightGreen = Color(0xFF2BA878);
    const mediumOrange = Color(0xFFF4A261);
    const stopRed = Color(0xFFE63946);
    const nearWhite = Color(0xFFF8FEF9);

    return Scaffold(
      appBar: AppBar(
        title: const Text('OfficeLog'),
        leading: IconButton(
          icon: const Icon(Icons.refresh, size: 20),
          enableFeedback: false,
          onPressed: () {
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: nearWhite,
                title: const Text('Restart Day?'),
                content: const Text('This will permanently clear all entries for today. This action cannot be undone.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx), 
                    child: const Text('CANCEL', style: TextStyle(color: Colors.grey))
                  ),
                  TextButton(
                    onPressed: () {
                      notifier.restartDay();
                      Navigator.pop(ctx);
                    }, 
                    child: const Text('RESTART', style: TextStyle(color: stopRed))
                  ),
                ],
              ),
            );
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.analytics_outlined),
            enableFeedback: false,
            onPressed: () => Navigator.push(
              context, 
              MaterialPageRoute(builder: (_) => const StatsScreen())
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Main Time Card
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            decoration: BoxDecoration(
              color: nearWhite,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                )
              ],
            ),
            child: Column(
              children: [
                Text(
                  isWorking ? "WORKING" : (isOnBreak ? "ON BREAK" : (isCompleted ? "DAY COMPLETED" : "OFF DUTY")),
                  style: TextStyle(
                    letterSpacing: 2,
                    fontWeight: FontWeight.bold,
                    color: isWorking ? primaryGreen : (isOnBreak ? mediumOrange : (isCompleted ? highlightGreen : Colors.grey)),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _formatDuration(timerState.totalWorkToday),
                  style: Theme.of(context).textTheme.displayLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: Colors.black87,
                  ),
                ),
                const Text(
                  "TOTAL WORK TIME",
                  style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w500),
                ),
                if (isOnBreak || timerState.totalBreakToday > Duration.zero) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      color: mediumOrange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.coffee_rounded, color: mediumOrange, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          "Break: ${_formatDuration(timerState.totalBreakToday)}",
                          style: const TextStyle(
                            color: mediumOrange,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Control Buttons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                if (!hasEntries)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => notifier.startWork(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: highlightGreen,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 60),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        enableFeedback: false,
                      ),
                      child: const Text("START OFFICE TIME", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                  )
                else if (isActive) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isWorking ? () => notifier.startBreak() : () => notifier.resumeWork(),
                      icon: Icon(isWorking ? Icons.pause_circle_filled : Icons.play_circle_filled),
                      label: Text(isWorking ? "TAKE BREAK" : "CONTINUE WORK"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isWorking ? mediumOrange : highlightGreen,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 60),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        enableFeedback: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: nearWhite,
                            title: const Text('Complete Day?'),
                            content: const Text('Are you sure you want to stop work for today? This will complete your day tracking.'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx), 
                                child: const Text('CANCEL', style: TextStyle(color: Colors.grey))
                              ),
                              TextButton(
                                onPressed: () {
                                  notifier.stopAll();
                                  Navigator.pop(ctx);
                                }, 
                                child: const Text('STOP', style: TextStyle(color: stopRed))
                              ),
                            ],
                          ),
                        );
                      },
                      icon: const Icon(Icons.stop_circle),
                      label: const Text("STOP"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: stopRed,
                        side: const BorderSide(color: stopRed, width: 2),
                        minimumSize: const Size(0, 60),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        enableFeedback: false,
                      ),
                    ),
                  ),
                ] else if (isCompleted) 
                  const Expanded(
                    child: Center(
                      child: Text(
                        "GREAT WORK! DAY COMPLETED.",
                        style: TextStyle(fontWeight: FontWeight.bold, color: highlightGreen, fontSize: 16),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 30),
          
          // History Label
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 25),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "TODAY'S TIMELINE",
                style: TextStyle(fontWeight: FontWeight.bold, color: primaryGreen),
              ),
            ),
          ),

          // Timeline List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              itemCount: timerState.todayEntries.length,
              itemBuilder: (context, index) {
                final entry = timerState.todayEntries[index];
                final duration = entry.endTime != null 
                    ? entry.endTime!.difference(entry.startTime)
                    : DateTime.now().difference(entry.startTime);
                
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: nearWhite,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (entry.type == EntryType.work ? primaryGreen : mediumOrange).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        entry.type == EntryType.work ? Icons.work : Icons.coffee_rounded,
                        color: entry.type == EntryType.work ? primaryGreen : mediumOrange,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      entry.type == EntryType.work ? 'Office Work' : 'Break Time',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                    subtitle: Text(
                      '${entry.startTime.hour.toString().padLeft(2, '0')}:${entry.startTime.minute.toString().padLeft(2, '0')}',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    trailing: Text(
                      _formatDuration(duration),
                      style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                  ),
                );
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              "© 2026 Sherin Vargheese. All rights reserved.",
              style: TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
