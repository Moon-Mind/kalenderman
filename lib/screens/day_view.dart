import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';
import '../models/calendar_model.dart';

class DayView extends StatelessWidget {
  final List<EventModel> events;
  final List<CalendarModel> calendars;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;
  final ValueChanged<EventModel> onEventTap;
  final int daysToShow;

  const DayView({
    super.key,
    required this.events,
    required this.calendars,
    required this.selectedDate,
    required this.onDateChanged,
    required this.onEventTap,
    this.daysToShow = 1,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final dayEvents = <DateTime, List<EventModel>>{};
    for (int i = 0; i < daysToShow; i++) {
      final day = selectedDate.add(Duration(days: i));
      final dayKey = DateTime(day.year, day.month, day.day);
      dayEvents[dayKey] = events.where((e) {
        final d = e.start;
        return d.year == day.year && d.month == day.month && d.day == day.day;
      }).toList()..sort((a, b) => a.start.compareTo(b.start));
    }

    return Column(
      children: [
        _buildDateHeader(context, cs, today),
        Expanded(
          child: daysToShow == 1
              ? _buildSingleDayTimeline(context, cs, today, dayEvents)
              : _buildMultiDayTimeline(context, cs, today, dayEvents),
        ),
      ],
    );
  }

  Widget _buildDateHeader(BuildContext context, ColorScheme cs, DateTime today) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onDateChanged(selectedDate.subtract(const Duration(days: 1))),
          ),
          Text(
            DateFormat('EEEE, d. MMMM yyyy', 'de_DE').format(selectedDate),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => onDateChanged(selectedDate.add(const Duration(days: 1))),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleDayTimeline(
    BuildContext context, ColorScheme cs, DateTime today, Map<DateTime, List<EventModel>> dayEvents,
  ) {
    final dayKey = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    final dayEvts = dayEvents[dayKey] ?? [];

    return ListView(
      padding: const EdgeInsets.only(bottom: 80),
      children: [
        for (int hour = 0; hour < 24; hour++)
          _buildHourSlot(context, cs, today, hour, dayEvts),
        if (dayEvts.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text('Keine Termine', style: TextStyle(color: cs.onSurfaceVariant)),
            ),
          ),
      ],
    );
  }

  Widget _buildMultiDayTimeline(
    BuildContext context, ColorScheme cs, DateTime today, Map<DateTime, List<EventModel>> dayEvents,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 80),
      itemCount: daysToShow + dayEvents.values.fold(0, (s, l) => s + l.length),
      itemBuilder: (context, index) {
        int i = 0;
        for (int d = 0; d < daysToShow; d++) {
          final day = selectedDate.add(Duration(days: d));
          final dayKey = DateTime(day.year, day.month, day.day);
          if (index == i) {
            return _dayHeader(context, cs, today, day);
          }
          i++;
          final evts = dayEvents[dayKey] ?? [];
          for (final e in evts) {
            if (index == i) {
              return _eventTile(context, e);
            }
            i++;
          }
        }
        return const SizedBox.shrink();
      },
    );
  }

  Widget _dayHeader(BuildContext context, ColorScheme cs, DateTime today, DateTime day) {
    final dayDiff = day.difference(today).inDays;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      color: cs.surfaceContainerLow,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: dayDiff == 0 ? cs.primaryContainer : cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              dayDiff == 0 ? 'HEUTE' : dayDiff == 1 ? 'MORGEN' : DateFormat('EEE', 'de_DE').format(day).toUpperCase(),
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: dayDiff == 0 ? cs.onPrimaryContainer : cs.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            DateFormat('d. MMMM yyyy', 'de_DE').format(day),
            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _eventTile(BuildContext context, EventModel e) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Card(
        child: ListTile(
          leading: Container(
            width: 4, height: 32,
            decoration: BoxDecoration(
              color: e.calendarColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          title: Text(e.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          subtitle: Text(
            e.allDay ? 'Ganztägig' : '${DateFormat('HH:mm').format(e.start)} – ${DateFormat('HH:mm').format(e.effectiveEnd)}',
            style: const TextStyle(fontSize: 12),
          ),
          trailing: const Icon(Icons.chevron_right, size: 18),
          onTap: () => onEventTap(e),
        ),
      ),
    );
  }

  Widget _buildHourSlot(BuildContext context, ColorScheme cs, DateTime today, int hour, List<EventModel> dayEvents) {
    final hourEvents = dayEvents.where((e) {
      final h = e.start.hour;
      return h == hour;
    }).toList();

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 60,
              child: Padding(
                padding: const EdgeInsets.only(top: 4, left: 8),
                child: Text(
                  '${hour.toString().padLeft(2, '0')}:00',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500),
                ),
              ),
            ),
            Expanded(
              child: Container(
                height: hourEvents.isEmpty ? 40 : hourEvents.length * 60.0,
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.3))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: hourEvents.map((e) => _hourEventTile(context, e)).toList(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _hourEventTile(BuildContext context, EventModel e) {
    return Padding(
      padding: const EdgeInsets.all(2),
      child: GestureDetector(
        onTap: () => onEventTap(e),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: e.calendarColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(4),
            border: Border(left: BorderSide(color: e.calendarColor, width: 3)),
          ),
          child: Text(
            '${e.title}  ${DateFormat('HH:mm').format(e.start)}',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: e.calendarColor),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
