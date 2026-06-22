import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:device_calendar/device_calendar.dart';
import 'urgency_badge.dart';

bool _isInCurrentWeek(DateTime date) {
  final now = DateTime.now();
  final monday = now.subtract(Duration(days: now.weekday - 1));
  final sunday = monday.add(const Duration(days: 6));
  final target = DateTime(date.year, date.month, date.day);
  return !target.isBefore(monday) && !target.isAfter(sunday);
}

class EventCard extends StatelessWidget {
  final Event event;
  final DateTime eventDate;
  final Color accentColor;
  final VoidCallback? onTap;

  const EventCard({
    super.key,
    required this.event,
    required this.eventDate,
    required this.accentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: accentColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            UrgencyBadge(date: eventDate, isEvent: true, accentColor: accentColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title ?? "Unbenannt",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: cs.onSurface),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    () {
                      final hasTime = eventDate.hour != 0 || eventDate.minute != 0;
                      final timeStr = hasTime ? DateFormat('HH:mm', 'de_DE').format(eventDate) : '';
                      final dayStr = _isInCurrentWeek(eventDate)
                          ? DateFormat('E', 'de_DE').format(eventDate)
                          : DateFormat('EEE, d. MMM', 'de_DE').format(eventDate);
                      final dateStr = hasTime ? '$dayStr $timeStr' : dayStr;
                      return 'Termin • $dateStr';
                    }(),
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: accentColor),
          ],
        ),
      ),
    );
  }
}
