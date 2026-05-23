import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:home_widget/home_widget.dart';
import 'package:device_calendar/device_calendar.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:convert';
import 'package:googleapis/calendar/v3.dart' as gcal;
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';
import 'package:caldav/caldav.dart' as cd;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  await initializeDateFormatting('de_DE', null);
  Intl.defaultLocale = 'de_DE';
  await dotenv.load(fileName: ".env");
  runApp(const TaskApp());
}

class TaskApp extends StatefulWidget {
  const TaskApp({super.key});

  @override
  State<TaskApp> createState() => _TaskAppState();
}

class _TaskAppState extends State<TaskApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void _updateTheme(ThemeMode mode) {
    setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CalendarTasks',
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.grey,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.grey,
        brightness: Brightness.dark,
      ),
      home: MainDashboard(onThemeChanged: _updateTheme),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('de', 'DE')],
    );
  }
}

class TaskItem {
  String id;
  String title;
  bool isDone;
  DateTime dueDate;

  TaskItem(this.title, {
    String? id,
    this.isDone = false,
    required this.dueDate,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'isDone': isDone,
    'dueDate': dueDate.toIso8601String(),
  };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
    json['title'],
    id: json['id'],
    isDone: json['isDone'],
    dueDate: DateTime.parse(json['dueDate']),
  );
}

class MainDashboard extends StatefulWidget {
  final Function(ThemeMode) onThemeChanged;
  const MainDashboard({super.key, required this.onThemeChanged});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  final DeviceCalendarPlugin _deviceCalendarPlugin = DeviceCalendarPlugin();
  List<Calendar> _calendars = [];
  Set<String> _selectedCalendarIds = {};
  List<Event> _events = [];
  List<TaskItem> _tasks = [];
  bool _isLoading = false;
  bool _showCompleted = true;
  int _lookaheadDays = 182;
  List<Event> _googleCalendarEvents = [];
  List<Event> _caldavEvents = [];
  Map<String, String> _caldavCalendarColors = {};
  String _caldavUrl = "https://apidata.googleusercontent.com/caldav/v2/";
  String _caldavUser = "";
  String _caldavPassword = "";
  bool _caldavEnabled = false;

  AuthClient? _googleAuthClient;
  AccessCredentials? _googleCredentials;
  String? _googleUserEmail;
  final http.Client _baseHttpClient = http.Client();
  DateTime? _lastGoogleSync;
  static const Duration _minSyncInterval = Duration(minutes: 5);

