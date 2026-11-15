import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color defaultAccent = Color(0xFF00897B);

  static const Color warmBeige = Color(0xFFFDF8F3);
  static const Color warmSand = Color(0xFFF5EDE0);
  static const Color warmCard = Color(0xFFF8F1E8);
  static const Color darkText = Color(0xFF1C1B1F);

  static const List<Color> accentColors = [
    Color(0xFF00897B),
    Color(0xFFD32F2F),
    Color(0xFFC2185B),
    Color(0xFF7B1FA2),
    Color(0xFF512DA8),
    Color(0xFF303F9F),
    Color(0xFF1976D2),
    Color(0xFF0288D1),
    Color(0xFF0097A7),
    Color(0xFF00796B),
    Color(0xFF388E3C),
    Color(0xFF689F38),
    Color(0xFFAFB42B),
    Color(0xFFFBC02D),
    Color(0xFFFFA000),
    Color(0xFFE64A19),
    Color(0xFF5D4037),
    Color(0xFF616161),
    Color(0xFF455A64),
    Color(0xFF1B1B1B),
    Color(0xFFE91E63),
    Color(0xFF9C27B0),
    Color(0xFF673AB7),
    Color(0xFF3F51B5),
    Color(0xFF2196F3),
    Color(0xFF03A9F4),
    Color(0xFF00BCD4),
    Color(0xFF009688),
    Color(0xFF4CAF50),
    Color(0xFF8BC34A),
    Color(0xFFCDDC39),
    Color(0xFFFFEB3B),
    Color(0xFFFFC107),
    Color(0xFFFF9800),
    Color(0xFFFF5722),
    Color(0xFF795548),
    Color(0xFF9E9E9E),
    Color(0xFF607D8B),
    Color(0xFFF44336),
    Color(0xFFAD1457),
    Color(0xFF6A1B9A),
    Color(0xFF4527A0),
    Color(0xFF283593),
    Color(0xFF1565C0),
    Color(0xFF0277BD),
    Color(0xFF00838F),
    Color(0xFF00695C),
    Color(0xFF2E7D32),
    Color(0xFF558B2F),
    Color(0xFF9E9D24),
    Color(0xFFF9A825),
    Color(0xFFFF8F00),
    Color(0xFFEF6C00),
    Color(0xFFD84315),
    Color(0xFF4E342E),
    Color(0xFF37474F),
    Color(0xFF880E4F),
    Color(0xFF4A148C),
    Color(0xFF311B92),
    Color(0xFF1A237E),
    Color(0xFF0D47A1),
    Color(0xFF01579B),
    Color(0xFF006064),
    Color(0xFF004D40),
    Color(0xFF1B5E20),
    Color(0xFF33691E),
    Color(0xFF827717),
    Color(0xFFF57F17),
    Color(0xFFFF6F00),
    Color(0xFFE65100),
    Color(0xFFBF360C),
    Color(0xFF3E2723),
    Color(0xFF263238),
    Color(0xFFFCE4EC),
    Color(0xFFFFF3E0),
    Color(0xFFE8F5E9),
    Color(0xFFE3F2FD),
    Color(0xFFF3E5F5),
    Color(0xFFE0F7FA),
    Color(0xFFFFFDE7),
    Color(0xFFEFEBE9),
    Color(0xFFFFF8E1),
    Color(0xFFE0E0E0),
    Color(0xFFE1BEE7),
    Color(0xFFC5CAE9),
    Color(0xFFBBDEFB),
    Color(0xFFB2EBF2),
    Color(0xFFB2DFDB),
    Color(0xFFC8E6C9),
    Color(0xFFDCEDC8),
    Color(0xFFF0F4C3),
    Color(0xFFFFF9C4),
    Color(0xFFFFECB3),
    Color(0xFFFFE0B2),
    Color(0xFFD7CCC8),
    Color(0xFFCFD8DC),
  ];

  static ThemeData buildTheme(Brightness brightness, Color accentColor) {
    final isDark = brightness == Brightness.dark;
    final Color surface = isDark ? const Color(0xFF1C1B1F) : warmBeige;
    final Color surfaceContainerLow = isDark ? const Color(0xFF2B2930) : warmSand;
    final Color surfaceContainerHighest = isDark ? const Color(0xFF3B3940) : const Color(0xFFEDE4D8);
    final Color onSurface = isDark ? Colors.white : darkText;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: accentColor,
      brightness: brightness,
      surface: surface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme.copyWith(
        surface: surface,
        surfaceContainerLow: surfaceContainerLow,
        surfaceContainerHighest: surfaceContainerHighest,
        surfaceContainer: surfaceContainerLow,
        surfaceContainerHigh: surfaceContainerLow,
        onSurface: onSurface,
        outline: isDark ? Colors.grey[700] : const Color(0xFFD4C9B8),
        outlineVariant: isDark ? Colors.grey[800] : const Color(0xFFE8DFD0),
      ),
      scaffoldBackgroundColor: surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: surface,
        foregroundColor: onSurface,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: EdgeInsets.zero,
        color: surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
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
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: colorScheme.primaryContainer,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        backgroundColor: surface,
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: surface,
      ),
      dividerTheme: DividerThemeData(
        color: isDark ? Colors.grey[800] : const Color(0xFFE8DFD0),
        thickness: 1,
      ),
    );
  }
}
