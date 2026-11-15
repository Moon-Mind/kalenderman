import 'package:material_ui/material_ui.dart';
import '../models/calendar_model.dart';
import '../models/event_model.dart';
import '../models/account_model.dart';
import '../services/device_calendar_service.dart';
import '../services/settings_service.dart';

class CalendarProvider extends ChangeNotifier {
  final DeviceCalendarService _deviceService = DeviceCalendarService();
  final SettingsService _settingsService = SettingsService();

  List<CalendarModel> _calendars = [];
  List<EventModel> _events = [];
  Set<String> _selectedCalendarIds = {};
  bool _isLoading = false;
  bool _isInitialized = false;

  DateTime _focusedMonth = DateTime.now();
  DateTime? _selectedDate;
  CalendarViewType _currentView = CalendarViewType.agenda;

  final List<AccountModel> _accounts = [];

  List<CalendarModel> get calendars => _calendars;
  List<EventModel> get events => _events;
  Set<String> get selectedCalendarIds => _selectedCalendarIds;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  DateTime get focusedMonth => _focusedMonth;
  DateTime? get selectedDate => _selectedDate;
  CalendarViewType get currentView => _currentView;
  List<AccountModel> get accounts => _accounts;

  List<EventModel> get filteredEvents {
    if (_selectedDate == null) return _events;
    return _events.where((e) {
      final d = e.start;
      return d.year == _selectedDate!.year &&
          d.month == _selectedDate!.month &&
          d.day == _selectedDate!.day;
    }).toList()..sort((a, b) => a.start.compareTo(b.start));
  }

  List<EventModel> getEventsForDay(DateTime day) {
    return _events.where((e) {
      final d = e.start;
      return d.year == day.year && d.month == day.month && d.day == day.day;
    }).toList()..sort((a, b) => a.start.compareTo(b.start));
  }

  List<EventModel> getEventsForMonth(int year, int month) {
    return _events.where((e) {
      final d = e.start;
      return d.year == year && d.month == month;
    }).toList();
  }

  Set<int> getEventDaysForMonth(int year, int month) {
    return _events
        .where((e) => e.start.year == year && e.start.month == month)
        .map((e) => e.start.day)
        .toSet();
  }

  bool hasEventsOnDay(DateTime day) {
    return _events.any((e) {
      final d = e.start;
      return d.year == day.year && d.month == day.month && d.day == day.day;
    });
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    _selectedCalendarIds = await _settingsService.loadSelectedCalendars();
    await _fetchCalendars();
    await _fetchEvents();

    _isInitialized = true;
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> requestAllCalendarsAccess() async {
    final granted = await _deviceService.requestPermissions();
    if (granted) {
      await _fetchCalendars();
      await _fetchEvents();
    }
    notifyListeners();
    return granted;
  }

  Future<void> fetchAll() async {
    _isLoading = true;
    notifyListeners();
    await _fetchCalendars();
    await _fetchEvents();
    _isLoading = false;
    notifyListeners();
  }

  Future<void> _fetchCalendars() async {
    final hasPermission = await _deviceService.requestPermissions();
    if (!hasPermission) return;
    _calendars = await _deviceService.getCalendars();
    if (_selectedCalendarIds.isEmpty && _calendars.isNotEmpty) {
      _selectedCalendarIds = _calendars.map((c) => c.id).toSet();
      await _settingsService.saveSelectedCalendars(_selectedCalendarIds);
    }
  }

  Future<void> _fetchEvents() async {
    if (_selectedCalendarIds.isEmpty) {
      _events = [];
      return;
    }
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(Duration(days: 365));
    _events = await _deviceService.getEvents(
      calendarIds: _selectedCalendarIds.toList(),
      start: start,
      end: end,
    );
  }

  void setFocusedMonth(DateTime month) {
    _focusedMonth = DateTime(month.year, month.month, 1);
    notifyListeners();
  }

  void setSelectedDate(DateTime? date) {
    _selectedDate = date;
    notifyListeners();
  }

  void setCurrentView(CalendarViewType view) {
    _currentView = view;
    notifyListeners();
  }

  Future<void> toggleCalendarSelection(String id) async {
    if (_selectedCalendarIds.contains(id)) {
      _selectedCalendarIds.remove(id);
    } else {
      _selectedCalendarIds.add(id);
    }
    await _settingsService.saveSelectedCalendars(_selectedCalendarIds);
    await _fetchEvents();
    notifyListeners();
  }

  Future<void> selectAllCalendars() async {
    _selectedCalendarIds = _calendars.map((c) => c.id).toSet();
    await _settingsService.saveSelectedCalendars(_selectedCalendarIds);
    await _fetchEvents();
    notifyListeners();
  }

  Future<void> deselectAllCalendars() async {
    _selectedCalendarIds.clear();
    await _settingsService.saveSelectedCalendars(_selectedCalendarIds);
    _events = [];
    notifyListeners();
  }
}
