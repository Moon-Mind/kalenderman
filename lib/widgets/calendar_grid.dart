import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';

class CalendarGrid extends StatelessWidget {
  final DateTime focusedMonth;
  final DateTime? selectedDate;
  final List<EventModel> events;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime?> onDateSelected;
  final bool showWeekNumbers;
  final bool compact;

  const CalendarGrid({
    super.key,
    required this.focusedMonth,
    this.selectedDate,
    required this.events,
    required this.onMonthChanged,
    required this.onDateSelected,
    this.showWeekNumbers = false,
    this.compact = false,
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

    final weekHeaders = ['MO', 'DI', 'MI', 'DO', 'FR', 'SA', 'SO'];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 8, vertical: compact ? 4 : 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                iconSize: compact ? 18 : 24,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => onMonthChanged(DateTime(focusedMonth.year, focusedMonth.month - 1, 1)),
              ),
              Text(
                DateFormat('MMMM yyyy', 'de_DE').format(focusedMonth),
                style: TextStyle(fontSize: compact ? 13 : 16, fontWeight: FontWeight.bold),
              ),
              IconButton(
                iconSize: compact ? 18 : 24,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => onMonthChanged(DateTime(focusedMonth.year, focusedMonth.month + 1, 1)),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (showWeekNumbers)
                    SizedBox(width: compact ? 20 : 28),
                  ...weekHeaders.map((h) => Expanded(
                    child: Center(
                      child: Text(h, style: TextStyle(fontSize: compact ? 9 : 11, fontWeight: FontWeight.bold, color: cs.onSurfaceVariant)),
                    ),
                  )),
                ],
              ),
              ...List.generate((firstWeekday + daysInMonth + 6) ~/ 7, (weekIndex) {
                final startDay = weekIndex * 7 - firstWeekday + 1;
                return Row(
                  children: [
                    if (showWeekNumbers)
                      SizedBox(
                        width: compact ? 20 : 28,
                        child: Center(
                          child: Text(
                            '${_isoWeekNumber(DateTime(focusedMonth.year, focusedMonth.month, startDay.clamp(1, daysInMonth)))}',
                            style: TextStyle(fontSize: compact ? 8 : 10, color: cs.outline),
                          ),
                        ),
                      ),
                    ...List.generate(7, (col) {
                      final day = startDay + col;
                      if (day < 1 || day > daysInMonth) return Expanded(child: const SizedBox());
                      final date = DateTime(focusedMonth.year, focusedMonth.month, day);
                      final isToday = date == today;
                      final isSelected = selectedDate != null && date == selectedDate;
                      final dayEvts = eventsByDay[day] ?? [];

                      return Expanded(
                        child: GestureDetector(
                          onTap: () => onDateSelected(selectedDate == date ? null : date),
                          child: Container(
                            height: compact ? 24 : 40,
                            margin: const EdgeInsets.all(1),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? cs.primaryContainer
                                  : isToday
                                      ? cs.primary.withValues(alpha: 0.12)
                                      : null,
                              borderRadius: BorderRadius.circular(compact ? 4 : 6),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$day',
                                  style: TextStyle(
                                    fontSize: compact ? 9 : 12,
                                    fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                                    color: isToday ? cs.primary : isSelected ? cs.onPrimaryContainer : cs.onSurface,
                                  ),
                                ),
                                if (dayEvts.isNotEmpty)
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: dayEvts.take(3).map((e) => Container(
                                      width: compact ? 3 : 4,
                                      height: compact ? 3 : 4,
                                      margin: const EdgeInsets.only(right: 1),
                                      decoration: BoxDecoration(
                                        color: isSelected ? cs.onPrimaryContainer : e.calendarColor,
                                        shape: BoxShape.circle,
                                      ),
                                    )).toList(),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  int _isoWeekNumber(DateTime date) {
    final dayOfYear = int.parse(DateFormat('D').format(date));
    final dayOfWeek = date.weekday;
    return ((dayOfYear - dayOfWeek + 10) / 7).floor();
  }
}
