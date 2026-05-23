import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  Future<PreferencesData> load() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesData(
      showCompleted: prefs.getBool('settings_show_completed') ?? true,
      lookaheadDays: prefs.getInt('settings_lookahead') ?? 182,
      selectedCalendarIds: (prefs.getStringList('settings_selected_calendars') ?? []).toSet(),
      caldavUrl: prefs.getString('caldav_url') ?? "https://apidata.googleusercontent.com/caldav/v2/",
      caldavUser: prefs.getString('caldav_user') ?? "",
      caldavPassword: prefs.getString('caldav_password') ?? "",
      caldavEnabled: prefs.getBool('caldav_enabled') ?? false,
    );
  }

  Future<void> save(PreferencesData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_show_completed', data.showCompleted);
    await prefs.setInt('settings_lookahead', data.lookaheadDays);
    await prefs.setStringList('settings_selected_calendars', data.selectedCalendarIds.toList());
    await prefs.setString('caldav_url', data.caldavUrl);
    await prefs.setString('caldav_user', data.caldavUser);
    await prefs.setString('caldav_password', data.caldavPassword);
    await prefs.setBool('caldav_enabled', data.caldavEnabled);
  }

  Future<void> saveTasks(List<Map<String, dynamic>> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('saved_tasks', tasks.toString());
  }

  Future<List<Map<String, dynamic>>?> loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final String? tasksJson = prefs.getString('saved_tasks');
    if (tasksJson == null) return null;
    return null; // TODO: parse properly
  }

  Future<void> saveGoogleCredentials(String credentialsJson) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('google_credentials', credentialsJson);
  }

  Future<String?> loadGoogleCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('google_credentials');
  }

  Future<void> clearGoogleCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('google_credentials');
  }
}

class PreferencesData {
  final bool showCompleted;
  final int lookaheadDays;
  final Set<String> selectedCalendarIds;
  final String caldavUrl;
  final String caldavUser;
  final String caldavPassword;
  final bool caldavEnabled;

  PreferencesData({
    required this.showCompleted,
    required this.lookaheadDays,
    required this.selectedCalendarIds,
    required this.caldavUrl,
    required this.caldavUser,
    required this.caldavPassword,
    required this.caldavEnabled,
  });
}
