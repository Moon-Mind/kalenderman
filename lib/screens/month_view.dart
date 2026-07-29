import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';

class MonthView extends StatefulWidget {
  final DateTime focusedMonth;
  final DateTime? selectedDate;
  final List<EventModel> events;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime?> onDateSelected;
  final ValueChanged<EventModel>? onEventTap;
  final ValueChanged<DateTime>? onLongPressDate;

  const MonthView({
    super.key,
    required this.focusedMonth,
    this.selectedDate,
    required this.events,
    required this.onMonthChanged,
    required this.onDateSelected,
    this.onEventTap,
    this.onLongPressDate,
  });

  @override
  State<MonthView> createState() => _MonthViewState();
}

class _MonthViewState extends State<MonthView> {
  bool _showHint = true;

  @override
  void initState() {
    super.initState();
    _startHintTimer();
  }

  void _startHintTimer() {
    Future.delayed(const Duration(seconds: 6), () {
      if (mounted) setState(() => _showHint = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstOfMonth = DateTime(widget.focusedMonth.year, widget.focusedMonth.month, 1);
    final lastOfMonth = DateTime(widget.focusedMonth.year, widget.focusedMonth.month + 1, 0);
    final firstWeekday = (firstOfMonth.weekday - 1) % 7;
    final daysInMonth = lastOfMonth.day;
    final totalCells = firstWeekday + daysInMonth;
    final rows = (totalCells + 6) ~/ 7;
    final weekHeaders = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"];

    final prevMonthDays = firstWeekday;
    final prevMonth = DateTime(widget.focusedMonth.year, widget.focusedMonth.month, 0);
    final prevMonthDaysTotal = prevMonth.day;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 12, 4),
          child: Row(
            children: [
              const SizedBox(width: 40),
              ...weekHeaders.map((h) => Expanded(
                child: Center(
                  child: Text(h, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
                ),
              )),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cellHeight = (constraints.maxHeight) / rows;
              return Column(
                children: List.generate(rows, (rowIndex) {
                  return SizedBox(
                    height: cellHeight,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 40,
                          child: Center(
                            child: _buildWeekNumber(rowIndex, firstWeekday, daysInMonth, cs),
                          ),
                        ),
                        Expanded(
                          child: Row(
                            children: List.generate(7, (colIndex) {
                              final cellIndex = rowIndex * 7 + colIndex;
                              final dayNum = cellIndex - prevMonthDays + 1;
                              final isOutsideMonth = dayNum < 1 || dayNum > daysInMonth;

                              final date = dayNum < 1
                                  ? DateTime(widget.focusedMonth.year, widget.focusedMonth.month - 1, prevMonthDaysTotal + dayNum)
                                  : dayNum > daysInMonth
                                      ? DateTime(widget.focusedMonth.year, widget.focusedMonth.month + 1, dayNum - daysInMonth)
                                      : DateTime(widget.focusedMonth.year, widget.focusedMonth.month, dayNum);

                              final isToday = date == today;
                              final dayEvents = _eventsForDate(date);

                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => widget.onDateSelected(widget.selectedDate == date ? null : date),
                                  onLongPress: () => widget.onLongPressDate?.call(date),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isToday ? const Color(0xFFFFF8E1) : null,
                                      border: Border(
                                        right: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5), width: 0.5),
                                        bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5), width: 0.5),
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 2, top: 2),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 3),
                                            child: Text(
                                              isOutsideMonth ? '' : '$dayNum',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                                                color: isOutsideMonth ? cs.outlineVariant : isToday ? const Color(0xFFD84315) : cs.onSurface,
                                              ),
                                              textAlign: TextAlign.right,
                                            ),
                                          ),
                                          const Spacer(),
                                          ...dayEvents.take(3).map((e) => Container(
                                            height: 4,
                                            margin: const EdgeInsets.only(left: 1, bottom: 1.5),
                                            decoration: BoxDecoration(
                                              color: e.calendarColor.withValues(alpha: 0.6),
                                              borderRadius: BorderRadius.circular(2),
                                            ),
                                          )),
                                          if (dayEvents.length > 3)
                                            Padding(
                                              padding: const EdgeInsets.only(right: 3, top: 1),
                                              child: Text('+${dayEvents.length - 3}', style: TextStyle(fontSize: 8, color: cs.onSurfaceVariant, height: 1)),
                                            ),
                                          const SizedBox(height: 1),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              );
            },
          ),
        ),
        if (_showHint)
          Padding(
            padding: const EdgeInsets.only(bottom: 8, right: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                GestureDetector(
                  onTap: () => setState(() => _showHint = false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.touch_app, size: 14, color: cs.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Text(
                          'Lang drücken, um Wochenansicht zu öffnen',
                          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildWeekNumber(int rowIndex, int firstWeekday, int daysInMonth, ColorScheme cs) {
    final day = rowIndex * 7 - firstWeekday + 1;
    final clippedDay = day.clamp(1, daysInMonth);
    final date = DateTime(widget.focusedMonth.year, widget.focusedMonth.month, clippedDay);
    final weekNum = _isoWeekNumber(date);
    return Text(
      'KW $weekNum',
      style: TextStyle(fontSize: 9, color: cs.outline, fontWeight: FontWeight.w500),
    );
  }

  List<EventModel> _eventsForDate(DateTime date) {
    final dayStart = DateTime(date.year, date.month, date.day);
    return widget.events.where((e) {
      final evStart = DateTime(e.start.year, e.start.month, e.start.day);
      final evEnd = DateTime(e.effectiveEnd.year, e.effectiveEnd.month, e.effectiveEnd.day);
      return !evEnd.isBefore(dayStart) && !evStart.isAfter(dayStart);
    }).toList()
      ..sort((a, b) {
        final aMultiDay = _isMultiDay(a);
        final bMultiDay = _isMultiDay(b);
        if (aMultiDay && !bMultiDay) return -1;
        if (!aMultiDay && bMultiDay) return 1;
        return a.start.compareTo(b.start);
      });
  }

  bool _isMultiDay(EventModel e) {
    final s = DateTime(e.start.year, e.start.month, e.start.day);
    final end = DateTime(e.effectiveEnd.year, e.effectiveEnd.month, e.effectiveEnd.day);
    return !end.isAtSameMomentAs(s);
  }

  int _isoWeekNumber(DateTime date) {
    final dayOfYear = int.parse(DateFormat('D').format(date));
    final dayOfWeek = date.weekday;
    return ((dayOfYear - dayOfWeek + 10) / 7).floor();
  }

  @override
  void didUpdateWidget(MonthView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusedMonth != widget.focusedMonth) {
      _startHintTimer();
    }
  }
}
