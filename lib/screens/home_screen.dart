import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/event_model.dart' show CalendarViewType, EventModel;
import '../providers/calendar_provider.dart';
import '../providers/settings_provider.dart';
import 'agenda_view.dart';
import 'settings_screen.dart';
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
        final calendar = context.read<CalendarProvider>();
        calendar.setCurrentView(CalendarViewType.agenda);
        calendar.initialize();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final calendar = context.watch<CalendarProvider>();
    final cs = Theme.of(context).colorScheme;

    final monthYear = DateFormat('MMMM yyyy', 'de_DE').format(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Termine', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            Text(monthYear, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, size: 22),
            tooltip: 'Einstellungen',
            onPressed: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => SettingsScreen(onThemeChanged: widget.onThemeChanged),
            )),
          ),
        ],
      ),
      body: _buildBody(calendar),
    );
  }

  Widget _buildBody(CalendarProvider calendar) {
    if (!calendar.isInitialized && calendar.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => calendar.fetchAll(),
      child: AgendaView(
        events: calendar.events,
        calendars: calendar.calendars,
        selectedDate: calendar.selectedDate,
        onEventTap: (e) => _showEventDetails(context, e),
        onDateChanged: (d) => calendar.setSelectedDate(d),
      ),
    );
  }

  void _showEventDetails(BuildContext context, EventModel event) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => EventQuickViewSheet(event: event),
    );
  }
}