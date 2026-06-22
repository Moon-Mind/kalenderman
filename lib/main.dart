import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:home_widget/home_widget.dart';
import 'package:device_calendar/device_calendar.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'models/task_item.dart';
import 'widgets/event_card.dart';
import 'widgets/task_card.dart';
import 'widgets/calendar_widget.dart';

const _seedColor = Color(0xFF6750A4);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  await initializeDateFormatting('de_DE', null);
  Intl.defaultLocale = 'de_DE';
  HomeWidget.setAppGroupId("CalendarWidgetProvider");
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

  ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(seedColor: _seedColor, brightness: brightness);
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colorScheme.primary;
          return null;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colorScheme.primaryContainer;
          return null;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CalendarTasks',
      themeMode: _themeMode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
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
  bool _isInitializing = true;
  DateTime _currentMonth = DateTime.now();
  DateTime? _selectedDate;

  static final _widgetEventChannel = MethodChannel('com.example.flutter_application_1/widget_event');

  @override
  void initState() {
    super.initState();
    _widgetEventChannel.setMethodCallHandler((call) async {
      if (call.method == "onWidgetEvent" && call.arguments != null) {
        _handleWidgetEvent(Map<String, dynamic>.from(call.arguments as Map));
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadData();
      _checkWidgetEvent();
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final String? tasksJson = prefs.getString('saved_tasks');

    setState(() {
      _showCompleted = prefs.getBool('settings_show_completed') ?? true;
      _lookaheadDays = prefs.getInt('settings_lookahead') ?? 182;
      _selectedCalendarIds = (prefs.getStringList('settings_selected_calendars') ?? []).toSet();
      if (tasksJson != null) {
        _tasks = (jsonDecode(tasksJson) as List<dynamic>).map((item) => TaskItem.fromJson(item)).toList();
      }
    });

    // Sync to HomeWidget for the background worker
    HomeWidget.saveWidgetData<int>('settings_lookahead', _lookaheadDays);
    HomeWidget.saveWidgetData<String>('settings_selected_calendars', jsonEncode(_selectedCalendarIds.toList()));
    if (tasksJson != null) {
      HomeWidget.saveWidgetData<String>('saved_tasks', tasksJson);
    }

    await _fetchLocalEvents();

    _isInitializing = false;
    if (mounted) setState(() {});
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_show_completed', _showCompleted);
    await prefs.setInt('settings_lookahead', _lookaheadDays);
    await prefs.setStringList('settings_selected_calendars', _selectedCalendarIds.toList());
    
    // Also save to HomeWidget for the background worker
    HomeWidget.saveWidgetData<int>('settings_lookahead', _lookaheadDays);
    HomeWidget.saveWidgetData<String>('settings_selected_calendars', jsonEncode(_selectedCalendarIds.toList()));
  }

  Future<void> _saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(_tasks.map((t) => t.toJson()).toList());
    await prefs.setString('saved_tasks', encoded);
    
    // Also save to HomeWidget for the background worker
    HomeWidget.saveWidgetData<String>('saved_tasks', encoded);

    _updateWidget();
  }

  Future<void> _fetchLocalEvents() async {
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

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _refreshAllData() async {
    _isInitializing = false;
    setState(() => _isLoading = true);
    await _fetchLocalEvents();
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

  Future<void> _checkWidgetEvent() async {
    try {
      final data = await _widgetEventChannel.invokeMethod<Map<dynamic, dynamic>>('getPendingWidgetEvent');
      if (data != null && mounted) {
        _handleWidgetEvent(Map<String, dynamic>.from(data));
      }
    } catch (_) {}
  }

  void _handleWidgetEvent(Map<String, dynamic> data) {
    final title = data['title'] as String? ?? '';
    final event = _events.cast<Event?>().firstWhere(
      (e) => e?.title == title,
      orElse: () => null,
    );
    if (event != null && mounted) {
      _showEventDetails(event);
    }
  }

  void _updateWidget() {
    final List<dynamic> timeline = [..._tasks.where((t) => !t.isDone), ..._events];
    timeline.sort((a, b) {
      DateTime dateA = a is Event ? a.start!.toLocal() : (a as TaskItem).dueDate;
      DateTime dateB = b is Event ? b.start!.toLocal() : (b as TaskItem).dueDate;
      return dateA.compareTo(dateB);
    });

    final brightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final isDark = brightness == Brightness.dark;
    final cs = ColorScheme.fromSeed(seedColor: _seedColor, brightness: brightness);
    HomeWidget.saveWidgetData<bool>('is_dark_mode', isDark);
    HomeWidget.saveWidgetData<String>('primary_color', '#${cs.primary.toARGB32().toRadixString(16).padLeft(8, '0')}');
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

      final bool hasTime = start.hour != 0 || start.minute != 0;
      final String timeStr = hasTime ? DateFormat('HH:mm', 'de_DE').format(start) : '';
      String dateText;
      if (_isInCurrentWeek(start) && dayDiff > 1) {
        dateText = "${isEvent ? 'Termin' : 'Aufgabe'} • ${DateFormat('E', 'de_DE').format(start)}";
      } else {
        dateText = "${isEvent ? 'Termin' : 'Aufgabe'} • ${DateFormat('EEE, d. MMM', 'de_DE').format(start)}";
      }
      final String ort = item is Event ? (item.location ?? '') : '';

      timelineData.add({
        'title': title,
        'days': daysText,
        'date': dateText,
        'color': '#${urgencyColor.toARGB32().toRadixString(16).padLeft(8, '0')}',
        'time': timeStr,
        'ort': ort,
      });
    }

    HomeWidget.saveWidgetData<String>('timeline_json', jsonEncode(timelineData));
    if (timeline.isNotEmpty) {
      final first = timeline.first;
      HomeWidget.saveWidgetData<String>('widget_tap_title', first is Event ? (first.title ?? "Unbenannt") : (first as TaskItem).title);
    }
    HomeWidget.updateWidget(name: 'CalendarWidgetProvider', androidName: 'CalendarWidgetProvider');
  }

  Future<void> _showTaskDialog({TaskItem? existingTask}) async {
    final bool isEditing = existingTask != null;
    String title = existingTask?.title ?? '';
    DateTime selectedDate = existingTask?.dueDate ?? DateTime.now();
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(selectedDate);

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isEditing ? "Aufgabe bearbeiten" : "Neue Aufgabe"),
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
                            setDialogState(() {
                              selectedDate = DateTime(
                                date.year, date.month, date.day,
                                selectedTime.hour, selectedTime.minute,
                              );
                            });
                          }
                        },
                        child: Text(DateFormat('EEE, d. MMM', 'de_DE').format(selectedDate)),
                      ),
                      const SizedBox(width: 12),
                      const Icon(Icons.access_time, size: 20),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () async {
                          final time = await showTimePicker(
                            context: context,
                            initialTime: selectedTime,
                          );
                          if (time != null) {
                            setDialogState(() {
                              selectedTime = time;
                              selectedDate = DateTime(
                                selectedDate.year, selectedDate.month, selectedDate.day,
                                time.hour, time.minute,
                              );
                            });
                          }
                        },
                        child: Text(selectedTime.format(context)),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Abbrechen")),
                if (isEditing)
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
                        if (isEditing) {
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
                  child: Text(isEditing ? "Speichern" : "Hinzufügen"),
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
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showTaskDialog(),
        tooltip: "Neue Aufgabe",
        child: const Icon(Icons.add),
      ),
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
                            onEdit: () => _showTaskDialog(existingTask: item),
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

  bool _isInCurrentWeek(DateTime date) {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    final target = DateTime(date.year, date.month, date.day);
    return !target.isBefore(monday) && !target.isAfter(sunday);
  }

  Color _getEventAccentColor(Event event) {
    Color accentColor = Colors.grey;
    final calId = event.calendarId;
    final cal = _calendars.firstWhere((c) => c.id == calId, orElse: () => Calendar());
    if (cal.color != null) {
      accentColor = Color(cal.color!);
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
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[500], fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 14), maxLines: 5, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }
}
