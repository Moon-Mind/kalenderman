import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:provider/provider.dart';
import 'providers/calendar_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  await initializeDateFormatting('de_DE', null);
  Intl.defaultLocale = 'de_DE';
  HomeWidget.setAppGroupId('CalendarWidgetProvider');
  runApp(const KalendermanApp());
}

class KalendermanApp extends StatefulWidget {
  const KalendermanApp({super.key});

  @override
  State<KalendermanApp> createState() => _KalendermanAppState();
}

class _KalendermanAppState extends State<KalendermanApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CalendarProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          _themeMode = settings.themeMode;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Kalenderman',
            themeMode: _themeMode,
            theme: AppTheme.buildTheme(Brightness.light, settings.accentColor),
            darkTheme: AppTheme.buildTheme(Brightness.dark, settings.accentColor),
            home: HomeScreen(onThemeChanged: (mode) {
              setState(() => _themeMode = mode);
            }),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              cupertino.GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
              Locale('de', 'DE'),
              Locale('en', 'US'),
            ],
          );
        },
      ),
    );
  }
}
