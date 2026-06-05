import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/timer_provider.dart';
import '../providers/theme_provider.dart';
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

  String _formatTime(DateTime dateTime) {
    return DateFormat('h:mm a').format(dateTime);
  }

  void _showSettingsSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final currentTheme = ref.watch(themeProvider);
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Settings',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const Icon(Icons.analytics_outlined),
                  title: const Text('Statistics'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const StatsScreen()),
                    );
                  },
                ),
                const Divider(),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Icon(Icons.palette_outlined, size: 20),
                      SizedBox(width: 15),
                      Text('Appearance', style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode)),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode)),
                      ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.settings_brightness)),
                    ],
                    selected: {currentTheme},
                    onSelectionChanged: (val) {
                      ref.read(themeProvider.notifier).setTheme(val.first);
                    },
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showOrphanedDialog(BuildContext context, WidgetRef ref, TimeEntry entry) {
    const nearWhite = Color(0xFFF8FEF9);
    const highlightGreen = Color(0xFF2BA878);

    final startTime = entry.startTime;
    final dateStr = DateFormat('dd/MM/yyyy').format(startTime);
    final timeStr = _formatTime(startTime);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: nearWhite,
        title: const Text('Forgotten Timer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You started a session on $dateStr at $timeStr and forgot to stop it.'),
            const SizedBox(height: 15),
            const Text('When should we end that session?', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton(
                  onPressed: () {
                    final fivePM = DateTime(startTime.year, startTime.month, startTime.day, 17, 0);
                    ref.read(timerProvider.notifier).resolveOrphanedEntry(fivePM);
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: highlightGreen, foregroundColor: Colors.white),
                  child: const Text('STOP AT 5:00 PM (TYPICAL)'),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () {
                    final midnight = DateTime(startTime.year, startTime.month, startTime.day, 23, 59, 59);
                    ref.read(timerProvider.notifier).resolveOrphanedEntry(midnight);
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: highlightGreen, foregroundColor: Colors.white),
                  child: const Text('STOP AT MIDNIGHT'),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () {
                    ref.read(timerProvider.notifier).resolveOrphanedEntry(DateTime.now());
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: highlightGreen, foregroundColor: Colors.white),
                  child: const Text('STOP AT CURRENT TIME'),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () async {
                    final TimeOfDay? picked = await showTimePicker(
                      context: context,
                      initialTime: const TimeOfDay(hour: 17, minute: 0),
                    );
                    if (picked != null) {
                      final customEndTime = DateTime(
                        startTime.year, 
                        startTime.month, 
                        startTime.day, 
                        picked.hour, 
                        picked.minute
                      );
                      
                      if (customEndTime.isAfter(startTime)) {
                        ref.read(timerProvider.notifier).resolveOrphanedEntry(customEndTime);
                        if (context.mounted) Navigator.pop(ctx);
                      } else {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('End time must be after start time.'))
                          );
                        }
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: highlightGreen, foregroundColor: Colors.white),
                  child: const Text('STOP AT CUSTOM TIME'),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () {
                    // Stop it at now to allow starting fresh.
                    ref.read(timerProvider.notifier).resolveOrphanedEntry(DateTime.now());
                    Navigator.pop(ctx);
                  },
                  child: const Text('CONTINUE WORK (START FRESH TODAY)', style: TextStyle(color: Colors.grey)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showEditEntryDialog(BuildContext context, WidgetRef ref, {TimeEntry? existingEntry}) {
    final isEditing = existingEntry != null;
    final notifier = ref.read(timerProvider.notifier);
    
    DateTime selectedDate = isEditing ? existingEntry.startTime : DateTime.now();
    DateTime startTime = isEditing ? existingEntry.startTime : DateTime.now().subtract(const Duration(hours: 1));
    DateTime endTime = isEditing ? (existingEntry.endTime ?? DateTime.now()) : DateTime.now();
    EntryType type = isEditing ? existingEntry.type : EntryType.work;
    bool isLive = isEditing ? (existingEntry.endTime == null) : false;

    const highlightGreen = Color(0xFF2BA878);
    const stopRed = Color(0xFFE63946);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(isEditing ? 'Edit Entry' : 'Add Entry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Type Switcher
                SegmentedButton<EntryType>(
                  segments: const [
                    ButtonSegment(value: EntryType.work, label: Text('Work'), icon: Icon(Icons.work)),
                    ButtonSegment(value: EntryType.breakTime, label: Text('Break'), icon: Icon(Icons.coffee)),
                  ],
                  selected: {type},
                  onSelectionChanged: (val) => setState(() => type = val.first),
                ),
                const SizedBox(height: 20),
                
                // Live Toggle
                SwitchListTile(
                  title: const Text('Is this session still running?'),
                  value: isLive,
                  activeColor: highlightGreen,
                  onChanged: (val) => setState(() => isLive = val),
                ),

                // Date Picker
                ListTile(
                  title: const Text('Date'),
                  subtitle: Text(DateFormat('yyyy-MM-dd').format(selectedDate)),
                  leading: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (d != null) setState(() => selectedDate = d);
                  },
                ),
                
                // Start Time
                ListTile(
                  title: const Text('Start Time'),
                  subtitle: Text(DateFormat('h:mm a').format(startTime)),
                  leading: const Icon(Icons.access_time),
                  onTap: () async {
                    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(startTime));
                    if (t != null) {
                      final newStart = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, t.hour, t.minute);
                      if (newStart.isAfter(DateTime.now())) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Start time cannot be in the future')));
                        }
                        return;
                      }
                      setState(() => startTime = newStart);
                    }
                  },
                ),
                
                // End Time
                if (!isLive)
                  ListTile(
                    title: const Text('End Time'),
                    subtitle: Text(DateFormat('h:mm a').format(endTime)),
                    leading: const Icon(Icons.access_time_filled),
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(endTime));
                      if (t != null) {
                        final newEnd = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, t.hour, t.minute);
                        if (newEnd.isAfter(DateTime.now())) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('End time cannot be in the future')));
                          }
                          return;
                        }
                        setState(() => endTime = newEnd);
                      }
                    },
                  )
                else
                  const ListTile(
                    title: Text('End Time'),
                    subtitle: Text('CONTINUING (NOW)'),
                    leading: Icon(Icons.timer_outlined, color: highlightGreen),
                  ),
              ],
            ),
          ),
          actions: [
            if (isEditing)
              TextButton(
                onPressed: () {
                  notifier.deleteManualEntry(existingEntry);
                  Navigator.pop(ctx);
                },
                child: const Text('DELETE', style: TextStyle(color: stopRed)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () async {
                final now = DateTime.now();
                if (startTime.isAfter(now)) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Start time cannot be in the future')));
                  return;
                }
                if (!isLive && endTime.isAfter(now)) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('End time cannot be in the future')));
                  return;
                }
                if (!isLive && endTime.isBefore(startTime)) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('End time must be after start time')));
                  return;
                }
                
                final finalEnd = isLive ? now : endTime;
                final overlaps = await notifier.hasOverlap(startTime, finalEnd, excludeId: existingEntry?.id);
                if (overlaps) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This entry overlaps with an existing one.')));
                  }
                  return;
                }

                if (isEditing) {
                  await notifier.updateManualEntry(existingEntry, type, startTime, isLive ? null : endTime);
                } else {
                  await notifier.addManualEntry(type, startTime, isLive ? now : endTime);
                }
                if (context.mounted) Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(backgroundColor: highlightGreen, foregroundColor: Colors.white),
              child: const Text('SAVE'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timerState = ref.watch(timerProvider);
    final notifier = ref.read(timerProvider.notifier);
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Show dialog if there's an orphaned entry and we aren't already resolving it
    if (timerState.isInitialized && timerState.orphanedEntry != null && !timerState.isResolvingOrphaned) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifier.setResolvingOrphaned(true);
        _showOrphanedDialog(context, ref, timerState.orphanedEntry!);
      });
    }
    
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

    if (!timerState.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: highlightGreen)),
      );
    }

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
            icon: const Icon(Icons.settings_outlined),
            enableFeedback: false,
            onPressed: () => _showSettingsSheet(context, ref),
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
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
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
                    color: colorScheme.onSurface,
                  ),
                ),
                Text(
                  "TOTAL WORK TIME",
                  style: TextStyle(color: colorScheme.onSurfaceVariant, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 15),
                Builder(
                  builder: (context) {
                    if (timerState.totalWorkToday == Duration.zero) {
                      return const SizedBox.shrink();
                    }

                    if (timerState.totalWorkToday >= TimerNotifier.workTarget) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: highlightGreen.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: highlightGreen.withOpacity(0.5)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.celebration, color: highlightGreen, size: 18),
                            SizedBox(width: 8),
                            Text(
                              "YOU CAN GO HOME!",
                              style: TextStyle(
                                color: highlightGreen,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    if (timerState.goHomeTime == null) {
                      return const SizedBox.shrink();
                    }

                    return Column(
                      children: [
                        Text(
                          "ESTIMATED GO HOME TIME",
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurfaceVariant.withOpacity(0.7),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatTime(timerState.goHomeTime!),
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: primaryGreen,
                          ),
                        ),
                      ],
                    );
                  },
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
                if (!isActive && !isCompleted)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        if (timerState.orphanedEntry != null) {
                          _showOrphanedDialog(context, ref, timerState.orphanedEntry!);
                        } else {
                          notifier.startWork();
                        }
                      },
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 25),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "TODAY'S TIMELINE",
                  style: TextStyle(fontWeight: FontWeight.bold, color: primaryGreen),
                ),
                TextButton.icon(
                  onPressed: () => _showEditEntryDialog(context, ref),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text("ADD ENTRY"),
                  style: TextButton.styleFrom(
                    foregroundColor: primaryGreen,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
              ],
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
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: InkWell(
                    enableFeedback: false,
                    borderRadius: BorderRadius.circular(15),
                    onTap: () => _showEditEntryDialog(context, ref, existingEntry: entry),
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
                        style: TextStyle(fontWeight: FontWeight.bold, color: colorScheme.onSurface),
                      ),
                      subtitle: Text(
                        '${_formatTime(entry.startTime)} - ${entry.endTime != null ? _formatTime(entry.endTime!) : 'now'}',
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      ),
                      trailing: Text(
                        _formatDuration(duration),
                        style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, color: colorScheme.onSurface),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              "© 2026 Sherin Vargheese. All rights reserved.",
              style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
