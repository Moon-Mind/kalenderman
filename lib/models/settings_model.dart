import 'package:material_ui/material_ui.dart';
import '../models/event_model.dart' show CalendarViewType;

class AppSettings {
  final ThemeMode themeMode;
  final Color accentColor;
  final int lookaheadDays;
  final CalendarViewType defaultView;
  final int firstDayOfWeek;
  final bool showWeekNumbers;
  final bool showDeclinedEvents;
  final bool weekStartsOnMonday;
  final String locale;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.accentColor = const Color(0xFF00897B),
    this.lookaheadDays = 90,
    this.defaultView = CalendarViewType.agenda,
    this.firstDayOfWeek = 1,
    this.showWeekNumbers = false,
    this.showDeclinedEvents = false,
    this.weekStartsOnMonday = true,
    this.locale = 'de_DE',
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    Color? accentColor,
    int? lookaheadDays,
    CalendarViewType? defaultView,
    int? firstDayOfWeek,
    bool? showWeekNumbers,
    bool? showDeclinedEvents,
    bool? weekStartsOnMonday,
    String? locale,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      accentColor: accentColor ?? this.accentColor,
      lookaheadDays: lookaheadDays ?? this.lookaheadDays,
      defaultView: defaultView ?? this.defaultView,
      firstDayOfWeek: firstDayOfWeek ?? this.firstDayOfWeek,
      showWeekNumbers: showWeekNumbers ?? this.showWeekNumbers,
      showDeclinedEvents: showDeclinedEvents ?? this.showDeclinedEvents,
      weekStartsOnMonday: weekStartsOnMonday ?? this.weekStartsOnMonday,
      locale: locale ?? this.locale,
    );
  }
}
