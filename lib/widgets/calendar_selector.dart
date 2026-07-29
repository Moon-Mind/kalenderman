import 'package:flutter/material.dart';
import '../models/calendar_model.dart';

class CalendarSelector extends StatelessWidget {
  final List<CalendarModel> calendars;
  final Set<String> selectedIds;
  final ValueChanged<String> onToggle;
  final VoidCallback? onSelectAll;
  final VoidCallback? onDeselectAll;

  const CalendarSelector({
    super.key,
    required this.calendars,
    required this.selectedIds,
    required this.onToggle,
    this.onSelectAll,
    this.onDeselectAll,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Kalender', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(onPressed: onSelectAll, child: const Text('Alle')),
                  TextButton(onPressed: onDeselectAll, child: const Text('Keine')),
                ],
              ),
            ],
          ),
        ),
        Text('${calendars.length} Kalender', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        const SizedBox(height: 8),
        ...calendars.map((c) => CheckboxListTile(
          secondary: Container(
            width: 16, height: 16,
            decoration: BoxDecoration(color: c.color, shape: BoxShape.circle),
          ),
          title: Text(c.name),
          subtitle: c.accountName != null ? Text(c.accountName!, style: const TextStyle(fontSize: 11)) : null,
          value: selectedIds.contains(c.id),
          onChanged: (_) => onToggle(c.id),
        )),
      ],
    );
  }
}
