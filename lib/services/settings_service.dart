import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/settings_model.dart';
import '../models/event_model.dart' show CalendarViewType;
import '../theme/app_theme.dart';

class SettingsService {
  static const _keyThemeMode = 'theme_mode';
  static const _keyAccentColor = 'accent_color';
  static const _keyLookahead = 'lookahead_days';
  static const _keyDefaultView = 'default_view';
  static const _keyFirstDayOfWeek = 'first_day_of_week';
  static const _keyShowWeekNumbers = 'show_week_numbers';
  static const _keySelectedCalendars = 'selected_calendars';
  static const _keyAccounts = 'accounts';

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      themeMode: ThemeMode.values[prefs.getInt(_keyThemeMode) ?? ThemeMode.system.index],
      accentColor: Color(prefs.getInt(_keyAccentColor) ?? AppTheme.defaultAccent.toARGB32()),
      lookaheadDays: prefs.getInt(_keyLookahead) ?? 90,
      defaultView: _parseView(prefs.getInt(_keyDefaultView) ?? 0),
      firstDayOfWeek: prefs.getInt(_keyFirstDayOfWeek) ?? 1,
      showWeekNumbers: prefs.getBool(_keyShowWeekNumbers) ?? false,
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyThemeMode, settings.themeMode.index);
    await prefs.setInt(_keyAccentColor, settings.accentColor.toARGB32());
    await prefs.setInt(_keyLookahead, settings.lookaheadDays);
    await prefs.setInt(_keyDefaultView, settings.defaultView.index);
    await prefs.setInt(_keyFirstDayOfWeek, settings.firstDayOfWeek);
    await prefs.setBool(_keyShowWeekNumbers, settings.showWeekNumbers);
  }

  Future<void> saveSelectedCalendars(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keySelectedCalendars, ids.toList());
  }

  Future<Set<String>> loadSelectedCalendars() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_keySelectedCalendars) ?? []).toSet();
  }

  Future<void> saveAccounts(String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAccounts, json);
  }

  Future<String?> loadAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAccounts);
  }

  CalendarViewType _parseView(int index) {
    if (index < 0 || index >= CalendarViewType.values.length) return CalendarViewType.agenda;
    return CalendarViewType.values[index];
  }
}
