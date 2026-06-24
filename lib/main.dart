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
import 'widgets/event_card.dart';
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
  bool _isLoading = false;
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

    setState(() {
      _lookaheadDays = prefs.getInt('settings_lookahead') ?? 182;
      _selectedCalendarIds = (prefs.getStringList('settings_selected_calendars') ?? []).toSet();
    });

    HomeWidget.saveWidgetData<int>('settings_lookahead', _lookaheadDays);
    HomeWidget.saveWidgetData<String>('settings_selected_calendars', jsonEncode(_selectedCalendarIds.toList()));

    await _fetchLocalEvents();

    _isInitializing = false;
    if (mounted) setState(() {});
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('settings_lookahead', _lookaheadDays);
    await prefs.setStringList('settings_selected_calendars', _selectedCalendarIds.toList());
    
    HomeWidget.saveWidgetData<int>('settings_lookahead', _lookaheadDays);
    HomeWidget.saveWidgetData<String>('settings_selected_calendars', jsonEncode(_selectedCalendarIds.toList()));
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

        final validCalendars = retrievedCalendars.where((c) => c.id != null).toList();
        if (validCalendars.isEmpty) {
          _showError("Keine Kalender mit gültiger ID gefunden (${retrievedCalendars.length} insgesamt)");
          return;
        }

        if (_selectedCalendarIds.isEmpty && validCalendars.isNotEmpty) {
          _selectedCalendarIds = validCalendars.map((c) => c.id!).toSet();
          _saveSettings();
        }

        final List<Event> allEvents = [];
        final now = DateTime.now();
        final startOfToday = DateTime(now.year, now.month, now.day);
        final end = startOfToday.add(Duration(days: _lookaheadDays));

        for (var calendar in validCalendars) {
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
        
        if (allEvents.isNotEmpty) {
          allEvents.sort((a, b) => a.start!.compareTo(b.start!));
        }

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
      } else {
        final errMsg = calendarsResult.errors.isNotEmpty
            ? calendarsResult.errors.first.errorMessage
            : "Unbekannter Fehler beim Abrufen der Kalender";
        _showError("Kalender konnten nicht geladen werden: $errMsg");
      }
    } catch (e) {
      _showError("Fehler beim Laden der Kalenderdaten: $e");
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
    final List<Event> timeline = [..._events];
    timeline.sort((a, b) => a.start!.compareTo(b.start!));

    final brightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final isDark = brightness == Brightness.dark;
    final cs = ColorScheme.fromSeed(seedColor: _seedColor, brightness: brightness);
    HomeWidget.saveWidgetData<bool>('is_dark_mode', isDark);
    HomeWidget.saveWidgetData<String>('primary_color', '#${cs.primary.toARGB32().toRadixString(16).padLeft(8, '0')}');
    HomeWidget.saveWidgetData<String>('update_time', DateFormat('HH:mm').format(DateTime.now()));

    final List<Map<String, String>> timelineData = [];

    for (var item in timeline) {
      final String title = item.title ?? "Unbenannt";
      final DateTime start = item.start?.toLocal() ?? DateTime.now();

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final eventDay = DateTime(start.year, start.month, start.day);
      final dayDiff = eventDay.difference(today).inDays;

      String daysText;
      Color urgencyColor = Colors.purple;

      final calId = item.calendarId;
      final cal = _calendars.firstWhere((c) => c.id == calId, orElse: () => Calendar());
      if (cal.color != null) {
        urgencyColor = Color(cal.color!);
      }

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

      final isAllDay = item.allDay ?? false;
      final timeStr = isAllDay ? 'Ganztägig' : DateFormat('HH:mm', 'de_DE').format(start);

      String dateText;
      if (_isInCurrentWeek(start) && dayDiff > 1) {
        dateText = "Termin • ${DateFormat('E', 'de_DE').format(start)} $timeStr";
      } else {
        dateText = "Termin • ${DateFormat('EEE, d. MMM', 'de_DE').format(start)} $timeStr";
      }
      final String ort = item.location ?? '';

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
      HomeWidget.saveWidgetData<String>('widget_tap_title', first.title ?? "Unbenannt");
    }
    HomeWidget.updateWidget(name: 'CalendarWidgetProvider', androidName: 'CalendarWidgetProvider');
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
                  Text("${_calendars.length} Kalender gefunden", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                  const SizedBox(height: 4),
                  ..._calendars.map((calendar) => CheckboxListTile(
                    title: Text(calendar.name ?? "Unbenannt", style: TextStyle(color: calendar.name == null ? Colors.orange : null)),
                    subtitle: Text("${calendar.accountName ?? ""}  •  ID: ${calendar.id ?? "null"}"),
                    value: calendar.id != null && _selectedCalendarIds.contains(calendar.id),
                    onChanged: calendar.id == null
                        ? null
                        : (selected) {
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
    final List<Event> timeline = _selectedDate == null
        ? _events
        : _events.where((item) {
            final d = item.start?.toLocal();
            if (d == null) return false;
            return d.year == _selectedDate!.year &&
                d.month == _selectedDate!.month &&
                d.day == _selectedDate!.day;
          }).toList();

    timeline.sort((a, b) => a.start!.compareTo(b.start!));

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
                      child: EventCard(
                        event: item,
                        eventDate: item.start?.toLocal() ?? DateTime.now(),
                        accentColor: _getEventAccentColor(item),
                        onTap: () => _showEventDetails(item),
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
