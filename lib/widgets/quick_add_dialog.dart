import 'package:flutter/material.dart';
import '../models/event_model.dart';

class QuickAddDialog extends StatefulWidget {
  final List<String> calendarIds;
  final String? selectedCalendarId;
  final DateTime? prefillDate;

  const QuickAddDialog({
    super.key,
    required this.calendarIds,
    this.selectedCalendarId,
    this.prefillDate,
  });

  @override
  State<QuickAddDialog> createState() => _QuickAddDialogState();
}

class _QuickAddDialogState extends State<QuickAddDialog> {
  late TextEditingController _controller;
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AlertDialog(
      title: const Text('Schnell-Erfassung'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            focusNode: _focusNode,
            decoration: InputDecoration(
              hintText: 'z.B. "Mittagessen morgen um 12:30 #essen"',
              hintStyle: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _submit(context),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Beispiele:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: cs.onSurfaceVariant)),
                const SizedBox(height: 4),
                Text('• "Kaffee Fr 15:00"', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                Text('• "Meeting jeden 2. Di 10:00 #work"', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                Text('• "Geburtstagsparty 24.12. 20:00"', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => _submit(context), child: const Text('Hinzufügen')),
      ],
    );
  }

  void _submit(BuildContext context) {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final event = _parseNaturalLanguage(text);
    if (event != null) {
      Navigator.pop(context, event);
    } else {
      Navigator.pop(context, EventModel(
        calendarId: widget.selectedCalendarId ?? (widget.calendarIds.isNotEmpty ? widget.calendarIds.first : ''),
        title: text,
        start: widget.prefillDate ?? DateTime.now(),
      ));
    }
  }

  EventModel? _parseNaturalLanguage(String text) {
    var title = text;
    final tags = <String>[];

    final tagMatch = RegExp(r'#(\w+)').allMatches(text);
    for (final m in tagMatch) {
      tags.add(m.group(1)!);
    }
    title = title.replaceAll(RegExp(r'#\w+\s*'), '').trim();

    DateTime? date;
    DateTime? time;

    if (title.contains('morgen')) {
      date = DateTime.now().add(const Duration(days: 1));
      title = title.replaceAll(RegExp(r'morgen\s*', caseSensitive: false), '').trim();
    } else if (title.contains('übermorgen')) {
      date = DateTime.now().add(const Duration(days: 2));
      title = title.replaceAll(RegExp(r'übermorgen\s*', caseSensitive: false), '').trim();
    } else if (title.contains('heute')) {
      date = DateTime.now();
      title = title.replaceAll(RegExp(r'heute\s*', caseSensitive: false), '').trim();
    }

    final timeMatch = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(title);
    if (timeMatch != null) {
      time = DateTime.now().copyWith(hour: int.parse(timeMatch.group(1)!), minute: int.parse(timeMatch.group(2)!));
      title = title.replaceAll(RegExp(r'\s*\d{1,2}:\d{2}\s*'), '').trim();
    }

    final dateMatch = RegExp(r'(\d{1,2})\.(\d{1,2})(?:\.(\d{4}))?').firstMatch(title);
    if (dateMatch != null) {
      final day = int.parse(dateMatch.group(1)!);
      final month = int.parse(dateMatch.group(2)!);
      final year = dateMatch.group(3) != null ? int.parse(dateMatch.group(3)!) : DateTime.now().year;
      date = DateTime(year, month, day);
      title = title.replaceAll(RegExp(r'\s*\d{1,2}\.\d{1,2}(?:\.\d{4})?\s*'), '').trim();
    }

    final now = DateTime.now();
    final start = DateTime(
      date?.year ?? now.year,
      date?.month ?? now.month,
      date?.day ?? now.day,
      time?.hour ?? 12,
      time?.minute ?? 0,
    );

    return EventModel(
      calendarId: widget.selectedCalendarId ?? (widget.calendarIds.isNotEmpty ? widget.calendarIds.first : ''),
      title: title,
      start: start,
      end: start.add(const Duration(hours: 1)),
      tags: tags,
    );
  }
}
