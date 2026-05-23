import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:device_calendar/device_calendar.dart';
import 'urgency_badge.dart';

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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).brightness == Brightness.light ? Colors.grey[300]! : Colors.grey[800]!),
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
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    "Termin • ${DateFormat('EEE, d. MMM', 'de_DE').format(eventDate)}",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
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
