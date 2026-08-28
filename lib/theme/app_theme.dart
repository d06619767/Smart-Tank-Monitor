import 'package:flutter/material.dart';

class AppTheme {
  static const Color _seed = Color(0xFF0097A7); // teal/blue water tone

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: const CardTheme(
        elevation: 1,
        margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: const CardTheme(
        elevation: 1,
        margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }

  /// Colors for the status chip, matching the requirements exactly.
  static Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'ok':
        return const Color(0xFF2E7D32); // green
      case 'filling':
        return const Color(0xFF1565C0); // blue
      case 'full':
        return const Color(0xFFEF6C00); // orange/amber
      case 'low':
        return const Color(0xFFC62828); // red
      default:
        return const Color(0xFF757575); // grey fallback
    }
  }
}
