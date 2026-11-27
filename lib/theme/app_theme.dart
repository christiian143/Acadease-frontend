import 'package:flutter/material.dart';

class AppTheme {
  static const Color royalBlue = Color(0xFF2857D9);
  static const Color skyBlue = Color(0xFF559BFF);

  static const LinearGradient primaryGradient =
  LinearGradient(
    colors: [
      royalBlue,
      skyBlue,
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ================= LIGHT THEME =================

  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,

    scaffoldBackgroundColor: const Color(0xFFF6F8FC),

    colorScheme: const ColorScheme.light(
      primary: royalBlue,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: Color(0xFF192B4A),
      onSurfaceVariant: Color(0xFF687A99),
      outline: Color(0xFFD8E2F2),
    ),

    cardColor: Colors.white,
    dividerColor: const Color(0xFFD8E2F2),

    appBarTheme: const AppBarTheme(
      backgroundColor: royalBlue,
      foregroundColor: Colors.white,
      elevation: 0,
    ),

    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Color(0xFFEAF1FF),
    ),

    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
    ),
  );

  // ================= DARK THEME =================

  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,

    scaffoldBackgroundColor: const Color(0xFF0F172A),

    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF93C5FD),
      onPrimary: Color(0xFF0F172A),
      surface: Color(0xFF1E293B),
      onSurface: Color(0xFFF1F5F9),
      onSurfaceVariant: Color(0xFF94A3B8),
      outline: Color(0xFF334155),
    ),

    cardColor: const Color(0xFF1E293B),
    dividerColor: const Color(0xFF334155),

    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF1E293B),
      foregroundColor: Colors.white,
      elevation: 0,
    ),

    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Color(0xFF1E293B),
      indicatorColor: Color(0xFF253B60),
    ),

    dialogTheme: const DialogThemeData(
      backgroundColor: Color(0xFF1E293B),
    ),
  );
}