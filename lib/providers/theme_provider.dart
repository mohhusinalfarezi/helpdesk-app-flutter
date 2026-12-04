import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manajemen tema aplikasi (Light & Dark Mode) berbasis [ValueNotifier].
///
/// Status dark mode disimpan di [SharedPreferences] dengan key
/// [_prefKey] sehingga tetap bertahan setelah aplikasi ditutup.
class ThemeProvider {
  ThemeProvider._();

  static const String _prefKey = 'dark_mode_enabled';

  /// Notifier global yang didengarkan oleh `MaterialApp` di `main.dart`.
  static final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  static bool get isDarkMode => themeMode.value == ThemeMode.dark;

  /// Baca preferensi tema tersimpan. Panggil sebelum `runApp`.
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool(_prefKey) ?? false;
    themeMode.value = isDark ? ThemeMode.dark : ThemeMode.light;
  }

  /// Ubah tema secara real-time dan simpan preferensinya.
  static Future<void> setDarkMode(bool enabled) async {
    themeMode.value = enabled ? ThemeMode.dark : ThemeMode.light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
  }
}

/// Definisi warna & tema Hazel Helpdesk.
class AppTheme {
  AppTheme._();

  static const Color hazelGreen = Color(0xFF48CEA4);
  static const Color hazelEmerald = Color(0xFF34D399);
  static const Color navySlate = Color(0xFF1E293B);

  static const Color darkBackground = Color(0xFF0C1210);
  static const Color darkCard = Color(0xFF141E1B);
  static const Color darkDivider = Color(0xFF20302B);
  static const Color darkSurfaceTint = Color(0xFF1B2E28);
  static const Color darkHeaderStart = Color(0xFF164A3A);
  static const Color darkHeaderEnd = Color(0xFF0F2E25);

  static ThemeData get light {
    const colorScheme = ColorScheme.light(
      primary: hazelGreen,
      onPrimary: Colors.white,
      secondary: navySlate,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: navySlate,
      onSurfaceVariant: Color(0xFF64748B),
      outline: Color(0xFFE2E8F0),
      surfaceContainerHighest: Color(0xFFF1F5F9),
    );
    final base = ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      primaryColor: hazelGreen,
      cardColor: Colors.white,
      dividerColor: const Color(0xFFF1F5F9),
      colorScheme: colorScheme,
    );
    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: colorScheme.onSurface,
        displayColor: colorScheme.onSurface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: navySlate,
        elevation: 0,
      ),
      dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
      ),
      switchTheme: _switchTheme,
    );
  }

  static ThemeData get dark {
    const colorScheme = ColorScheme.dark(
      primary: Color(0xFF34D399),
      onPrimary: Colors.white,
      secondary: Color(0xFF10B981),
      onSecondary: Colors.white,
      surface: darkCard,
      onSurface: Color(0xFFE8F1EE),
      onSurfaceVariant: Color(0xFF94ABA4),
      outline: darkDivider,
      surfaceContainerHighest: darkSurfaceTint,
    );
    final base = ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBackground,
      primaryColor: hazelEmerald,
      cardColor: darkCard,
      canvasColor: darkCard,
      dividerColor: darkDivider,
      dialogTheme: const DialogThemeData(backgroundColor: darkCard),
      cardTheme: CardThemeData(
        color: darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: darkDivider, width: 1),
        ),
      ),
      colorScheme: colorScheme,
    );
    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: colorScheme.onSurface,
        displayColor: colorScheme.onSurface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkCard,
        foregroundColor: Color(0xFFE8F1EE),
        elevation: 0,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkCard,
      ),
      switchTheme: _switchTheme,
    );
  }

  static final SwitchThemeData _switchTheme = SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? Colors.white : null,
    ),
    trackColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? hazelGreen : null,
    ),
  );
}
