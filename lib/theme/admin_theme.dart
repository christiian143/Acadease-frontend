import 'package:flutter/material.dart';

class AdminTheme {
  final bool isDark;

  const AdminTheme({required this.isDark});

  factory AdminTheme.of(BuildContext context) {
    return AdminTheme(
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
  }

  // ================= BRAND COLORS =================

  Color get green => const Color(0xFF087F61);

  Color get brightGreen => isDark
      ? const Color(0xFF30D3A0)
      : const Color(0xFF087F61);

  // ================= BACKGROUNDS =================

  Color get background => isDark
      ? const Color(0xFF07140F)
      : const Color(0xFFF3F7F5);

  Color get cardColor => isDark
      ? const Color(0xFF12221C)
      : Colors.white;

  Color get inputBackground => isDark
      ? const Color(0xFF0D1B15)
      : const Color(0xFFF5F8F6);

  Color get hoverColor => isDark
      ? const Color(0xFF1C3329)
      : const Color(0xFFE8F3ED);

  // ================= TEXT COLORS =================

  Color get textPrimary => isDark
      ? const Color(0xFFF1F5F3)
      : const Color(0xFF142B22);

  Color get muted => isDark
      ? const Color(0xFF9BACBA)
      : const Color(0xFF64786E);

  // ================= BORDERS =================

  Color get border => isDark
      ? const Color(0xFF344D4C)
      : const Color(0xFFD7E5DD);

  // ================= STATUS COLORS =================

  Color get success => isDark
      ? const Color(0xFF30D3A0)
      : const Color(0xFF15803D);

  Color get warning => isDark
      ? const Color(0xFFFBBF24)
      : const Color(0xFFB45309);

  Color get danger => isDark
      ? const Color(0xFFF87171)
      : const Color(0xFFDC2626);

  // ================= SIDEBAR =================

  LinearGradient get sidebarGradient =>
      const LinearGradient(
        colors: [
          Color(0xFF087F61),
          Color(0xFF064E3B),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );
}