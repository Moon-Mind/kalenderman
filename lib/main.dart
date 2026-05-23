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
import 'models/task_item.dart';
import 'widgets/event_card.dart';
import 'widgets/task_card.dart';
import 'widgets/calendar_widget.dart';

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
  List<gcal.CalendarListEntry> _googleCalendarList = [];
  String? _selectedGoogleCalendarId;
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

  bool _isInitializing = true;
  DateTime _currentMonth = DateTime.now();
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    _googleAuthClient?.close();
    _baseHttpClient.close();
    super.dispose();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final String? tasksJson = prefs.getString('saved_tasks');

    setState(() {
      _showCompleted = prefs.getBool('settings_show_completed') ?? true;
      _lookaheadDays = prefs.getInt('settings_lookahead') ?? 182;
      _selectedCalendarIds = (prefs.getStringList('settings_selected_calendars') ?? []).toSet();
      _caldavUrl = prefs.getString('caldav_url') ?? "https://apidata.googleusercontent.com/caldav/v2/";
      _caldavUser = prefs.getString('caldav_user') ?? "";
      _caldavPassword = prefs.getString('caldav_password') ?? "";
      _caldavEnabled = prefs.getBool('caldav_enabled') ?? false;
      if (tasksJson != null) {
        _tasks = (jsonDecode(tasksJson) as List<dynamic>).map((item) => TaskItem.fromJson(item)).toList();
      }
    });

    await Future.wait([
      _fetchLocalEvents(),
      _restoreGoogleSession(),
      _fetchCalDavEvents(),
    ]);

    _isInitializing = false;
    if (mounted) setState(() {});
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
    if (!_isInitializing) setState(() => _isLoading = true);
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
      if (!_isInitializing) setState(() => _isLoading = false);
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

      if (mounted) {
        setState(() {
          _googleCalendarList = calendarList;
          if (_selectedGoogleCalendarId == null && calendarList.isNotEmpty) {
            _selectedGoogleCalendarId = calendarList.first.id;
          }
        });
      }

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
    _isInitializing = false;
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

  void _editTask(TaskItem existingTask) async {
    String title = existingTask.title;
    DateTime selectedDate = existingTask.dueDate;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Aufgabe bearbeiten"),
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
                        existingTask.title = title;
                        existingTask.dueDate = selectedDate;
                      });
                      _saveTasks();
                      Navigator.pop(context);
                    }
                  },
                  child: const Text("Speichern"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _createGoogleCalendarEvent({
    required String title,
    required DateTime startTime,
    required DateTime endTime,
    required bool isAllDay,
    required String calendarId,
    String? description,
  }) async {
    if (_googleAuthClient == null) return;
    try {
      final calendarApi = gcal.CalendarApi(_googleAuthClient!);
      final gEvent = gcal.Event();
      gEvent.summary = title;
      gEvent.description = description ?? '';

      if (isAllDay) {
        gEvent.start = gcal.EventDateTime()..date = DateUtils.dateOnly(startTime);
        gEvent.end = gcal.EventDateTime()..date = DateUtils.dateOnly(endTime.add(const Duration(days: 1)));
      } else {
        gEvent.start = gcal.EventDateTime()
          ..dateTime = startTime
          ..timeZone = tz.local.name;
        gEvent.end = gcal.EventDateTime()
          ..dateTime = endTime
          ..timeZone = tz.local.name;
      }

      await calendarApi.events.insert(gEvent, calendarId);
      _lastGoogleSync = null;
      await _fetchGoogleCalendarEvents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Termin erstellt")),
        );
      }
    } catch (e) {
      debugPrint("Google Calendar create error: $e");
      if (mounted) {
        _showError("Termin konnte nicht erstellt werden: $e");
      }
    }
  }

  Future<void> _addOrEditEvent() async {
    if (_googleAuthClient == null) {
      _showError("Bitte zuerst mit Google Kalender verbinden (Einstellungen)");
      return;
    }

    if (_googleCalendarList.isEmpty && _googleAuthClient != null) {
      try {
        final calendarApi = gcal.CalendarApi(_googleAuthClient!);
        final calendars = await calendarApi.calendarList.list();
        if (mounted) {
          setState(() {
            _googleCalendarList = calendars.items ?? [];
            if (_googleCalendarList.isNotEmpty) {
              _selectedGoogleCalendarId ??= _googleCalendarList.first.id;
            }
          });
        }
      } catch (_) {}
    }

    String title = "";
    String description = "";
    DateTime startDate = DateTime.now();
    TimeOfDay startTime = TimeOfDay.fromDateTime(DateTime.now().add(const Duration(hours: 1)));
    TimeOfDay endTime = TimeOfDay.fromDateTime(DateTime.now().add(const Duration(hours: 2)));
    bool isAllDay = false;
    String? selectedCalId = _selectedGoogleCalendarId ?? (_googleCalendarList.isNotEmpty ? _googleCalendarList.first.id : null);

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Neuen Termin erstellen"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: TextEditingController(text: title)..selection = TextSelection.collapsed(offset: title.length),
                      onChanged: (v) => title = v,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: "Titel",
                        hintText: "Was steht an?",
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: TextEditingController(text: description),
                      onChanged: (v) => description = v,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: "Beschreibung",
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_googleCalendarList.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        initialValue: selectedCalId,
                        decoration: const InputDecoration(
                          labelText: "Kalender",
                          border: OutlineInputBorder(),
                        ),
                        items: _googleCalendarList
                            .where((c) => c.id != null)
                            .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(c.summaryOverride ?? c.summary ?? "Unbenannt", overflow: TextOverflow.ellipsis),
                            ))
                            .toList(),
                        onChanged: (v) => setDialogState(() => selectedCalId = v),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        const Icon(Icons.calendar_month, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextButton(
                            onPressed: () async {
                              final date = await showDatePicker(
                                context: context,
                                locale: const Locale('de', 'DE'),
                                initialDate: startDate,
                                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                                lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                              );
                              if (date != null) {
                                setDialogState(() => startDate = date);
                              }
                            },
                            child: Text(DateFormat('EEE, d. MMM', 'de_DE').format(startDate)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (!isAllDay) ...[
                      Row(
                        children: [
                          const Icon(Icons.access_time, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextButton(
                              onPressed: () async {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: startTime,
                                );
                                if (time != null) {
                                  setDialogState(() => startTime = time);
                                }
                              },
                              child: Text(startTime.format(context)),
                            ),
                          ),
                          const Text("bis"),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextButton(
                              onPressed: () async {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: endTime,
                                );
                                if (time != null) {
                                  setDialogState(() => endTime = time);
                                }
                              },
                              child: Text(endTime.format(context)),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: const Text("Ganztägig"),
                      value: isAllDay,
                      onChanged: (v) => setDialogState(() => isAllDay = v),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Abbrechen")),
                TextButton(
                  onPressed: () {
                    if (title.isNotEmpty && selectedCalId != null) {
                      final startDt2 = DateTime(startDate.year, startDate.month, startDate.day, startTime.hour, startTime.minute);
                      final endDt2 = DateTime(startDate.year, startDate.month, startDate.day, endTime.hour, endTime.minute);
                      Navigator.pop(context);
                      _createGoogleCalendarEvent(
                        title: title,
                        description: description,
                        startTime: startDt2,
                        endTime: isAllDay ? startDt2 : endDt2,
                        isAllDay: isAllDay,
                        calendarId: selectedCalId!,
                      );
                    }
                  },
                  child: const Text("Erstellen"),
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
            SliverToBoxAdapter(child: RepaintBoundary(child: CalendarWidget(
              currentMonth: _currentMonth,
              selectedDate: _selectedDate,
              events: _events,
              googleEvents: _googleCalendarEvents,
              caldavEvents: _caldavEvents,
              tasks: _tasks,
              onMonthChanged: (m) => setState(() => _currentMonth = m),
              onDateSelected: (d) => setState(() => _selectedDate = d),
            ))),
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
                          onPressed: _addOrEditEvent,
                          icon: const Icon(Icons.add_circle, size: 18),
                          label: const Text("Termin", style: TextStyle(fontSize: 13)),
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
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final item = timeline[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: item is Event
                        ? EventCard(
                            event: item,
                            eventDate: item.start?.toLocal() ?? DateTime.now(),
                            accentColor: _getEventAccentColor(item),
                            onTap: () => _showEventDetails(item),
                          )
                        : TaskCard(
                            task: item as TaskItem,
                            onToggleDone: (v) {
                              setState(() => item.isDone = v!);
                              _saveTasks();
                            },
                            onDelete: () {
                              setState(() => _tasks.removeWhere((t) => t.id == item.id));
                              _saveTasks();
                            },
                            onEdit: () => _editTask(item),
                          ),
                    );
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

  Color _getEventAccentColor(Event event) {
    Color accentColor = Colors.grey;
    final calId = event.calendarId;
    final cal = _calendars.firstWhere((c) => c.id == calId, orElse: () => Calendar());
    if (cal.color != null) {
      accentColor = Color(cal.color!);
    } else if (_caldavCalendarColors.containsKey(calId)) {
      final hexColor = _caldavCalendarColors[calId]!;
      accentColor = Color(int.parse(hexColor.replaceFirst('#', '0xFF')));
    }
    return accentColor;
  }

  void _showEventDetails(Event event) {
    final start = event.start?.toLocal();
    final end = event.end?.toLocal();
    final cal = _calendars.firstWhere((c) => c.id == event.calendarId, orElse: () => Calendar());

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 4, height: 32, decoration: BoxDecoration(color: _getEventAccentColor(event), borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(event.title ?? "Unbenannt", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                ],
              ),
              const SizedBox(height: 16),
              if (event.description != null && event.description!.isNotEmpty) ...[
                _detailRow(Icons.description, "Beschreibung", event.description!),
                const SizedBox(height: 12),
              ],
              if (event.location != null && event.location!.isNotEmpty) ...[
                _detailRow(Icons.location_on, "Ort", event.location!),
                const SizedBox(height: 12),
              ],
              _detailRow(Icons.calendar_month, "Datum", DateFormat('EEEE, d. MMMM yyyy', 'de_DE').format(start ?? DateTime.now())),
              const SizedBox(height: 12),
              _detailRow(Icons.access_time, "Zeit", start != null && end != null
                  ? "${DateFormat('HH:mm', 'de_DE').format(start)} – ${DateFormat('HH:mm', 'de_DE').format(end)}"
                  : "Ganztägig"),
              const SizedBox(height: 12),
              _detailRow(Icons.folder, "Kalender", cal.name ?? "Unbekannt"),
              if (event.eventId != null) ...[
                const SizedBox(height: 12),
                _detailRow(Icons.tag, "ID", event.eventId!),
              ],
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.grey[600]),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[500], fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 14)),
          ],
        ),
      ],
    );
  }
}
