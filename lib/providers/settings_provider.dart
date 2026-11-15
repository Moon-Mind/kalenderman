import 'package:material_ui/material_ui.dart';
import '../models/event_model.dart' show CalendarViewType;
import '../models/settings_model.dart';
import '../services/settings_service.dart';

class SettingsProvider extends ChangeNotifier {
  final SettingsService _service = SettingsService();

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  ThemeMode get themeMode => _settings.themeMode;
  Color get accentColor => _settings.accentColor;
  int get lookaheadDays => _settings.lookaheadDays;
  CalendarViewType get defaultView => _settings.defaultView;
  bool get showWeekNumbers => _settings.showWeekNumbers;

  Future<void> load() async {
    _settings = await _service.load();
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings updated) async {
    _settings = updated;
    await _service.save(updated);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _settings = _settings.copyWith(themeMode: mode);
    await _service.save(_settings);
    notifyListeners();
  }

  Future<void> setAccentColor(Color color) async {
    _settings = _settings.copyWith(accentColor: color);
    await _service.save(_settings);
    notifyListeners();
  }

  Future<void> setDefaultView(CalendarViewType view) async {
    _settings = _settings.copyWith(defaultView: view);
    await _service.save(_settings);
    notifyListeners();
  }

  Future<void> setLookaheadDays(int days) async {
    _settings = _settings.copyWith(lookaheadDays: days);
    await _service.save(_settings);
    notifyListeners();
  }
}
