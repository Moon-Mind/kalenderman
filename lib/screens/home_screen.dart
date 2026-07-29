import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:collection/collection.dart';
import '../models/event_model.dart' show CalendarViewType, EventModel;
import '../providers/calendar_provider.dart';
import '../providers/settings_provider.dart';
import 'agenda_view.dart';
import 'day_view.dart';
import 'week_view.dart';
import 'month_view.dart';
import 'year_view.dart';
import 'event_form_screen.dart';
import 'settings_screen.dart';
import 'account_settings_screen.dart';
import '../widgets/event_quick_view_sheet.dart';

class HomeScreen extends StatefulWidget {
  final Function(ThemeMode) onThemeChanged;
  const HomeScreen({super.key, required this.onThemeChanged});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SettingsProvider>().load().then((_) {
        if (!mounted) return;
        final settings = context.read<SettingsProvider>();
        context.read<CalendarProvider>().setCurrentView(settings.defaultView);
        context.read<CalendarProvider>().initialize();
      });
    });
  }

  static const _tabViews = [
    CalendarViewType.agenda,
    CalendarViewType.year,
    CalendarViewType.month,
    CalendarViewType.week,
    CalendarViewType.day,
  ];

  @override
  Widget build(BuildContext context) {
    final calendar = context.watch<CalendarProvider>();
    final settings = context.watch<SettingsProvider>();
    final cs = Theme.of(context).colorScheme;

    final now = DateTime.now();
    final monthYear = DateFormat('MMMM yyyy', 'de_DE').format(now);
    final isMonthView = calendar.currentView == CalendarViewType.month;
    final isYearView = calendar.currentView == CalendarViewType.year;
    final currentTabIndex = _tabViews.indexOf(calendar.currentView);

    Widget appBarTitle;
    if (isMonthView) {
      appBarTitle = Text(
        DateFormat('MMMM yyyy', 'de_DE').format(calendar.focusedMonth),
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
      );
    } else if (isYearView) {
      appBarTitle = Text(
        '${calendar.focusedMonth.year}',
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
      );
    } else {
      appBarTitle = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Termine', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          Text(monthYear, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: appBarTitle,
        actions: [
          IconButton(
            icon: const Icon(Icons.search, size: 22),
            onPressed: () => _showSearch(context),
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 22),
            onPressed: () => _createEvent(context, calendar),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz, size: 22),
            onSelected: (v) {
              if (v == 'view') _showViewSwitcher(context, calendar);
              if (v == 'accounts') Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountSettingsScreen()));
              if (v == 'settings') Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(onThemeChanged: widget.onThemeChanged)));
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'view', child: ListTile(leading: Icon(Icons.swap_horiz), title: Text('Ansicht'), contentPadding: EdgeInsets.zero)),
              const PopupMenuItem(value: 'accounts', child: ListTile(leading: Icon(Icons.cloud_outlined), title: Text('Konten'), contentPadding: EdgeInsets.zero)),
              const PopupMenuItem(value: 'settings', child: ListTile(leading: Icon(Icons.settings), title: Text('Einstellungen'), contentPadding: EdgeInsets.zero)),
            ],
          ),
        ],
      ),
      body: _buildBody(calendar, settings, cs),
      floatingActionButton: calendar.currentView == CalendarViewType.agenda
          ? null
          : FloatingActionButton(
              onPressed: () => _createEvent(context, calendar),
              child: const Icon(Icons.add),
            ),
      bottomNavigationBar: _buildBottomNav(context, cs, calendar, currentTabIndex),
    );
  }

  Widget _buildBottomNav(BuildContext context, ColorScheme cs, CalendarProvider calendar, int currentTabIndex) {
    final tabs = ['Liste', 'Jahr', 'Monat', 'Woche', 'Tag'];

    return Container(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(tabs.length, (i) {
          final isSelected = i == currentTabIndex;
          return GestureDetector(
            onTap: () {
              if (i >= 0 && i < _tabViews.length) {
                calendar.setCurrentView(_tabViews[i]);
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? cs.primaryContainer.withValues(alpha: 0.6) : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                tabs[i],
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBody(CalendarProvider calendar, SettingsProvider settings, ColorScheme cs) {
    if (!calendar.isInitialized && calendar.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => calendar.fetchAll(),
      child: IndexedStack(
        index: _tabViews.indexOf(calendar.currentView),
        children: [
          AgendaView(
            events: calendar.events,
            calendars: calendar.calendars,
            selectedDate: calendar.selectedDate,
            onEventTap: (e) => _showEventDetails(context, e),
            onDateChanged: (d) => calendar.setSelectedDate(d),
          ),
          YearView(
            focusedYear: calendar.focusedMonth.year,
            events: calendar.events,
            onYearChanged: (y) => calendar.setFocusedMonth(DateTime(y, 1)),
            onMonthSelected: (y, m) {
              calendar.setFocusedMonth(DateTime(y, m));
              calendar.setCurrentView(CalendarViewType.month);
            },
          ),
          MonthView(
            focusedMonth: calendar.focusedMonth,
            selectedDate: calendar.selectedDate,
            events: calendar.events,
            onMonthChanged: (m) => calendar.setFocusedMonth(m),
            onDateSelected: (d) => calendar.setSelectedDate(d),
            onEventTap: (e) => _showEventDetails(context, e),
            onLongPressDate: (d) {
              calendar.setFocusedMonth(DateTime(d.year, d.month, 1));
              calendar.setSelectedDate(d);
              calendar.setCurrentView(CalendarViewType.week);
            },
          ),
          WeekView(
            events: calendar.events,
            calendars: calendar.calendars,
            selectedDate: calendar.selectedDate ?? DateTime.now(),
            onDateChanged: (d) => calendar.setSelectedDate(d),
            onEventTap: (e) => _showEventDetails(context, e),
          ),
          DayView(
            events: calendar.events,
            calendars: calendar.calendars,
            selectedDate: calendar.selectedDate ?? DateTime.now(),
            onDateChanged: (d) => calendar.setSelectedDate(d),
            onEventTap: (e) => _showEventDetails(context, e),
          ),
        ],
      ),
    );
  }

  void _showViewSwitcher(BuildContext context, CalendarProvider calendar) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Ansicht', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          ...CalendarViewType.values.map((v) => ListTile(
            leading: _viewIcon(v),
            title: Text(_viewName(v)),
            trailing: calendar.currentView == v ? const Icon(Icons.check) : null,
            onTap: () {
              calendar.setCurrentView(v);
              Navigator.pop(ctx);
            },
          )),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Icon _viewIcon(CalendarViewType v) {
    switch (v) {
      case CalendarViewType.agenda: return const Icon(Icons.list);
      case CalendarViewType.day: return const Icon(Icons.today);
      case CalendarViewType.threeDay: return const Icon(Icons.view_agenda);
      case CalendarViewType.week: return const Icon(Icons.weekend);
      case CalendarViewType.month: return const Icon(Icons.calendar_month);
      case CalendarViewType.fullMonth: return const Icon(Icons.calendar_view_month);
      case CalendarViewType.year: return const Icon(Icons.calendar_today);
    }
  }

  String _viewName(CalendarViewType v) {
    switch (v) {
      case CalendarViewType.agenda: return 'Liste';
      case CalendarViewType.day: return 'Tag';
      case CalendarViewType.threeDay: return '3 Tage';
      case CalendarViewType.week: return 'Woche';
      case CalendarViewType.month: return 'Monat';
      case CalendarViewType.fullMonth: return 'Monat (voll)';
      case CalendarViewType.year: return 'Jahr';
    }
  }

  void _showEventDetails(BuildContext context, EventModel event) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => EventQuickViewSheet(
        event: event,
        onEdit: () {
          Navigator.pop(context);
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => EventFormScreen(event: event),
          ));
        },
        onDelete: () {
          Navigator.pop(context);
          _deleteEvent(context, event);
        },
      ),
    );
  }

  void _createEvent(BuildContext context, CalendarProvider calendar) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => EventFormScreen(
        calendars: calendar.calendars,
        selectedCalendarId: calendar.selectedCalendarIds.firstOrNull,
        prefillDate: calendar.selectedDate,
      ),
    ));
  }

  void _deleteEvent(BuildContext context, EventModel event) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Termin löschen'),
        content: Text('"${event.title}" löschen?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(onPressed: () {
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Termin gelöscht (simuliert)')),
            );
          }, child: const Text('Löschen')),
        ],
      ),
    );
  }

  void _showSearch(BuildContext context) {
    showSearch(
      context: context,
      delegate: _EventSearchDelegate(context.read<CalendarProvider>()),
    );
  }
}

class _EventSearchDelegate extends SearchDelegate<EventModel?> {
  final CalendarProvider calendar;

  _EventSearchDelegate(this.calendar);

  @override
  String get searchFieldLabel => 'Termine durchsuchen...';

  @override
  List<Widget>? buildActions(BuildContext context) => [
    IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear)),
  ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back),
  );

  @override
  Widget buildResults(BuildContext context) => _buildList(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildList(context);

  Widget _buildList(BuildContext context) {
    final results = calendar.events.where((e) =>
      e.title.toLowerCase().contains(query.toLowerCase()) ||
      (e.description ?? '').toLowerCase().contains(query.toLowerCase()) ||
      (e.location ?? '').toLowerCase().contains(query.toLowerCase())
    ).toList();

    if (results.isEmpty) return const Center(child: Text('Keine Ergebnisse'));

    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (_, i) {
        final e = results[i];
        return ListTile(
          leading: Container(
            width: 4, height: 24,
            decoration: BoxDecoration(
              color: e.calendarColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          title: Text(e.title),
          subtitle: Text(DateFormat('d.M.yyyy HH:mm').format(e.start)),
          onTap: () => close(context, e),
        );
      },
    );
  }
}
