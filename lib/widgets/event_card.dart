import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';
import 'urgency_badge.dart';

class EventCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback? onTap;
  final bool compact;

  const EventCard({
    super.key,
    required this.event,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.7)),
        ),
        child: Row(
          children: [
            Container(
              width: 5,
              height: compact ? 40 : 50,
              decoration: BoxDecoration(
                color: event.calendarColor.withValues(alpha: 0.5),
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: compact ? 10 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: compact ? 13 : 15,
                        color: cs.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitle(context),
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: compact ? 11 : 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(right: compact ? 12 : 8),
              child: compact
                  ? const Icon(Icons.chevron_right, size: 16)
                  : UrgencyBadge(
                      date: event.start,
                      isEvent: true,
                      isDone: event.isPast,
                      accentColor: event.calendarColor,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _subtitle(BuildContext context) {
    if (event.allDay) {
      return 'Ganztägig';
    }
    final start = DateFormat('HH:mm', 'de_DE').format(event.start);
    final endTime = event.effectiveEnd;
    final endStr = DateFormat('HH:mm', 'de_DE').format(endTime);
    return '$start – $endStr';
  }
}