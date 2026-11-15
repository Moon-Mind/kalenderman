import 'package:material_ui/material_ui.dart';

class EventModel {
  final String? id;
  final String calendarId;
  final String title;
  final String? description;
  final String? location;
  final DateTime start;
  final DateTime? end;
  final bool allDay;
  final Color calendarColor;
  final String? calendarName;
  final String? url;
  final List<String> tags;
  final EventAvailability availability;
  final List<Reminder> reminders;
  final RecurrenceRule? recurrenceRule;
  final String? rruleString;

  const EventModel({
    this.id,
    required this.calendarId,
    required this.title,
    this.description,
    this.location,
    required this.start,
    this.end,
    this.allDay = false,
    this.calendarColor = Colors.blue,
    this.calendarName,
    this.url,
    this.tags = const [],
    this.availability = EventAvailability.busy,
    this.reminders = const [],
    this.recurrenceRule,
    this.rruleString,
  });

  EventModel copyWith({
    String? id,
    String? calendarId,
    String? title,
    String? description,
    String? location,
    DateTime? start,
    DateTime? end,
    bool? allDay,
    Color? calendarColor,
    String? calendarName,
    String? url,
    List<String>? tags,
    EventAvailability? availability,
    List<Reminder>? reminders,
    RecurrenceRule? recurrenceRule,
    String? rruleString,
  }) {
    return EventModel(
      id: id ?? this.id,
      calendarId: calendarId ?? this.calendarId,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      start: start ?? this.start,
      end: end ?? this.end,
      allDay: allDay ?? this.allDay,
      calendarColor: calendarColor ?? this.calendarColor,
      calendarName: calendarName ?? this.calendarName,
      url: url ?? this.url,
      tags: tags ?? this.tags,
      availability: availability ?? this.availability,
      reminders: reminders ?? this.reminders,
      recurrenceRule: recurrenceRule ?? this.recurrenceRule,
      rruleString: rruleString ?? this.rruleString,
    );
  }

  DateTime get effectiveEnd => end ?? start.add(const Duration(hours: 1));

  Duration get duration => effectiveEnd.difference(start);

  bool get isPast => start.isBefore(DateTime.now()) && (end ?? start).isBefore(DateTime.now());

  int get daysUntil {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final eventDay = DateTime(start.year, start.month, start.day);
    return eventDay.difference(today).inDays;
  }
}

enum EventAvailability {
  busy,
  free,
  tentative,
  away,
}

class Reminder {
  final int minutesBefore;
  final ReminderMethod method;

  const Reminder({
    required this.minutesBefore,
    this.method = ReminderMethod.defaultAlert,
  });
}

enum ReminderMethod {
  defaultAlert,
  email,
  sms,
}

class RecurrenceRule {
  final RecurrenceFrequency frequency;
  final int interval;
  final DateTime? until;
  final int? count;
  final List<int>? byDay;
  final List<int>? byMonthDay;
  final List<int>? byMonth;

  const RecurrenceRule({
    required this.frequency,
    this.interval = 1,
    this.until,
    this.count,
    this.byDay,
    this.byMonthDay,
    this.byMonth,
  });
}

enum RecurrenceFrequency {
  daily,
  weekly,
  monthly,
  yearly,
}

enum CalendarViewType {
  agenda,
  day,
  threeDay,
  week,
  month,
  fullMonth,
  year,
}
