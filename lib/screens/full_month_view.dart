import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';

class FullMonthView extends StatelessWidget {
  final DateTime focusedMonth;
  final DateTime? selectedDate;
  final List<EventModel> events;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime?> onDateSelected;
  final ValueChanged<EventModel>? onEventTap;

  const FullMonthView({
    super.key,
    required this.focusedMonth,
    this.selectedDate,
    required this.events,
    required this.onMonthChanged,
    required this.onDateSelected,
    this.onEventTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstOfMonth = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final lastOfMonth = DateTime(focusedMonth.year, focusedMonth.month + 1, 0);
    final firstWeekday = (firstOfMonth.weekday - 1) % 7;
    final daysInMonth = lastOfMonth.day;

    final eventsByDay = <int, List<EventModel>>{};
    for (final e in events) {
      final d = e.start;
      if (d.year == focusedMonth.year && d.month == focusedMonth.month) {
        eventsByDay.putIfAbsent(d.day, () => []).add(e);
      }
    }

    final weekHeaders = ["MO", "DI", "MI", "DO", "FR", "SA", "SO"];

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: cs.surface,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => onMonthChanged(DateTime(focusedMonth.year, focusedMonth.month - 1, 1)),
              ),
              Text(
                DateFormat('MMMM yyyy', 'de_DE').format(focusedMonth),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () => onMonthChanged(DateTime(focusedMonth.year, focusedMonth.month + 1, 1)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: weekHeaders.map((h) => Expanded(
              child: Center(
                child: Text(h, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: cs.onSurfaceVariant)),
              ),
            )).toList(),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              children: List.generate((firstWeekday + daysInMonth + 6) ~/ 7, (weekIndex) {
                final startDay = weekIndex * 7 - firstWeekday + 1;
                return Expanded(
                  child: Row(
                    children: List.generate(7, (col) {
                      final day = startDay + col;
                      if (day < 1 || day > daysInMonth) return Expanded(child: Container());
                      final date = DateTime(focusedMonth.year, focusedMonth.month, day);
                      final isToday = date == today;
                      final isSelected = selectedDate != null && date == selectedDate;
                      final dayEvts = eventsByDay[day] ?? [];

                      return Expanded(
                        child: GestureDetector(
                          onTap: () => onDateSelected(selectedDate == date ? null : date),
                          child: Container(
                            margin: const EdgeInsets.all(1),
                            decoration: BoxDecoration(
                              color: isSelected ? cs.primaryContainer : null,
                              borderRadius: BorderRadius.circular(4),
                              border: isToday ? Border.all(color: cs.primary, width: 1.5) : null,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(left: 3, top: 2),
                                  child: Text(
                                    '$day',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                                      color: isSelected ? cs.onPrimaryContainer : cs.onSurface,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: SingleChildScrollView(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: dayEvts.take(4).map((e) => GestureDetector(
                                        onTap: () => onEventTap?.call(e),
                                        child: Container(
                                          margin: const EdgeInsets.only(left: 2, top: 1),
                                          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: e.calendarColor.withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(3),
                                          ),
                                          child: Text(
                                            '${e.allDay ? '' : '${DateFormat('HH:mm').format(e.start)} '}${e.title}',
                                            style: TextStyle(fontSize: 8, color: e.calendarColor),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )).toList(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}
