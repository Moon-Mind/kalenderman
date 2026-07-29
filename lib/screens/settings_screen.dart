import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/event_model.dart' show CalendarViewType;
import '../providers/settings_provider.dart';
import '../providers/calendar_provider.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatelessWidget {
  final Function(ThemeMode) onThemeChanged;
  const SettingsScreen({super.key, required this.onThemeChanged});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final calendar = context.watch<CalendarProvider>();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(context, 'Erscheinungsbild'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Akzentfarbe'),
                  subtitle: Text('#${settings.accentColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}'),
                  trailing: Container(
                    width: 32, height: 32,
                    decoration: BoxDecoration(
                      color: settings.accentColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: cs.outlineVariant),
                    ),
                  ),
                  onTap: () => _showAccentColorPicker(context, settings),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.brightness_6),
                  title: const Text('Design'),
                  subtitle: Text(_themeModeName(settings.themeMode)),
                  trailing: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto, size: 16)),
                      ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.brightness_high, size: 16)),
                      ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.brightness_3, size: 16)),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (s) {
                      final mode = s.first;
                      settings.setThemeMode(mode);
                      onThemeChanged(mode);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _section(context, 'Kalender-Ansicht'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.view_agenda),
                  title: const Text('Standard-Ansicht'),
                  subtitle: Text(_viewName(settings.defaultView)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showViewPicker(context, settings),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.calendar_view_week),
                  title: const Text('Vorschau-Zeitraum'),
                  subtitle: Text('${settings.lookaheadDays} Tage'),
                  trailing: DropdownButton<int>(
                    value: settings.lookaheadDays,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 30, child: Text('30 Tage')),
                      DropdownMenuItem(value: 90, child: Text('3 Monate')),
                      DropdownMenuItem(value: 182, child: Text('6 Monate')),
                      DropdownMenuItem(value: 365, child: Text('1 Jahr')),
                    ],
                    onChanged: (v) {
                      if (v != null) settings.setLookaheadDays(v);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _section(context, 'Kalender'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.list),
                  title: const Text('Sichtbare Kalender'),
                  subtitle: Text('${calendar.selectedCalendarIds.length} von ${calendar.calendars.length} aktiv'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showCalendarPicker(context, calendar),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _section(context, 'Allgemein'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.looks_one),
                  title: const Text('Kalenderwochen anzeigen'),
                  value: settings.showWeekNumbers,
                  onChanged: (v) => settings.updateSettings(settings.settings.copyWith(showWeekNumbers: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          _section(context, 'Info'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('Kalenderman'),
                  subtitle: const Text('Version 2026.07.29'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _section(BuildContext ctx, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title, style: TextStyle(
        fontSize: 13, fontWeight: FontWeight.bold, color: Theme.of(ctx).colorScheme.primary,
      )),
    );
  }

  String _themeModeName(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system: return 'System';
      case ThemeMode.light: return 'Hell';
      case ThemeMode.dark: return 'Dunkel';
    }
  }

  String _viewName(CalendarViewType v) {
    switch (v) {
      case CalendarViewType.agenda: return 'Agenda';
      case CalendarViewType.day: return 'Tag';
      case CalendarViewType.threeDay: return '3 Tage';
      case CalendarViewType.week: return 'Woche';
      case CalendarViewType.month: return 'Monat';
      case CalendarViewType.fullMonth: return 'Monat (voll)';
      case CalendarViewType.year: return 'Jahr';
    }
  }

  void _showAccentColorPicker(BuildContext context, SettingsProvider settings) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Akzentfarbe', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            Expanded(
              child: GridView.builder(
                controller: scrollController,
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: AppTheme.accentColors.length,
                itemBuilder: (_, i) {
                  final color = AppTheme.accentColors[i];
                  final isSelected = settings.accentColor == color;
                  return GestureDetector(
                    onTap: () {
                      settings.setAccentColor(color);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: isSelected ? Border.all(color: Colors.white, width: 3) : null,
                        boxShadow: isSelected ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)] : null,
                      ),
                      child: isSelected ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showViewPicker(BuildContext context, SettingsProvider settings) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Standard-Ansicht', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          ...CalendarViewType.values.map((v) => ListTile(
            leading: _viewIcon(v),
            title: Text(_viewName(v)),
            trailing: settings.defaultView == v ? const Icon(Icons.check) : null,
            onTap: () {
              settings.setDefaultView(v);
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

  void _showCalendarPicker(BuildContext context, CalendarProvider calendar) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        maxChildSize: 0.8,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Kalender', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Row(
                    children: [
                      TextButton(onPressed: () => calendar.selectAllCalendars(), child: const Text('Alle')),
                      TextButton(onPressed: () => calendar.deselectAllCalendars(), child: const Text('Keine')),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                itemCount: calendar.calendars.length,
                itemBuilder: (_, i) {
                  final c = calendar.calendars[i];
                  return CheckboxListTile(
                    secondary: Container(
                      width: 16, height: 16,
                      decoration: BoxDecoration(color: c.color, shape: BoxShape.circle),
                    ),
                    title: Text(c.name),
                    subtitle: c.accountName != null ? Text(c.accountName!, style: const TextStyle(fontSize: 12)) : null,
                    value: calendar.selectedCalendarIds.contains(c.id),
                    onChanged: (_) => calendar.toggleCalendarSelection(c.id),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
