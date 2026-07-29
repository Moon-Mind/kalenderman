import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';
import '../models/calendar_model.dart';

class WeekView extends StatelessWidget {
  final List<EventModel> events;
  final List<CalendarModel> calendars;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;
  final ValueChanged<EventModel> onEventTap;

  const WeekView({
    super.key,
    required this.events,
    required this.calendars,
    required this.selectedDate,
    required this.onDateChanged,
    required this.onEventTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final weekStart = _weekStart(selectedDate);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Column(
      children: [
        _buildHeader(context, cs, weekStart),
        Expanded(child: _buildWeekGrid(context, cs, weekStart, today)),
      ],
    );
  }

  DateTime _weekStart(DateTime date) {
    final start = date.subtract(Duration(days: date.weekday - 1));
    return DateTime(start.year, start.month, start.day);
  }

  Widget _buildHeader(BuildContext context, ColorScheme cs, DateTime weekStart) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onDateChanged(weekStart.subtract(const Duration(days: 7))),
          ),
          Text(
            '${DateFormat('d.M.', 'de_DE').format(weekStart)} – ${DateFormat('d.M.yyyy', 'de_DE').format(weekStart.add(const Duration(days: 6)))}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => onDateChanged(weekStart.add(const Duration(days: 7))),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekGrid(BuildContext context, ColorScheme cs, DateTime weekStart, DateTime today) {
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 80),
      itemCount: 7,
      itemBuilder: (context, dayIndex) {
        final day = weekStart.add(Duration(days: dayIndex));
        final isToday = day == today;
        final dayEvents = events.where((e) {
          final d = e.start;
          return d.year == day.year && d.month == day.month && d.day == day.day;
        }).toList()..sort((a, b) => a.start.compareTo(b.start));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: isToday ? cs.primaryContainer.withValues(alpha: 0.3) : null,
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: Text(
                      DateFormat('E', 'de_DE').format(day)[0].toUpperCase(),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: cs.onSurfaceVariant),
                    ),
                  ),
                  Container(
                    width: 32, height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isToday ? cs.primary : null,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${day.day}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isToday ? cs.onPrimary : cs.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    DateFormat('d. MMMM', 'de_DE').format(day),
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                  const Spacer(),
                  if (dayEvents.isNotEmpty)
                    Text('${dayEvents.length}', style: TextStyle(fontSize: 11, color: cs.outline)),
                ],
              ),
            ),
            ...dayEvents.take(3).map((e) => _eventTile(context, e)),
            if (dayEvents.length > 3)
              Padding(
                padding: const EdgeInsets.only(left: 60),
                child: TextButton(
                  onPressed: () => onDateChanged(day),
                  child: Text('+${dayEvents.length - 3} mehr'),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _eventTile(BuildContext context, EventModel e) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 44, right: 8, top: 2, bottom: 2),
      child: GestureDetector(
        onTap: () => onEventTap(e),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: e.calendarColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border(left: BorderSide(color: e.calendarColor, width: 3)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(e.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
              ),
              Text(
                e.allDay ? '' : DateFormat('HH:mm').format(e.start),
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
