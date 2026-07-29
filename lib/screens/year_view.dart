import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';

class YearView extends StatelessWidget {
  final int focusedYear;
  final List<EventModel> events;
  final ValueChanged<int> onYearChanged;
  final void Function(int year, int month) onMonthSelected;

  const YearView({
    super.key,
    required this.focusedYear,
    required this.events,
    required this.onYearChanged,
    required this.onMonthSelected,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Column(
      children: [
        Divider(height: 1, thickness: 1, color: cs.outlineVariant),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 1.05,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: 12,
            itemBuilder: (context, index) {
              final month = index + 1;
              return _MonthTile(
                year: focusedYear,
                month: month,
                today: today,
                allEvents: events,
                cs: cs,
                onTap: () => onMonthSelected(focusedYear, month),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MonthTile extends StatelessWidget {
  final int year;
  final int month;
  final DateTime today;
  final List<EventModel> allEvents;
  final ColorScheme cs;
  final VoidCallback onTap;

  const _MonthTile({
    required this.year,
    required this.month,
    required this.today,
    required this.allEvents,
    required this.cs,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final firstOfMonth = DateTime(year, month, 1);
    final lastOfMonth = DateTime(year, month + 1, 0);
    final firstWeekday = (firstOfMonth.weekday - 1) % 7;
    final daysInMonth = lastOfMonth.day;
    final totalCells = firstWeekday + daysInMonth;
    final rows = (totalCells + 6) ~/ 7;
    final weekHeaders = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"];
    final prevMonth = DateTime(year, month, 0);
    final prevMonthDaysTotal = prevMonth.day;

    final eventDays = _buildEventDays();
    final multiDaySpans = _buildMultiDaySpans();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cs.outlineVariant, width: 0.5),
        ),
        child: Column(
          children: [
            Text(
              DateFormat('MMMM', 'de_DE').format(firstOfMonth),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: cs.onSurface),
            ),
            const SizedBox(height: 4),
            Row(
              children: weekHeaders.map((h) => Expanded(
                child: Center(child: Text(h, style: TextStyle(fontSize: 6, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant))),
              )).toList(),
            ),
            const SizedBox(height: 1),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final cellW = (constraints.maxWidth) / 7;
                  final cellH = (constraints.maxHeight) / rows;
                  return Column(
                    children: List.generate(rows, (rowIndex) {
                      return SizedBox(
                        height: cellH,
                        child: Stack(
                          children: [
                            ...multiDaySpans.where((span) => span.row == rowIndex).map((span) {
                              final left = span.startCol * cellW;
                              final width = (span.endCol - span.startCol + 1) * cellW;
                              return Positioned(
                                left: left,
                                width: width,
                                top: cellH * 0.35,
                                height: cellH * 0.5,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: span.color.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              );
                            }),
                            Row(
                              children: List.generate(7, (colIndex) {
                                final cellIndex = rowIndex * 7 + colIndex;
                                final day = cellIndex - firstWeekday + 1;
                                final isOutside = day < 1 || day > daysInMonth;

                                DateTime date;
                                if (day < 1) {
                                  date = DateTime(year, month - 1, prevMonthDaysTotal + day);
                                } else if (day > daysInMonth) {
                                  date = DateTime(year, month + 1, day - daysInMonth);
                                } else {
                                  date = DateTime(year, month, day);
                                }

                                final isToday = date == today;
                                final ev = eventDays[day];

                                return Expanded(
                                  child: Center(
                                    child: _buildDayContent(day, isOutside, isToday, ev),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      );
                    }),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayContent(int day, bool isOutside, bool isToday, _DayEvents? ev) {
    if (isOutside) return const SizedBox();

    if (ev != null && ev.hasMultiDay) {
      return SizedBox(
        width: 16, height: 14,
        child: Center(
          child: Text(
            '$day',
            style: TextStyle(fontSize: 8, fontWeight: FontWeight.w500, color: cs.onSurface),
          ),
        ),
      );
    }

    return SizedBox(
      width: 16, height: 14,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (ev != null && !ev.hasMultiDay && ev.colors.isNotEmpty)
            Positioned(
              bottom: 1,
              child: Container(
                width: 5, height: 5,
                decoration: BoxDecoration(
                  color: ev.colors.first,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          if (isToday)
            Container(
              width: 16, height: 14,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          Text(
            '$day',
            style: TextStyle(
              fontSize: 8,
              fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
              color: isToday ? cs.primary : cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Map<int, _DayEvents> _buildEventDays() {
    final result = <int, _DayEvents>{};
    for (final e in allEvents) {
      final s = DateTime(e.start.year, e.start.month, e.start.day);
      final end = DateTime(e.effectiveEnd.year, e.effectiveEnd.month, e.effectiveEnd.day);
      if (e.start.year == year && e.start.month == month) {
        result.putIfAbsent(s.day, () => _DayEvents()).add(e.calendarColor, false);
      }
      if (!end.isAtSameMomentAs(s) && end.year == year && end.month == month) {
        for (int d = s.day; d <= end.day; d++) {
          if (d >= 1 && d <= 31) {
            result.putIfAbsent(d, () => _DayEvents()).add(e.calendarColor, true);
          }
        }
      }
    }
    return result;
  }

  List<_MultiDaySpan> _buildMultiDaySpans() {
    final spans = <_MultiDaySpan>[];
    final firstOfMonth = DateTime(year, month, 1);
    final lastOfMonth = DateTime(year, month + 1, 0);
    final firstWeekday = (firstOfMonth.weekday - 1) % 7;

    for (final e in allEvents) {
      final s = DateTime(e.start.year, e.start.month, e.start.day);
      final end = DateTime(e.effectiveEnd.year, e.effectiveEnd.month, e.effectiveEnd.day);
      if (end.isAtSameMomentAs(s)) continue;

      final spanStart = s.isBefore(firstOfMonth) ? firstOfMonth : s;
      final spanEnd = end.isAfter(lastOfMonth) ? lastOfMonth : end;
      if (spanStart.isAfter(spanEnd)) continue;

      if (spanStart.month != month || spanEnd.month != month) continue;

      final startDay = spanStart.day;
      final endDay = spanEnd.day;
      final startCell = firstWeekday + startDay - 1;
      final endCell = firstWeekday + endDay - 1;
      final startRow = startCell ~/ 7;
      final endRow = endCell ~/ 7;

      if (startRow == endRow) {
        spans.add(_MultiDaySpan(
          row: startRow,
          startCol: startCell % 7,
          endCol: endCell % 7,
          color: e.calendarColor,
        ));
      } else {
        spans.add(_MultiDaySpan(
          row: startRow,
          startCol: startCell % 7,
          endCol: 6,
          color: e.calendarColor,
        ));
        for (int r = startRow + 1; r < endRow; r++) {
          spans.add(_MultiDaySpan(
            row: r, startCol: 0, endCol: 6, color: e.calendarColor,
          ));
        }
        spans.add(_MultiDaySpan(
          row: endRow, startCol: 0, endCol: endCell % 7, color: e.calendarColor,
        ));
      }
    }
    return spans;
  }
}

class _DayEvents {
  final List<Color> colors = [];
  bool hasMultiDay = false;

  void add(Color c, bool multiDay) {
    colors.add(c);
    if (multiDay) hasMultiDay = true;
  }
}

class _MultiDaySpan {
  final int row;
  final int startCol;
  final int endCol;
  final Color color;
  const _MultiDaySpan({
    required this.row,
    required this.startCol,
    required this.endCol,
    required this.color,
  });
}
