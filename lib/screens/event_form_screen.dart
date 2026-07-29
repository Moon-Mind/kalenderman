import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/event_model.dart';
import '../models/calendar_model.dart';
import '../providers/calendar_provider.dart';

class EventFormScreen extends StatefulWidget {
  final EventModel? event;
  final List<CalendarModel>? calendars;
  final String? selectedCalendarId;
  final DateTime? prefillDate;

  const EventFormScreen({
    super.key,
    this.event,
    this.calendars,
    this.selectedCalendarId,
    this.prefillDate,
  });

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _locationController;
  late TextEditingController _urlController;
  late TextEditingController _tagsController;

  late DateTime _startDate;
  late TimeOfDay _startTime;
  late DateTime _endDate;
  late TimeOfDay _endTime;
  late bool _allDay;
  late String _selectedCalendarId;
  late EventAvailability _availability;
  late List<String> _tags;

  bool get _isEditing => widget.event != null;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    final prefill = widget.prefillDate ?? DateTime.now();

    _titleController = TextEditingController(text: e?.title ?? '');
    _descriptionController = TextEditingController(text: e?.description ?? '');
    _locationController = TextEditingController(text: e?.location ?? '');
    _urlController = TextEditingController(text: e?.url ?? '');
    _tagsController = TextEditingController();

    _startDate = e?.start ?? prefill;
    _startTime = TimeOfDay.fromDateTime(e?.start ?? DateTime.now());
    _endDate = e?.effectiveEnd ?? prefill.add(const Duration(hours: 1));
    _endTime = TimeOfDay.fromDateTime(e?.effectiveEnd ?? DateTime.now().add(const Duration(hours: 1)));
    _allDay = e?.allDay ?? false;
    _selectedCalendarId = widget.selectedCalendarId ?? '';
    _availability = e?.availability ?? EventAvailability.busy;
    _tags = List.from(e?.tags ?? []);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _urlController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calendars = widget.calendars ?? context.read<CalendarProvider>().calendars;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Termin bearbeiten' : 'Neuer Termin'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Speichern'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Titel', hintText: 'Termintitel'),
              validator: (v) => v == null || v.isEmpty ? 'Titel erforderlich' : null,
              autofocus: !_isEditing,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),

            _buildSection('Kalender'),
            DropdownButtonFormField<String>(
              initialValue: _selectedCalendarId.isEmpty ? null : _selectedCalendarId,
              decoration: const InputDecoration(hintText: 'Kalender auswählen'),
              items: calendars.map((c) => DropdownMenuItem(
                value: c.id,
                child: Row(
                  children: [
                    Container(width: 12, height: 12, decoration: BoxDecoration(color: c.color, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text(c.name),
                  ],
                ),
              )).toList(),
              onChanged: (v) => setState(() => _selectedCalendarId = v ?? ''),
            ),
            const SizedBox(height: 16),

            _buildSection('Datum & Zeit'),
            SwitchListTile(
              title: const Text('Ganztägig'),
              value: _allDay,
              onChanged: (v) => setState(() => _allDay = v),
              contentPadding: EdgeInsets.zero,
            ),
            if (!_allDay) ...[
              _buildDateTimePicker('Start', _startDate, _startTime, (d) {
                setState(() => _startDate = d);
              }, (t) {
                setState(() => _startTime = t);
              }),
              const SizedBox(height: 8),
              _buildDateTimePicker('Ende', _endDate, _endTime, (d) {
                setState(() => _endDate = d);
              }, (t) {
                setState(() => _endTime = t);
              }),
            ] else ...[
              _buildDatePicker('Start', _startDate, (d) => setState(() => _startDate = d)),
              const SizedBox(height: 8),
              _buildDatePicker('Ende', _endDate, (d) => setState(() => _endDate = d)),
            ],
            const SizedBox(height: 16),

            _buildSection('Details'),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(labelText: 'Beschreibung', hintText: 'Notizen...'),
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _locationController,
              decoration: const InputDecoration(labelText: 'Ort', hintText: 'Veranstaltungsort'),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _urlController,
              decoration: const InputDecoration(labelText: 'URL', hintText: 'https://...'),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 12),

            _buildSection('Verfügbarkeit'),
            DropdownButtonFormField<EventAvailability>(
              initialValue: _availability,
              decoration: const InputDecoration(),
              items: EventAvailability.values.map((a) => DropdownMenuItem(
                value: a,
                child: Text(_availabilityName(a)),
              )).toList(),
              onChanged: (v) => setState(() => _availability = v ?? EventAvailability.busy),
            ),
            const SizedBox(height: 16),

            _buildSection('Tags'),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                ..._tags.map((t) => Chip(
                  label: Text(t, style: const TextStyle(fontSize: 12)),
                  deleteIcon: const Icon(Icons.close, size: 16),
                  onDeleted: () => setState(() => _tags.remove(t)),
                )),
                ActionChip(
                  label: const Text('+', style: TextStyle(fontSize: 12)),
                  onPressed: () => _addTag(context),
                ),
              ],
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title, style: TextStyle(
        fontSize: 13, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary,
      )),
    );
  }

  Widget _buildDateTimePicker(String label, DateTime date, TimeOfDay time, ValueChanged<DateTime> onDateChanged, ValueChanged<TimeOfDay> onTimeChanged) {
    return Row(
      children: [
        Expanded(
          child: _buildDatePicker(label, date, onDateChanged),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: () async {
              final t = await showTimePicker(context: context, initialTime: time);
              if (t != null) onTimeChanged(t);
            },
            child: InputDecorator(
              decoration: InputDecoration(labelText: 'Zeit'),
              child: Text(time.format(context)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDatePicker(String label, DateTime date, ValueChanged<DateTime> onChanged) {
    return GestureDetector(
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: date,
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
          locale: const Locale('de', 'DE'),
        );
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(DateFormat('d. MMMM yyyy', 'de_DE').format(date)),
      ),
    );
  }

  void _addTag(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Tag hinzufügen'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'Tag-Name'),
            autofocus: true,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
            FilledButton(onPressed: () {
              if (controller.text.isNotEmpty) {
                setState(() => _tags.add(controller.text.trim()));
                Navigator.pop(ctx);
              }
            }, child: const Text('Hinzufügen')),
          ],
        );
      },
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final start = DateTime(
      _startDate.year, _startDate.month, _startDate.day,
      _allDay ? 0 : _startTime.hour,
      _allDay ? 0 : _startTime.minute,
    );
    final end = DateTime(
      _endDate.year, _endDate.month, _endDate.day,
      _allDay ? 0 : _endTime.hour,
      _allDay ? 0 : _endTime.minute,
    );

    final event = EventModel(
      id: widget.event?.id,
      calendarId: _selectedCalendarId,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
      location: _locationController.text.trim().isEmpty ? null : _locationController.text.trim(),
      start: start,
      end: _allDay ? end.add(const Duration(days: 1)) : end,
      allDay: _allDay,
      url: _urlController.text.trim().isEmpty ? null : _urlController.text.trim(),
      tags: _tags,
      availability: _availability,
    );

    Navigator.pop(context, event);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_isEditing ? 'Termin aktualisiert' : 'Termin erstellt (simuliert)')),
    );
  }

  String _availabilityName(EventAvailability a) {
    switch (a) {
      case EventAvailability.busy: return 'Beschäftigt';
      case EventAvailability.free: return 'Frei';
      case EventAvailability.tentative: return 'Vorzüglich';
      case EventAvailability.away: return 'Abwesend';
    }
  }
}
