import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:device_calendar/device_calendar.dart';
import '../models/task_item.dart';

class CalendarWidget extends StatelessWidget {
  final DateTime currentMonth;
  final DateTime? selectedDate;
  final List<Event> events;
  final List<Event> googleEvents;
  final List<Event> caldavEvents;
  final List<TaskItem> tasks;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime?> onDateSelected;

  const CalendarWidget({
    super.key,
    required this.currentMonth,
    this.selectedDate,
    required this.events,
    required this.googleEvents,
    required this.caldavEvents,
    required this.tasks,
    required this.onMonthChanged,
    required this.onDateSelected,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstOfMonth = DateTime(currentMonth.year, currentMonth.month, 1);
    final lastOfMonth = DateTime(currentMonth.year, currentMonth.month + 1, 0);
    final firstWeekday = firstOfMonth.weekday % 7;
    final daysInMonth = lastOfMonth.day;

    final allEvents = [...events, ...googleEvents, ...caldavEvents];

    final Set<int> eventDays = {};
    for (var e in allEvents) {
      final d = e.start?.toLocal() ?? DateTime.now();
      if (d.year == currentMonth.year && d.month == currentMonth.month) {
        eventDays.add(d.day);
      }
    }
    for (var t in tasks) {
      if (t.dueDate.year == currentMonth.year && t.dueDate.month == currentMonth.month) {
        eventDays.add(t.dueDate.day);
      }
    }

    const weekdayHeaders = ["MO", "DI", "MI", "DO", "FR", "SA", "SO"];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.grey[850],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).brightness == Brightness.light ? Colors.grey[300]! : Colors.grey[800]!),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => onMonthChanged(DateTime(currentMonth.year, currentMonth.month - 1, 1)),
                ),
                Text(
                  DateFormat('MMMM yyyy', 'de_DE').format(currentMonth),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => onMonthChanged(DateTime(currentMonth.year, currentMonth.month + 1, 1)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: weekdayHeaders.map((h) => Expanded(
                  child: Center(
                    child: Text(h, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey[500])),
                  ),
                )).toList()),
                ...List.generate((firstWeekday + daysInMonth + 6) ~/ 7, (weekIndex) {
                  final startDay = weekIndex * 7 - firstWeekday + 1;
                  return Row(children: List.generate(7, (col) {
                    final day = startDay + col;
                    if (day < 1 || day > daysInMonth) return const Expanded(child: SizedBox());
                    final date = DateTime(currentMonth.year, currentMonth.month, day);
                    final isDateToday = date == today;
                    final isSelected = selectedDate == date;
                    final hasEvent = eventDays.contains(day);
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => onDateSelected(selectedDate == date ? null : date),
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Theme.of(context).colorScheme.primaryContainer
                                : isDateToday
                                    ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.15)
                                    : null,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "$day",
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isDateToday ? FontWeight.bold : FontWeight.normal,
                                  color: isDateToday
                                      ? Theme.of(context).colorScheme.primary
                                      : isSelected
                                          ? Theme.of(context).colorScheme.onPrimaryContainer
                                          : null,
                                ),
                              ),
                              if (hasEvent)
                                Container(
                                  width: 5,
                                  height: 5,
                                  margin: const EdgeInsets.only(top: 2),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Theme.of(context).colorScheme.onPrimaryContainer
                                        : Theme.of(context).colorScheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }));
                }),
              ],
            ),
          ),
          if (selectedDate != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: TextButton.icon(
                onPressed: () => onDateSelected(null),
                icon: const Icon(Icons.clear, size: 16),
                label: const Text("Alle anzeigen"),
              ),
            ),
        ],
      ),
    );
  }
}
