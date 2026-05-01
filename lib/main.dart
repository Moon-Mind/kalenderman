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
import 'package:caldav/caldav.dart' as cd;
import 'package:icalendar_parser/icalendar_parser.dart';
import 'package:http/http.dart' as http;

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
        colorSchemeSeed: Colors.blue,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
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
  String _caldavUrl = "https://apidata.googleusercontent.com/caldav/v2/";
  String _caldavUser = "";
  String _caldavPassword = "";
  bool _caldavEnabled = false;
  List<Event> _caldavEvents = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await _loadSettings();
    await _loadTasks();
    await _fetchLocalEvents();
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

  Future<void> _fetchLocalEvents() async {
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

  Future<void> _fetchCalDavEvents() async {
    if (!_caldavEnabled || _caldavUser.isEmpty || _caldavPassword.isEmpty) {
      if (mounted) setState(() => _caldavEvents = []);
      return;
    }

    try {
      final client = cd.CalDavClient(
        baseUrl: _caldavUrl,
        username: _caldavUser,
        password: _caldavPassword,
      );

      final calendars = await client.getCalendars();
      final List<Event> allCaldavEvents = [];
      
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final lookaheadLimit = today.add(Duration(days: _lookaheadDays));

      for (var calendar in calendars) {
        final objects = await client.getObjects(calendar.path);
        for (var obj in objects) {
          if (obj.data == null) continue;
          
          final ical = ICalendar.fromString(obj.data!);
          for (var item in ical.data) {
            if (item['type'] == 'VEVENT') {
              final title = item['summary'] ?? "Unbenannt (CalDAV)";
              final dynamic dtstartRaw = item['dtstart'];
              
              DateTime? start;
              if (dtstartRaw is ICalendarDateTime) {
                start = dtstartRaw.toDateTime();
              } else if (dtstartRaw is String) {
                 start = DateTime.tryParse(dtstartRaw);
              }

              if (start != null) {
                if (start.isAfter(today.subtract(const Duration(days: 1))) && start.isBefore(lookaheadLimit)) {
                  final event = Event(calendar.id);
                  event.title = title;
                  event.start = tz.TZDateTime.from(start, tz.local);
                  allCaldavEvents.add(event);
                }
              }
            }
          }
        }
      }
      
      if (mounted) {
        setState(() => _caldavEvents = allCaldavEvents);
        _updateWidget();
      }
    } catch (e) {
      debugPrint("CalDAV Fehler: $e");
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _updateWidget() {
    final List<dynamic> timeline = [..._tasks.where((t) => !t.isDone), ..._events, ..._caldavEvents];
    timeline.sort((a, b) {
      DateTime dateA = a is Event ? a.start!.toLocal() : (a as TaskItem).dueDate;
      DateTime dateB = b is Event ? b.start!.toLocal() : (b as TaskItem).dueDate;
      return dateA.compareTo(dateB);
    });

    HomeWidget.saveWidgetData<String>('update_time', DateFormat('HH:mm').format(DateTime.now()));

    for (int i = 0; i < 8; i++) {
      if (i < timeline.length) {
        final item = timeline[i];
        final bool isEvent = item is Event;
        final String title = isEvent ? (item.title ?? "Unbenannt") : (item as TaskItem).title;
        final DateTime start = isEvent ? (item.start?.toLocal() ?? DateTime.now()) : (item as TaskItem).dueDate;
        
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final eventDay = DateTime(start.year, start.month, start.day);
        final dayDiff = eventDay.difference(today).inDays;
        
        String daysText;
        Color urgencyColor = isEvent ? Colors.purple : Colors.blue;
        
        if (dayDiff < 0) {
          daysText = "✓";
          urgencyColor = Colors.grey;
        } else if (dayDiff == 0) {
          daysText = "Heute";
          urgencyColor = Colors.redAccent;
        } else if (dayDiff == 1) {
          daysText = "Morgen";
          urgencyColor = Colors.orangeAccent;
        } else {
          daysText = "$dayDiff";
        }

        String dateText = "${isEvent ? 'Termin' : 'Aufgabe'} • ${DateFormat('EEE, d. MMM', 'de_DE').format(start)}";

        HomeWidget.saveWidgetData<String>('days_$i', daysText);
        HomeWidget.saveWidgetData<String>('title_$i', title);
        HomeWidget.saveWidgetData<String>('date_$i', dateText);
        HomeWidget.saveWidgetData<String>('color_$i', '#${urgencyColor.value.toRadixString(16).padLeft(8, '0')}');
      } else {
        HomeWidget.saveWidgetData<String>('title_$i', null);
      }
    }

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
            return Padding(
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
                    title: const Text("Google CalDAV Sync (Erweitert)", style: TextStyle(fontWeight: FontWeight.bold)),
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
    final List<dynamic> timeline = [
      ..._tasks.where((t) => _showCompleted || !t.isDone),
      ..._events,
      ..._caldavEvents
    ];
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
          IconButton(onPressed: () { _fetchLocalEvents(); _fetchCalDavEvents(); }, icon: const Icon(Icons.refresh), tooltip: "Aktualisieren"),
          IconButton(onPressed: _showSettings, icon: const Icon(Icons.settings), tooltip: "Einstellungen"),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).brightness == Brightness.light ? Colors.grey[100] : Colors.grey[900],
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("TIMELINE", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                ElevatedButton.icon(
                  onPressed: () => _addOrEditTask(),
                  icon: const Icon(Icons.add_circle, size: 20),
                  label: const Text("Neue Aufgabe"),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async { await _fetchLocalEvents(); await _fetchCalDavEvents(); },
              child: _isLoading && timeline.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : timeline.isEmpty
                      ? ListView(
                          children: [
                            SizedBox(height: MediaQuery.of(context).size.height * 0.3),
                            const Center(child: Text("Deine Timeline ist leer", style: TextStyle(color: Colors.grey))),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: timeline.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final item = timeline[i];
                            if (item is Event) {
                              final start = item.start?.toLocal() ?? DateTime.now();
                              return _buildEventCard(item.title ?? "Unbenannt", start);
                            } else {
                              return _buildTaskCard(item as TaskItem);
                            }
                          },
                        ),
            ),
          ),
        ],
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
                ? (Theme.of(context).brightness == Brightness.light ? Colors.grey[200] : Colors.grey[800])
                : Colors.blue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: task.isDone ? Colors.grey.withValues(alpha: 0.3) : Colors.blue.withValues(alpha: 0.3)),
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

  Widget _buildEventCard(String title, DateTime eventDate) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.purple.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.purple.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          _buildUrgencyBadge(eventDate, isEvent: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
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
          const Icon(Icons.calendar_today, size: 16, color: Colors.purple),
        ],
      ),
    );
  }

  Widget _buildUrgencyBadge(DateTime date, {bool isEvent = false, bool isDone = false}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDay = DateTime(date.year, date.month, date.day);
    final daysLeft = targetDay.difference(today).inDays;

    Color urgencyColor = isEvent ? Colors.purple : Colors.blue;
    if (isDone) {
      urgencyColor = Colors.grey;
    } else if (daysLeft < 0) {
      urgencyColor = Colors.grey;
    } else if (daysLeft == 0) {
      urgencyColor = Colors.redAccent;
    } else if (daysLeft <= 3) {
      urgencyColor = Colors.orangeAccent;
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