  DateTime _currentMonth = DateTime.now();
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _googleAuthClient?.close();
    _baseHttpClient.close();
    super.dispose();
  }

  Future<void> _loadData() async {
    await _loadSettings();
    await _loadTasks();
    await _fetchLocalEvents();
    await _restoreGoogleSession();
    await _fetchCalDavEvents();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _showCompleted = prefs.getBool('settings_show_completed') ?? true;
      _lookaheadDays = prefs.getInt('settings_lookahead') ?? 182;
      _selectedCalendarIds = (prefs.getStringList('settings_selected_calendars') ?? []).toSet();
      _caldavUrl = prefs.getString('caldav_url') ?? "https://apidata.googleusercontent.com/caldav/v2/";
      _caldavUser = prefs.getString('caldav_user') ?? "";
      _caldavPassword = prefs.getString('caldav_password') ?? "";
      _caldavEnabled = prefs.getBool('caldav_enabled') ?? false;
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_show_completed', _showCompleted);
    await prefs.setInt('settings_lookahead', _lookaheadDays);
    await prefs.setStringList('settings_selected_calendars', _selectedCalendarIds.toList());
    await prefs.setString('caldav_url', _caldavUrl);
    await prefs.setString('caldav_user', _caldavUser);
    await prefs.setString('caldav_password', _caldavPassword);
    await prefs.setBool('caldav_enabled', _caldavEnabled);
    _lastGoogleSync = null;
  }

  Future<void> _loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final String? tasksJson = prefs.getString('saved_tasks');
    if (tasksJson != null) {
      final List<dynamic> decoded = jsonDecode(tasksJson);
      setState(() {
        _tasks = decoded.map((item) => TaskItem.fromJson(item)).toList();
      });
    }
  }

  Future<void> _saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(_tasks.map((t) => t.toJson()).toList());
    await prefs.setString('saved_tasks', encoded);
    _updateWidget();
  }

  Future<void> _restoreGoogleSession() async {
    final prefs = await SharedPreferences.getInstance();
    final String? tokenJson = prefs.getString('google_credentials');
    if (tokenJson == null) return;

    final clientIdStr = dotenv.env['GOOGLE_CLIENT_ID'];
    if (clientIdStr == null || clientIdStr.isEmpty || clientIdStr == 'your_client_id_here') return;

    try {
      final credentials = AccessCredentials.fromJson(jsonDecode(tokenJson));
      final authClient = authenticatedClient(_baseHttpClient, credentials);

      final calendarApi = gcal.CalendarApi(authClient);
      await calendarApi.calendarList.list(maxResults: 1);

      final email = await _tryGetUserEmail(authClient);

      if (mounted) {
        setState(() {
          _googleAuthClient = authClient;
          _googleCredentials = credentials;
          _googleUserEmail = email;
        });
        await _fetchGoogleCalendarEvents();
      }
    } catch (e) {
      debugPrint("Google Session wiederherstellen fehlgeschlagen: $e");
      await _clearGoogleSession();
    }
  }

  Future<String?> _tryGetUserEmail(AuthClient client) async {
    try {
      final response = await client.get(
        Uri.parse('https://www.googleapis.com/oauth2/v2/userinfo'),
      ).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final info = jsonDecode(response.body);
        return info['email'] as String?;
      }
    } catch (e) {
      debugPrint("User info fetch failed: $e");
    }
    return null;
  }

  Future<void> _signInWithGoogle() async {
    final clientIdStr = dotenv.env['GOOGLE_CLIENT_ID'];
    final clientSecretStr = dotenv.env['GOOGLE_CLIENT_SECRET'];

    if (clientIdStr == null || clientIdStr.isEmpty || clientIdStr == 'your_client_id_here') {
      _showError("Bitte GOOGLE_CLIENT_ID und GOOGLE_CLIENT_SECRET in .env konfigurieren.\n\nErstelle OAuth2 'Desktop app' credentials unter:\nhttps://console.cloud.google.com/apis/credentials");
      return;
    }

    final clientId = ClientId(clientIdStr, clientSecretStr ?? '');
    final scopes = [gcal.CalendarApi.calendarScope];

    try {
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => const Center(child: CircularProgressIndicator()),
        );
      }

      final credentials = await obtainAccessCredentialsViaUserConsent(
        clientId,
        scopes,
        _baseHttpClient,
        (url) async {
          final uri = Uri.parse(url);
          debugPrint("OAuth2 URL: $uri");
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        },
        listenPort: 8080,
        customPostAuthPage: '''
          <html><body style="font-family:sans-serif;text-align:center;padding:50px;background:#fff;">
          <h2 style="color:#4285f4;">Anmeldung erfolgreich!</h2>
          <p>Du kannst dieses Fenster schließen.</p>
          <script>setTimeout(() => window.close(), 1500);</script>
          </body></html>
        ''',
      );

      final authClient = authenticatedClient(_baseHttpClient, credentials);
      final savedPrefs = await SharedPreferences.getInstance();
      await savedPrefs.setString('google_credentials', jsonEncode(credentials.toJson()));

      final email = await _tryGetUserEmail(authClient);

      if (mounted) {
        Navigator.of(context).pop();
        setState(() {
          _googleAuthClient = authClient;
          _googleCredentials = credentials;
          _googleUserEmail = email;
          _lastGoogleSync = null;
        });
        await _fetchGoogleCalendarEvents();
      }
    } catch (error) {
      debugPrint("Google Sign-In Fehler: $error");
      final msg = error.toString();
      String friendlyError = "Google Anmeldung fehlgeschlagen";

      if (msg.contains('access_denied') || msg.contains('declined')) {
        friendlyError = "Anmeldung abgebrochen";
      } else if (msg.contains('redirect_uri_mismatch')) {
        friendlyError = "Redirect URI Fehler: Stelle sicher, dass die Credentials als 'Desktop app' erstellt wurden";
      } else if (msg.contains('unauthorized_client')) {
        friendlyError = "OAuth Client nicht konfiguriert: Aktiviere die Google Calendar API im Cloud Console";
      } else if (msg.contains('consent_required') || msg.contains('interaction_required')) {
        friendlyError = "OAuth Consent Screen erforderlich: Konfiguriere den Consent Screen im Cloud Console";
      }

      if (mounted) {
        Navigator.of(context).pop();
        _showError(friendlyError);
      }
    }
  }

  Future<void> _signOutFromGoogle() async {
    await _clearGoogleSession();
    if (mounted) {
      setState(() {
        _googleCalendarEvents = [];
      });
      _updateWidget();
    }
  }

  Future<void> _clearGoogleSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('google_credentials');
    _googleAuthClient?.close();
    setState(() {
      _googleAuthClient = null;
      _googleCredentials = null;
      _googleUserEmail = null;
      _lastGoogleSync = null;
    });
  }

  Future<void> _fetchLocalEvents() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      debugPrint("Lokale Kalender werden auf dieser Plattform nicht unterstützt.");
      return;
    }
    setState(() => _isLoading = true);
    try {
      var permissionsGranted = await _deviceCalendarPlugin.hasPermissions();
      if (permissionsGranted.isSuccess && !permissionsGranted.data!) {
        permissionsGranted = await _deviceCalendarPlugin.requestPermissions();
        if (!permissionsGranted.isSuccess || !permissionsGranted.data!) {
          _showError("Kalender-Berechtigung verweigert");
          return;
        }
      }

      final calendarsResult = await _deviceCalendarPlugin.retrieveCalendars();
      if (calendarsResult.isSuccess && calendarsResult.data != null) {
        final retrievedCalendars = calendarsResult.data!;
        setState(() => _calendars = retrievedCalendars);

        if (_selectedCalendarIds.isEmpty && retrievedCalendars.isNotEmpty) {
          _selectedCalendarIds = retrievedCalendars.map((c) => c.id!).toSet();
          _saveSettings();
        }

        final List<Event> allEvents = [];
        final now = DateTime.now();
        final startOfToday = DateTime(now.year, now.month, now.day);
        final end = startOfToday.add(Duration(days: _lookaheadDays));

        for (var calendar in retrievedCalendars) {
          if (_selectedCalendarIds.contains(calendar.id)) {
            final eventsResult = await _deviceCalendarPlugin.retrieveEvents(
              calendar.id,
              RetrieveEventsParams(startDate: startOfToday, endDate: end),
            );
            if (eventsResult.isSuccess && eventsResult.data != null) {
              allEvents.addAll(eventsResult.data!);
            }
          }
        }
        
        allEvents.sort((a, b) => a.start!.compareTo(b.start!));

        final List<Event> uniqueEvents = [];
        final Set<String> seenEventKeys = {}; 
        for (var event in allEvents) {
          final key = "${event.title}_${event.calendarId}";
          if (!seenEventKeys.contains(key)) {
            uniqueEvents.add(event);
            seenEventKeys.add(key);
          }
        }
        
        setState(() => _events = uniqueEvents);
        _updateWidget();
      }
    } catch (e) {
      debugPrint("Fehler beim Laden: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchGoogleCalendarEvents() async {
    if (_googleAuthClient == null) {
      if (mounted) setState(() => _googleCalendarEvents = []);
      return;
    }

    final now = DateTime.now();
    if (_lastGoogleSync != null && now.difference(_lastGoogleSync!) < _minSyncInterval) {
      debugPrint("Google Calendar Sync übersprungen (zu kürzlich)");
      return;
    }

    try {
      final calendarApi = gcal.CalendarApi(_googleAuthClient!);
      final timeMin = DateTime.utc(now.year, now.month, now.day);
      final timeMax = timeMin.add(Duration(days: _lookaheadDays));

      final calendars = await calendarApi.calendarList.list();
      final calendarList = calendars.items ?? [];

      if (_selectedCalendarIds.isEmpty && calendarList.isNotEmpty) {
        _selectedCalendarIds = calendarList
            .where((c) => c.id != null)
            .map((c) => c.id!)
            .toSet();
        _saveSettings();
      }

      final List<Event> allGoogleEvents = [];

      for (var cal in calendarList) {
        if (cal.id == null || !_selectedCalendarIds.contains(cal.id)) continue;

        final events = await calendarApi.events.list(
          cal.id!,
          timeMin: timeMin,
          timeMax: timeMax,
          singleEvents: true,
          orderBy: 'startTime',
        );

        final items = events.items ?? [];
        for (var gEvent in items) {
          final event = Event(cal.id);
          event.eventId = gEvent.id;
          event.title = gEvent.summary ?? "Unbenannt";

          if (gEvent.start?.dateTime != null) {
            event.start = tz.TZDateTime.from(gEvent.start!.dateTime!, tz.local);
          } else if (gEvent.start?.date != null) {
            event.start = tz.TZDateTime.from(gEvent.start!.date!, tz.local);
          }

          if (gEvent.end?.dateTime != null) {
            event.end = tz.TZDateTime.from(gEvent.end!.dateTime!, tz.local);
          } else if (gEvent.end?.date != null) {
            event.end = tz.TZDateTime.from(gEvent.end!.date!, tz.local);
          }

          event.description = gEvent.description;
          event.location = gEvent.location;
          allGoogleEvents.add(event);
        }
      }

      allGoogleEvents.sort((a, b) => a.start!.compareTo(b.start!));

      if (mounted) {
        setState(() => _googleCalendarEvents = allGoogleEvents);
        _lastGoogleSync = now;
        _updateWidget();
      }
    } catch (e) {
      debugPrint("Google Calendar Fehler: $e");
      if (mounted) {
        _showError("Google Calendar Sync fehlgeschlagen: $e");
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _fetchCalDavEvents() async {
    if (!_caldavEnabled || _caldavUser.isEmpty || _caldavPassword.isEmpty) {
      if (mounted) setState(() { _caldavEvents = []; _caldavCalendarColors = {}; });
      return;
    }

    try {
      final client = await cd.CalDavClient.connect(
        baseUrl: _caldavUrl,
        username: _caldavUser,
        password: _caldavPassword,
      );

      final calendars = await client.getCalendars();
      final List<Event> allCaldavEvents = [];
      final Map<String, String> colors = {};

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final lookaheadLimit = today.add(Duration(days: _lookaheadDays));

      for (var calendar in calendars) {
        if (calendar.color != null) {
          colors[calendar.uid] = calendar.color!;
        }
        final events = await client.getEvents(
          calendar,
          start: today,
          end: lookaheadLimit,
        );

        for (var cdEvent in events) {
          final event = Event(calendar.uid);
          event.title = cdEvent.summary;
          event.start = tz.TZDateTime.from(cdEvent.start, tz.local);
          allCaldavEvents.add(event);
        }
      }

      client.close();

      if (mounted) {
        setState(() {
          _caldavEvents = allCaldavEvents;
          _caldavCalendarColors = colors;
        });
        _updateWidget();
      }
    } catch (e) {
      debugPrint("CalDAV Fehler: $e");
      if (e.toString().contains('401')) {
        _showError("CalDAV Auth Fehler: Bitte verwende ein App-Passwort.");
      }
    }
  }

  Future<void> _refreshAllData() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _fetchLocalEvents(),
      _fetchGoogleCalendarEvents(),
      _fetchCalDavEvents(),
    ]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _manualWidgetRefresh() async {
    _updateWidget();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Widget aktualisiert"),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  void _updateWidget() {
    final List<dynamic> timeline = [..._tasks.where((t) => !t.isDone), ..._events, ..._googleCalendarEvents, ..._caldavEvents];
    timeline.sort((a, b) {
      DateTime dateA = a is Event ? a.start!.toLocal() : (a as TaskItem).dueDate;
      DateTime dateB = b is Event ? b.start!.toLocal() : (b as TaskItem).dueDate;
      return dateA.compareTo(dateB);
    });

    HomeWidget.saveWidgetData<String>('update_time', DateFormat('HH:mm').format(DateTime.now()));

    final List<Map<String, String>> timelineData = [];

    for (var item in timeline) {
      final bool isEvent = item is Event;
      final String title = isEvent ? (item.title ?? "Unbenannt") : (item as TaskItem).title;
      final DateTime start = isEvent ? (item.start?.toLocal() ?? DateTime.now()) : (item as TaskItem).dueDate;

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final eventDay = DateTime(start.year, start.month, start.day);
      final dayDiff = eventDay.difference(today).inDays;

      String daysText;
      Color urgencyColor = isEvent ? Colors.purple : Colors.blue;

      if (item is Event) {
        final calId = item.calendarId;
        final cal = _calendars.firstWhere((c) => c.id == calId, orElse: () => Calendar());
        if (cal.color != null) {
          urgencyColor = Color(cal.color!);
        } else if (_caldavCalendarColors.containsKey(calId)) {
          final hexColor = _caldavCalendarColors[calId]!;
          urgencyColor = Color(int.parse(hexColor.replaceFirst('#', '0xFF')));
        }
      }

      if (dayDiff < 0) {
        daysText = "✓";
        urgencyColor = Colors.grey;
      } else if (dayDiff == 0) {
        daysText = "Heute";
        if (urgencyColor == Colors.purple || urgencyColor == Colors.blue) urgencyColor = Colors.redAccent;
      } else if (dayDiff == 1) {
        daysText = "Morgen";
        if (urgencyColor == Colors.purple || urgencyColor == Colors.blue) urgencyColor = Colors.orangeAccent;
      } else {
        daysText = "$dayDiff";
      }

      String dateText = "${isEvent ? 'Termin' : 'Aufgabe'} • ${DateFormat('EEE, d. MMM', 'de_DE').format(start)}";

      timelineData.add({
        'title': title,
        'days': daysText,
        'date': dateText,
        'color': '#${urgencyColor.toARGB32().toRadixString(16).padLeft(8, '0')}',
      });
    }

    HomeWidget.saveWidgetData<String>('timeline_json', jsonEncode(timelineData));

    HomeWidget.updateWidget(name: 'CalendarWidgetProvider', androidName: 'CalendarWidgetProvider');
  }

  void _addOrEditTask({TaskItem? existingTask}) async {
    String title = existingTask?.title ?? "";
    DateTime selectedDate = existingTask?.dueDate ?? DateTime.now();

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(existingTask == null ? "Neue Aufgabe" : "Aufgabe bearbeiten"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: TextEditingController(text: title)..selection = TextSelection.collapsed(offset: title.length),
                    onChanged: (v) => title = v,
                    autofocus: true,
                    decoration: const InputDecoration(hintText: "Was steht an?"),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.calendar_month, size: 20),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () async {
                          final date = await showDatePicker(
                            context: context,
                            locale: const Locale('de', 'DE'),
                            initialDate: selectedDate,
                            firstDate: DateTime.now().subtract(const Duration(days: 365)),
                            lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                          );
                          if (date != null) {
                            setDialogState(() => selectedDate = date);
                          }
                        },
                        child: Text(DateFormat('EEE, d. MMM', 'de_DE').format(selectedDate)),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Abbrechen")),
                if (existingTask != null)
                  TextButton(
                    onPressed: () {
                      setState(() => _tasks.removeWhere((t) => t.id == existingTask.id));
                      _saveTasks();
                      Navigator.pop(context);
                    },
                    child: const Text("Löschen", style: TextStyle(color: Colors.red)),
                  ),
                TextButton(
                  onPressed: () {
                    if (title.isNotEmpty) {
                      setState(() {
                        if (existingTask != null) {
                          existingTask.title = title;
                          existingTask.dueDate = selectedDate;
                        } else {
                          _tasks.add(TaskItem(title, dueDate: selectedDate));
                        }
                      });
                      _saveTasks();
                      Navigator.pop(context);
                    }
                  },
                  child: Text(existingTask == null ? "Hinzufügen" : "Speichern"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSettingsState) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 16, right: 16, top: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Einstellungen", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    title: const Text("Erledigte Aufgaben anzeigen"),
                    subtitle: const Text("Zeigt auch abgehakte Aufgaben in der Timeline"),
                    value: _showCompleted,
                    onChanged: (v) {
                      setSettingsState(() => _showCompleted = v);
                      setState(() => _showCompleted = v);
                      _saveSettings();
                    },
                  ),
                  ListTile(
                    title: const Text("Vorschau-Zeitraum"),
                    subtitle: Text("Zeige Termine für die nächsten $_lookaheadDays Tage"),
                    trailing: DropdownButton<int>(
                      value: _lookaheadDays,
                      items: const [
                        DropdownMenuItem(value: 30, child: Text("1 Monat")),
                        DropdownMenuItem(value: 90, child: Text("3 Monate")),
                        DropdownMenuItem(value: 182, child: Text("6 Monate")),
                        DropdownMenuItem(value: 365, child: Text("1 Jahr")),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setSettingsState(() => _lookaheadDays = v);
                          setState(() => _lookaheadDays = v);
                          _saveSettings();
                          _fetchLocalEvents();
                        }
                      },
                    ),
                  ),
                  const Divider(),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text("Kalender Auswahl", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  ..._calendars.map((calendar) => CheckboxListTile(
                    title: Text(calendar.name ?? "Unbenannt"),
                    subtitle: Text(calendar.accountName ?? ""),
                    value: _selectedCalendarIds.contains(calendar.id),
                    onChanged: (selected) {
                      setSettingsState(() {
                        if (selected == true) {
                          _selectedCalendarIds.add(calendar.id!);
                        } else {
                          _selectedCalendarIds.remove(calendar.id);
                        }
                      });
                      setState(() {});
                      _saveSettings();
                      _fetchLocalEvents();
                    },
                  )),
                  const Divider(),
                  ExpansionTile(
                    initiallyExpanded: _googleCredentials != null,
                    title: const Text("Google Kalender Sync", style: TextStyle(fontWeight: FontWeight.bold)),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_googleCredentials == null) ...[
                              const Text(
                                "Melde dich mit deinem Google Konto an, um deine Google Kalender zu synchronisieren.",
                                style: TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: () async {
                                    await _signInWithGoogle();
                                    setSettingsState(() {});
                                  },
                                  icon: const Icon(Icons.login),
                                  label: const Text("Mit Google anmelden"),
                                ),
                              ),
                            ] else ...[
                              Row(
                                children: [
                                  const CircleAvatar(
                                    radius: 16,
                                    backgroundColor: Colors.blue,
                                    child: Icon(Icons.account_circle, color: Colors.white),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(_googleUserEmail ?? "Google Konto"),
                                        const Text("Verbunden", style: TextStyle(fontSize: 12, color: Colors.green)),
                                      ],
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () async {
                                      await _signOutFromGoogle();
                                      setSettingsState(() {});
                                    },
                                    icon: const Icon(Icons.logout, size: 16),
                                    label: const Text("Abmelden"),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                "Google Kalender werden automatisch synchronisiert.",
                                style: TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                              if (_lastGoogleSync != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    "Letzte Sync: ${DateFormat('HH:mm', 'de_DE').format(_lastGoogleSync!)}",
                                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  ExpansionTile(
                    title: const Text("CalDAV Sync", style: TextStyle(fontWeight: FontWeight.bold)),
                    children: [
                      SwitchListTile(
                        title: const Text("CalDAV Aktivieren"),
                        value: _caldavEnabled,
                        onChanged: (v) {
                          setSettingsState(() => _caldavEnabled = v);
                          setState(() => _caldavEnabled = v);
                          _saveSettings();
                          if (v) _fetchCalDavEvents();
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            TextField(
                              decoration: const InputDecoration(labelText: "Server URL"),
                              controller: TextEditingController(text: _caldavUrl),
                              onChanged: (v) => _caldavUrl = v,
                            ),
                            TextField(
                              decoration: const InputDecoration(labelText: "E-Mail / Benutzername"),
                              controller: TextEditingController(text: _caldavUser),
                              onChanged: (v) => _caldavUser = v,
                            ),
                            TextField(
                              decoration: const InputDecoration(labelText: "App-Passwort"),
                              obscureText: true,
                              controller: TextEditingController(text: _caldavPassword),
                              onChanged: (v) => _caldavPassword = v,
                            ),
                            const SizedBox(height: 8),
                            ElevatedButton(
                              onPressed: () {
                                _saveSettings();
                                _fetchCalDavEvents();
                              },
                              child: const Text("Synchronisieren"),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text("Erscheinungsbild", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _themeButton(Icons.brightness_auto, "System", ThemeMode.system),
                      _themeButton(Icons.brightness_high, "Hell", ThemeMode.light),
                      _themeButton(Icons.brightness_3, "Dunkel", ThemeMode.dark),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text("Alle Aufgaben löschen?"),
                            content: const Text("Dies kann nicht rückgängig gemacht werden."),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Abbrechen")),
                              TextButton(
                                onPressed: () {
                                  setState(() => _tasks.clear());
                                  _saveTasks();
                                  Navigator.pop(ctx);
                                  Navigator.pop(context);
                                },
                                child: const Text("Löschen", style: TextStyle(color: Colors.red)),
                              ),
                            ],
                          ),
                        );
                      },
                      icon: const Icon(Icons.delete_forever, color: Colors.red),
                      label: const Text("Alle Aufgaben löschen", style: TextStyle(color: Colors.red)),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _themeButton(IconData icon, String label, ThemeMode mode) {
    return Column(
      children: [
        IconButton(
          onPressed: () => widget.onThemeChanged(mode),
          icon: Icon(icon),
          color: Theme.of(context).colorScheme.primary,
        ),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<dynamic> allItems = [
      ..._tasks.where((t) => _showCompleted || !t.isDone),
      ..._events,
      ..._googleCalendarEvents,
      ..._caldavEvents,
    ];

    final List<dynamic> timeline = _selectedDate == null
        ? allItems
        : allItems.where((item) {
            final d = item is Event
                ? item.start?.toLocal()
                : (item as TaskItem).dueDate;
            if (d == null) return false;
            return d.year == _selectedDate!.year &&
                d.month == _selectedDate!.month &&
                d.day == _selectedDate!.day;
          }).toList();

    timeline.sort((a, b) {
      DateTime dateA = a is Event ? a.start!.toLocal() : (a as TaskItem).dueDate;
      DateTime dateB = b is Event ? b.start!.toLocal() : (b as TaskItem).dueDate;
      return dateA.compareTo(dateB);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text("CalendarTasks"),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            onPressed: _refreshAllData,
            icon: const Icon(Icons.refresh),
            tooltip: "Alle Daten aktualisieren",
          ),
          IconButton(
            onPressed: _manualWidgetRefresh,
            icon: const Icon(Icons.widgets_outlined),
            tooltip: "Widget manuell aktualisieren",
          ),
          IconButton(
            onPressed: _showSettings,
            icon: const Icon(Icons.settings),
            tooltip: "Einstellungen",
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshAllData,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildCalendarWidget()),
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _selectedDate != null
                          ? "TERMINE • ${DateFormat('EEE, d. MMM', 'de_DE').format(_selectedDate!)}"
                          : "TIMELINE",
                      style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 13),
                    ),
                    Row(
                      children: [
                        if (_selectedDate != null)
                          Text(
                            "${timeline.length}",
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () => _addOrEditTask(),
                          icon: const Icon(Icons.add_circle, size: 18),
                          label: const Text("Aufgabe", style: TextStyle(fontSize: 13)),
                          style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_isLoading && timeline.isEmpty)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (timeline.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Text(
                    _selectedDate != null ? "Keine Termine an diesem Tag" : "Deine Timeline ist leer",
                    style: TextStyle(color: Colors.grey[500]),
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final item = timeline[i];
                    if (item is Event) {
                      final start = item.start?.toLocal() ?? DateTime.now();
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: _buildEventCard(item, start),
                      );
                    } else {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: _buildTaskCard(item as TaskItem),
                      );
                    }
                  },
                  childCount: timeline.length,
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24, top: 8),
                child: Center(
                  child: TextButton.icon(
                    onPressed: _manualWidgetRefresh,
                    icon: const Icon(Icons.widgets_outlined, size: 16),
                    label: const Text("Widget aktualisieren", style: TextStyle(fontSize: 12)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskCard(TaskItem task) {
    return Dismissible(
      key: Key(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) {
        setState(() => _tasks.removeWhere((t) => t.id == task.id));
        _saveTasks();
      },
      child: GestureDetector(
        onLongPress: () => _addOrEditTask(existingTask: task),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            color: task.isDone
                ? (Theme.of(context).brightness == Brightness.light ? Colors.grey[100] : Colors.grey[900])
                : (Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).brightness == Brightness.light ? Colors.grey[300]! : Colors.grey[800]!),
          ),
          child: CheckboxListTile(
            title: Text(
              task.title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                decoration: task.isDone ? TextDecoration.lineThrough : null,
                color: task.isDone ? Colors.grey : null,
              ),
            ),
            subtitle: Text(
              "Fällig: ${DateFormat('EEE, d. MMM', 'de_DE').format(task.dueDate)}",
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
            secondary: _buildUrgencyBadge(task.dueDate, isDone: task.isDone),
            value: task.isDone,
            onChanged: (v) {
              setState(() => task.isDone = v!);
              _saveTasks();
            },
            controlAffinity: ListTileControlAffinity.trailing,
          ),
        ),
      ),
    );
  }

  Widget _buildEventCard(Event event, DateTime eventDate) {
    Color accentColor = Colors.grey;
    final calId = event.calendarId;
    final cal = _calendars.firstWhere((c) => c.id == calId, orElse: () => Calendar());
    if (cal.color != null) {
      accentColor = Color(cal.color!);
    } else if (_caldavCalendarColors.containsKey(calId)) {
      final hexColor = _caldavCalendarColors[calId]!;
      accentColor = Color(int.parse(hexColor.replaceFirst('#', '0xFF')));
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).brightness == Brightness.light ? Colors.grey[300]! : Colors.grey[800]!),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 40,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          _buildUrgencyBadge(eventDate, isEvent: true, accentColor: accentColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title ?? "Unbenannt",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  "Termin • ${DateFormat('EEE, d. MMM', 'de_DE').format(eventDate)}",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
              ],
            ),
          ),
          Icon(Icons.calendar_today, size: 16, color: accentColor),
        ],
      ),
    );
  }

  Widget _buildCalendarWidget() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstOfMonth = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastOfMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final firstWeekday = firstOfMonth.weekday % 7;
    final daysInMonth = lastOfMonth.day;

    final allEvents = [
      ..._events,
      ..._googleCalendarEvents,
      ..._caldavEvents,
    ];

    final Set<int> eventDays = {};
    for (var e in allEvents) {
      final d = e.start?.toLocal() ?? DateTime.now();
      if (d.year == _currentMonth.year && d.month == _currentMonth.month) {
        eventDays.add(d.day);
      }
    }
    for (var t in _tasks) {
      if (t.dueDate.year == _currentMonth.year && t.dueDate.month == _currentMonth.month) {
        eventDays.add(t.dueDate.day);
      }
    }

    const weekdayHeaders = ["MO", "DI", "MI", "DO", "FR", "SA", "SO"];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.grey[850],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).brightness == Brightness.light ? Colors.grey[300]! : Colors.grey[800]!),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1, 1)),
                ),
                Text(
                  DateFormat('MMMM yyyy', 'de_DE').format(_currentMonth),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(() => _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 1)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.1,
              children: [
                ...weekdayHeaders.map((h) => Center(
                  child: Text(h, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey[500])),
                )),
                ...List.generate(firstWeekday, (_) => const SizedBox()),
                ...List.generate(daysInMonth, (i) {
                  final day = i + 1;
                  final date = DateTime(_currentMonth.year, _currentMonth.month, day);
                  final isToday = date == today;
                  final isSelected = _selectedDate == date;
                  final hasEvent = eventDays.contains(day);

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedDate = _selectedDate == date ? null : date;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Theme.of(context).colorScheme.primaryContainer
                            : isToday
                                ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.15)
                                : null,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "$day",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                              color: isToday
                                  ? Theme.of(context).colorScheme.primary
                                  : isSelected
                                      ? Theme.of(context).colorScheme.onPrimaryContainer
                                      : null,
                            ),
                          ),
                          if (hasEvent)
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsets.only(top: 2),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Theme.of(context).colorScheme.onPrimaryContainer
                                    : Theme.of(context).colorScheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          if (_selectedDate != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: TextButton.icon(
                onPressed: () => setState(() => _selectedDate = null),
                icon: const Icon(Icons.clear, size: 16),
                label: const Text("Alle anzeigen"),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUrgencyBadge(DateTime date, {bool isEvent = false, bool isDone = false, Color? accentColor}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDay = DateTime(date.year, date.month, date.day);
    final daysLeft = targetDay.difference(today).inDays;

    Color urgencyColor;
    if (isDone || daysLeft < 0) {
      urgencyColor = Colors.grey;
    } else if (isEvent && accentColor != null) {
      urgencyColor = accentColor;
    } else if (daysLeft == 0) {
      urgencyColor = Colors.redAccent;
    } else if (daysLeft <= 3) {
      urgencyColor = Colors.orangeAccent;
    } else {
      urgencyColor = isEvent ? Colors.grey : Colors.grey;
    }

    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: urgencyColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            daysLeft < 0
                ? "✓"
                : (daysLeft == 0
                    ? "HEUTE"
                    : (daysLeft == 1 ? "MORGEN" : "$daysLeft")),
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: (daysLeft == 0 || daysLeft == 1) ? 10 : 18,
            ),
          ),
          if (daysLeft > 1)
            const Text(
              "TAGE",
              style: TextStyle(
                  color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
  }
}
