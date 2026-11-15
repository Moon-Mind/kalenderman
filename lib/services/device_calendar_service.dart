import 'package:device_calendar/device_calendar.dart';
import 'package:material_ui/material_ui.dart';
import '../models/calendar_model.dart';
import '../models/event_model.dart';

class DeviceCalendarService {
  final DeviceCalendarPlugin _plugin = DeviceCalendarPlugin();

  Future<bool> requestPermissions() async {
    var permissions = await _plugin.hasPermissions();
    if (permissions.isSuccess && permissions.data == true) return true;
    permissions = await _plugin.requestPermissions();
    return permissions.isSuccess && permissions.data == true;
  }

  Future<List<CalendarModel>> getCalendars() async {
    final result = await _plugin.retrieveCalendars();
    if (!result.isSuccess || result.data == null) return [];
    return result.data!.map((c) => CalendarModel(
      id: c.id ?? '',
      name: c.name ?? 'Unknown',
      accountName: c.accountName,
      color: c.color != null ? Color(c.color!) : Colors.blue,
      isPrimary: c.isDefault ?? false,
      source: CalendarSource.device,
    )).toList();
  }

  Future<List<EventModel>> getEvents({
    required List<String> calendarIds,
    required DateTime start,
    required DateTime end,
  }) async {
    final List<EventModel> events = [];
    for (final calId in calendarIds) {
      final result = await _plugin.retrieveEvents(
        calId,
        RetrieveEventsParams(startDate: start, endDate: end),
      );
      if (result.isSuccess && result.data != null) {
        for (final e in result.data!) {
          if (e.start == null) continue;
          events.add(EventModel(
            id: e.eventId,
            calendarId: calId,
            title: e.title ?? 'Unbenannt',
            description: e.description,
            location: e.location,
            start: e.start!.toLocal(),
            end: e.end?.toLocal(),
            allDay: e.allDay ?? false,
          ));
        }
      }
    }
    events.sort((a, b) => a.start.compareTo(b.start));
    return _deduplicate(events);
  }

  List<EventModel> _deduplicate(List<EventModel> events) {
    final seen = <String>{};
    final result = <EventModel>[];
    for (final e in events) {
      final key = '${e.title}_${e.calendarId}';
      if (seen.add(key)) result.add(e);
    }
    return result;
  }
}
