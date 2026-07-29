import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';

class EventQuickViewSheet extends StatelessWidget {
  final EventModel event;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const EventQuickViewSheet({
    super.key,
    required this.event,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final start = event.start;
    final end = event.effectiveEnd;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4, height: 44,
                decoration: BoxDecoration(
                  color: event.calendarColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  event.title,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'edit') onEdit?.call();
                  if (v == 'delete') onDelete?.call();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Row(
                    children: [Icon(Icons.edit, size: 18), SizedBox(width: 8), Text('Bearbeiten')],
                  )),
                  const PopupMenuItem(value: 'delete', child: Row(
                    children: [Icon(Icons.delete_outline, size: 18), SizedBox(width: 8), Text('Löschen')],
                  )),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (event.description != null && event.description!.isNotEmpty) ...[
            _row(Icons.description, 'Beschreibung', event.description!, cs),
            const SizedBox(height: 12),
          ],
          if (event.location != null && event.location!.isNotEmpty) ...[
            _row(Icons.location_on, 'Ort', event.location!, cs),
            const SizedBox(height: 12),
          ],
          _row(Icons.calendar_month, 'Datum', DateFormat('EEEE, d. MMMM yyyy', 'de_DE').format(start), cs),
          const SizedBox(height: 12),
          _row(
            Icons.access_time,
            'Zeit',
            event.allDay
                ? 'Ganztägig'
                : '${DateFormat('HH:mm', 'de_DE').format(start)} – ${DateFormat('HH:mm', 'de_DE').format(end)}',
            cs,
          ),
          const SizedBox(height: 12),
          _row(Icons.folder, 'Kalender', event.calendarName ?? 'Unbekannt', cs),
          if (event.url != null) ...[
            const SizedBox(height: 12),
            _row(Icons.link, 'URL', event.url!, cs),
          ],
          if (event.tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.label, size: 18, color: cs.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: event.tags.map((t) => Chip(
                      label: Text(t, style: const TextStyle(fontSize: 11)),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    )).toList(),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('Bearbeiten'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Löschen'),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, String value, ColorScheme cs) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: cs.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 14), maxLines: 5, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }
}
