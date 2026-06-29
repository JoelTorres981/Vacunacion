import 'package:flutter/material.dart';

class AppRoles {
  static const String campaignCoordinator = 'campaign_coordinator';
  static const String brigadeCoordinator = 'brigade_coordinator';
  static const String vaccinator = 'vaccinator';

  static String getRoleName(String role) {
    switch (role) {
      case campaignCoordinator:
        return 'Coordinador de Campaña';
      case brigadeCoordinator:
        return 'Coordinador de Brigada';
      case vaccinator:
        return 'Vacunador';
      default:
        return 'Usuario';
    }
  }
}

class AppConstants {
  // Pre-loaded sectors for the campaign
  static const List<String> defaultSectors = [
    'Centro Histórico',
    'La Mariscal',
    'Villa Flora',
    'Chillogallo',
    'Cotocollao',
    'Calderón',
    'San Bartolo',
    'El Recreo',
    'Cumbayá',
    'Tumbaco'
  ];

  static const String defaultPassword = 'Ecuador2026';
}

class AppTheme {
  // Sleek Dark Mode colors
  static const Color background = Color(0xFF0F0C20);
  static const Color surface = Color(0xFF15122C);
  static const Color surfaceLight = Color(0xFF1E1A3D);
  
  // Vibrant gradients and accents
  static const Color primary = Color(0xFF6366F1); // Indigo
  static const Color secondary = Color(0xFFD946EF); // Fuchsia
  static const Color accent = Color(0xFF10B981); // Emerald
  static const Color error = Color(0xFFEF4444); // Red
  
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, Color(0xFF4F46E5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient accentGradient = LinearGradient(
    colors: [secondary, Color(0xFFC084FC)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    colors: [background, Color(0xFF070514)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const BoxShadow softShadow = BoxShadow(
    color: Color(0x33000000),
    blurRadius: 12,
    offset: Offset(0, 6),
  );

  static const BoxShadow glowShadow = BoxShadow(
    color: Color(0x4D6366F1),
    blurRadius: 15,
    offset: Offset(0, 4),
  );

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        secondary: secondary,
        surface: surface,
        error: error,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: const CardThemeData(
        color: surface,
        elevation: 4,
        margin: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceLight,
        hintStyle: const TextStyle(color: Colors.white38),
        labelStyle: const TextStyle(color: Colors.white70),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: Colors.white10),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: primary, width: 2),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: error),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 4,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}
