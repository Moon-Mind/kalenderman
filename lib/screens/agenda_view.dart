import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';
import '../models/calendar_model.dart';
import '../widgets/event_card.dart';

class AgendaView extends StatelessWidget {
  final List<EventModel> events;
  final List<CalendarModel> calendars;
  final DateTime? selectedDate;
  final ValueChanged<EventModel> onEventTap;
  final ValueChanged<DateTime?> onDateChanged;

  const AgendaView({
    super.key,
    required this.events,
    required this.calendars,
    this.selectedDate,
    required this.onEventTap,
    required this.onDateChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final grouped = _groupEvents(events);

    if (events.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_note, size: 64, color: cs.outlineVariant),
            const SizedBox(height: 16),
            Text('Keine anstehenden Termine', style: TextStyle(color: cs.onSurfaceVariant)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 80),
      itemCount: grouped.length,
      itemBuilder: (context, index) {
        final entry = grouped.entries.elementAt(index);
        final date = entry.key;
        final dayEvents = entry.value;
        final dayDiff = date.difference(today).inDays;
        final dow = DateFormat('E', 'de_DE').format(date);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      '${date.day}',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w500,
                        height: 1.1,
                        color: cs.onSurface,
                      ),
                    ),
                    Text(
                      dow,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _relativeText(dayDiff),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w400,
                        color: _relativeColor(dayDiff, cs),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  children: dayEvents.map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: EventCard(
                      event: e,
                      onTap: () => onEventTap(e),
                    ),
                  )).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Map<DateTime, List<EventModel>> _groupEvents(List<EventModel> events) {
    final sorted = List<EventModel>.from(events)
      ..sort((a, b) => a.start.compareTo(b.start));

    final grouped = <DateTime, List<EventModel>>{};
    for (final e in sorted) {
      final day = DateTime(e.start.year, e.start.month, e.start.day);
      grouped.putIfAbsent(day, () => []).add(e);
    }
    return grouped;
  }

  String _relativeText(int dayDiff) {
    if (dayDiff == 0) return 'heute';
    if (dayDiff == 1) return 'morgen';
    if (dayDiff == 2) return 'übermorgen';
    if (dayDiff > 2) return 'in $dayDiff tagen';
    if (dayDiff == -1) return 'gestern';
    return '';
  }

  Color _relativeColor(int dayDiff, ColorScheme cs) {
    if (dayDiff == 0) return const Color(0xFF2E7D32);
    if (dayDiff == 1) return const Color(0xFF1565C0);
    return cs.onSurfaceVariant;
  }
}
