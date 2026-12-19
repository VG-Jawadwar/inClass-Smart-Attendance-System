import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Soft Glass Daydream Mobile Design System (`DESIGN.md`)
class AppTheme {
  // ── Core Brand & Chrome Colors ──────────────────────────────────────────
  static const Color primary = Color(0xFF8496E6); // Dusty Periwinkle
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF4F7FB); // Mist Blue base
  static const Color surfaceAlt = Color(0xFFFFFFFF);
  static const Color onSurface = Color(0xFF1C2B41); // Deep Navy (no pure black)
  static const Color onSurfaceVariant = Color(0xFF637388); // Metadata / captions
  static const Color onSurfaceMuted = Color(0xFFA0AAB8); // Inactive states
  static const Color secondary = Color(0xFFE8DFD5); // Warm Sand (gradient anchor)
  static const Color accent = Color(0xFFE4E7F5); // Pale Lavender (gradient anchor)
  static const Color border = Color(0xFFE8EEF5);
  static const Color error = Color(0xFFE97B86); // Soft Coral Rose

  // Atmospheric / Illustration Gamut
  static const Color atmosMistBlue = Color(0xFFF4F7FB);
  static const Color atmosLavender = Color(0xFFE4E7F5);
  static const Color atmosWarmSand = Color(0xFFE8DFD5);
  static const Color illusSkyBlush = Color(0xFFF2D5D0);
  static const Color illusSkyLavender = Color(0xFFC9C7E0);
  static const Color illusCloudCream = Color(0xFFF5E8DA);
  static const Color illusWaterTeal = Color(0xFF3F8C9A);
  static const Color illusWaterDeep = Color(0xFF1F4A5C);

  // ── Semantic Aliases (kept compatible across codebase) ──────────────────
  static const Color primaryBlue = primary;
  static const Color primaryBlueDark = Color(0xFF6B7FD7);
  static const Color aiPurple = primary;
  static const Color aiPurpleLight = Color(0xFF9EAEEB);

  static const Color presentGreen = Color(0xFF2E9E72);
  static const Color presentBg = Color(0xFFE3F5EC);
  static const Color presentBgDark = Color(0xFF133A2D);

  static const Color absentRed = error;
  static const Color absentBg = Color(0xFFFCE9EB);
  static const Color absentBgDark = Color(0xFF472026);

  static const Color warningOrange = Color(0xFFD69249);
  static const Color warningBg = Color(0xFFFAF0E2);
  static const Color warningBgDark = Color(0xFF422F1A);

  static const Color activeBlue = primary;
  static const Color activeBg = Color(0xFFEBF0FC);
  static const Color activeBgDark = Color(0xFF1E2845);

  // Surface & Neutral Colors — Light Mode
  static const Color background = surface;
  static const Color surfaceWhite = surfaceAlt;
  static const Color surfaceContainer = Color(0xFFEDF1F8);
  static const Color textPrimary = onSurface;
  static const Color textSecondary = onSurfaceVariant;
  static const Color outlineBorder = border;

  // Surface & Neutral Colors — Dark Mode (Atmospheric Twilight Glass)
  static const Color backgroundDark = Color(0xFF0E1424);
  static const Color surfaceDark = Color(0xFF182035);
  static const Color surfaceContainerDark = Color(0xFF202A42);
  static const Color textPrimaryDark = Color(0xFFF2F5FB);
  static const Color textSecondaryDark = Color(0xFFA0AEC2);
  static const Color outlineBorderDark = Color(0xFF2D3956);

  // ── Rounded Radii ("Smooth Pebble" Scale) ───────────────────────────────
  static const double radiusSm = 16.0;
  static const double radiusMd = 24.0;
  static const double radiusLg = 32.0;
  static const double radiusXl = 40.0;
  static const double radiusPill = 9999.0;

  // Compatibility radius aliases mapped up to soft pebble scale
  static const double radiusSmall = radiusSm;
  static const double radiusMedium = radiusMd;
  static const double radiusLarge = radiusLg;

  // ── Spacing Scale ───────────────────────────────────────────────────────
  static const double spaceXs = 4.0;
  static const double spaceSm = 8.0;
  static const double spaceMd = 16.0;
  static const double spaceLg = 24.0;
  static const double spaceXl = 32.0;
  static const double gutter = 24.0;
  static const double cardPadding = 24.0;
  static const double sectionGap = 36.0;

  // ── Periwinkle-Tinted Soft Shadows ──────────────────────────────────────
  static List<BoxShadow> shadowCardResting(bool dark) => [
        BoxShadow(
          color: dark
              ? Colors.black.withOpacity(0.28)
              : primary.withOpacity(0.06),
          blurRadius: 32,
          offset: const Offset(0, 8),
        ),
      ];

  static List<BoxShadow> shadowCardProminent(bool dark) => [
        BoxShadow(
          color: dark
              ? Colors.black.withOpacity(0.32)
              : primary.withOpacity(0.08),
          blurRadius: 40,
          offset: const Offset(0, 12),
        ),
      ];

  static List<BoxShadow> shadowFloatingChrome(bool dark) => [
        BoxShadow(
          color: dark
              ? Colors.black.withOpacity(0.40)
              : primary.withOpacity(0.20),
          blurRadius: 40,
          offset: const Offset(0, 16),
        ),
      ];

  static List<BoxShadow> shadowPrimaryCta(bool dark) => [
        BoxShadow(
          color: dark
              ? primary.withOpacity(0.28)
              : primary.withOpacity(0.35),
          blurRadius: 40,
          offset: const Offset(0, 12),
        ),
      ];

  static List<BoxShadow> shadowMicro(bool dark) => [
        BoxShadow(
          color: dark
              ? Colors.black.withOpacity(0.20)
              : onSurface.withOpacity(0.04),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ];

  // ── Context-Aware Helpers ───────────────────────────────────────────────
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color getBackground(BuildContext context) => Colors.transparent;

  static Color getSurface(BuildContext context) =>
      isDark(context) ? surfaceDark : surfaceAlt;

  static Color getSurfaceContainer(BuildContext context) =>
      isDark(context) ? surfaceContainerDark : surfaceContainer;

  static Color getTextPrimary(BuildContext context) =>
      isDark(context) ? textPrimaryDark : onSurface;

  static Color getTextSecondary(BuildContext context) =>
      isDark(context) ? textSecondaryDark : onSurfaceVariant;

  static Color getTextMuted(BuildContext context) =>
      isDark(context) ? const Color(0xFF77859D) : onSurfaceMuted;

  static Color getBorder(BuildContext context) => isDark(context)
      ? Colors.white.withOpacity(0.14)
      : Colors.white.withOpacity(0.60);

  static Color getGlassSurface(BuildContext context, {double opacity = 0.40}) =>
      isDark(context)
          ? surfaceDark.withOpacity((opacity + 0.15).clamp(0.0, 0.85))
          : Colors.white.withOpacity(opacity);

  static Color getStatusPresentBg(BuildContext context) =>
      isDark(context) ? presentBgDark : presentBg;

  static Color getStatusAbsentBg(BuildContext context) =>
      isDark(context) ? absentBgDark : absentBg;

  static Color getStatusWarningBg(BuildContext context) =>
      isDark(context) ? warningBgDark : warningBg;

  static Color getStatusActiveBg(BuildContext context) =>
      isDark(context) ? activeBgDark : activeBg;

  // ── Typography Scale (Plus Jakarta Sans) ────────────────────────────────
  static TextStyle displayLg(BuildContext context, {Color? color}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 36,
        fontWeight: FontWeight.w200,
        height: 1.1,
        letterSpacing: -1.08,
        color: color ?? getTextPrimary(context),
      );

  static TextStyle displayMd(BuildContext context, {Color? color}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 30,
        fontWeight: FontWeight.w300,
        height: 1.15,
        letterSpacing: -0.60,
        color: color ?? getTextPrimary(context),
      );

  static TextStyle headlineMd(BuildContext context, {Color? color}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 20,
        fontWeight: FontWeight.w300,
        height: 1.25,
        letterSpacing: -0.40,
        color: color ?? getTextPrimary(context),
      );

  static TextStyle bodyMd(BuildContext context, {Color? color}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.45,
        letterSpacing: -0.07,
        color: color ?? getTextPrimary(context),
      );

  static TextStyle bodySm(BuildContext context, {Color? color}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.4,
        letterSpacing: 0,
        color: color ?? getTextSecondary(context),
      );

  static TextStyle labelMd(BuildContext context, {Color? color}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.13,
        color: color ?? getTextPrimary(context),
      );

  static TextStyle labelUppercase(BuildContext context, {Color? color}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: 1.8,
        color: color ?? getTextSecondary(context),
      );

  static TextStyle captionStyle(BuildContext context, {Color? color}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: color ?? getTextSecondary(context),
      );

  static TextStyle monoCode(BuildContext context, {Color? color, double fontSize = 12}) =>
      GoogleFonts.jetBrainsMono(
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        color: color ?? getTextSecondary(context),
      );

  // ── Page Diagonal Gradient Decoration ───────────────────────────────────
  static BoxDecoration pageBackgroundDecoration(BuildContext context) {
    final dark = isDark(context);
    if (dark) {
      return const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0E1424),
            Color(0xFF171E34),
            Color(0xFF201D2A),
          ],
          stops: [0.0, 0.55, 1.0],
        ),
      );
    }
    return const BoxDecoration(
      color: surface,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFEEF3FC), // Airy Mist Blue
          Color(0xFFE0E5FA), // Soft Periwinkle Lavender
          Color(0xFFF3E4DC), // Warm Blush Sand
        ],
        stops: [0.0, 0.52, 1.0],
      ),
    );
  }

  // ── Glass Decoration Helper ─────────────────────────────────────────────
  static BoxDecoration glassDecoration(
    BuildContext context, {
    double borderRadius = radiusXl,
    Color? customSurface,
    Color? customBorder,
    double opacity = 0.40,
    bool elevated = true,
  }) {
    final dark = isDark(context);
    final baseColor = customSurface ?? (dark ? surfaceDark : Colors.white);
    final resolvedOpacity = dark ? (opacity + 0.14).clamp(0.0, 0.85) : opacity;
    final borderColor = customBorder ??
        (dark
            ? Colors.white.withOpacity(0.14)
            : Colors.white.withOpacity(0.60));

    return BoxDecoration(
      color: baseColor.withOpacity(resolvedOpacity),
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: borderColor, width: 1.0),
      boxShadow: elevated ? shadowCardProminent(dark) : null,
    );
  }

  // ── Light Theme ─────────────────────────────────────────────────────────
  static ThemeData get lightTheme {
    final baseText = GoogleFonts.plusJakartaSansTextTheme();
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.light,
        primary: primary,
        onPrimary: onPrimary,
        secondary: secondary,
        surface: surface,
        onSurface: onSurface,
        error: error,
      ),
      scaffoldBackgroundColor: surface,
      textTheme: baseText.copyWith(
        displayLarge: GoogleFonts.plusJakartaSans(
          fontSize: 36,
          fontWeight: FontWeight.w200,
          height: 1.1,
          letterSpacing: -1.08,
          color: onSurface,
        ),
        displayMedium: GoogleFonts.plusJakartaSans(
          fontSize: 30,
          fontWeight: FontWeight.w300,
          height: 1.15,
          letterSpacing: -0.60,
          color: onSurface,
        ),
        headlineSmall: GoogleFonts.plusJakartaSans(
          fontSize: 20,
          fontWeight: FontWeight.w300,
          height: 1.25,
          letterSpacing: -0.40,
          color: onSurface,
        ),
        titleLarge: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: onSurface,
        ),
        bodyLarge: GoogleFonts.plusJakartaSans(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: onSurface,
        ),
        bodyMedium: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: onSurfaceVariant,
        ),
        labelMedium: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: onSurface,
          letterSpacing: -0.13,
        ),
      ),
      cardTheme: CardTheme(
        color: Colors.white.withOpacity(0.40),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusXl),
          side: BorderSide(color: Colors.white.withOpacity(0.60), width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white.withOpacity(0.20),
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: onSurface, size: 22),
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 20,
          fontWeight: FontWeight.w300,
          letterSpacing: -0.40,
          color: onSurface,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withOpacity(0.40),
        hintStyle: GoogleFonts.plusJakartaSans(
          color: onSurfaceVariant.withOpacity(0.55),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        labelStyle: GoogleFonts.plusJakartaSans(
          color: onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: primary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.60)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.60)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: primary.withOpacity(0.65), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: error),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withOpacity(0.60),
        thickness: 1,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      bottomAppBarTheme: const BottomAppBarTheme(
        color: Colors.transparent,
        elevation: 0,
      ),
      canvasColor: surface,
      cardColor: Colors.white.withOpacity(0.40),
      dialogBackgroundColor: const Color(0xFFF6F8FC),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusXl),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
    );
  }

  // ── Dark Theme ──────────────────────────────────────────────────────────
  static ThemeData get darkTheme {
    final baseText =
        GoogleFonts.plusJakartaSansTextTheme(ThemeData.dark().textTheme);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
        primary: primary,
        onPrimary: onPrimary,
        secondary: const Color(0xFF393446),
        surface: backgroundDark,
        onSurface: textPrimaryDark,
        error: error,
      ),
      scaffoldBackgroundColor: backgroundDark,
      textTheme: baseText.copyWith(
        displayLarge: GoogleFonts.plusJakartaSans(
          fontSize: 36,
          fontWeight: FontWeight.w200,
          height: 1.1,
          letterSpacing: -1.08,
          color: textPrimaryDark,
        ),
        displayMedium: GoogleFonts.plusJakartaSans(
          fontSize: 30,
          fontWeight: FontWeight.w300,
          height: 1.15,
          letterSpacing: -0.60,
          color: textPrimaryDark,
        ),
        headlineSmall: GoogleFonts.plusJakartaSans(
          fontSize: 20,
          fontWeight: FontWeight.w300,
          height: 1.25,
          letterSpacing: -0.40,
          color: textPrimaryDark,
        ),
        titleLarge: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: textPrimaryDark,
        ),
        bodyLarge: GoogleFonts.plusJakartaSans(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: textPrimaryDark,
        ),
        bodyMedium: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: textSecondaryDark,
        ),
        labelMedium: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: textPrimaryDark,
        ),
      ),
      cardTheme: CardTheme(
        color: surfaceDark.withOpacity(0.65),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusXl),
          side: BorderSide(color: Colors.white.withOpacity(0.14), width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceDark.withOpacity(0.35),
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: textPrimaryDark, size: 22),
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 20,
          fontWeight: FontWeight.w300,
          letterSpacing: -0.40,
          color: textPrimaryDark,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withOpacity(0.06),
        hintStyle: GoogleFonts.plusJakartaSans(
          color: textSecondaryDark.withOpacity(0.55),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        labelStyle: GoogleFonts.plusJakartaSans(
          color: textSecondaryDark,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: primary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.14)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.14)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: primary.withOpacity(0.75), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: error),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withOpacity(0.12),
        thickness: 1,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      bottomAppBarTheme: const BottomAppBarTheme(
        color: Colors.transparent,
        elevation: 0,
      ),
      canvasColor: surfaceDark,
      cardColor: surfaceDark,
      dialogBackgroundColor: surfaceDark,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusXl),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
