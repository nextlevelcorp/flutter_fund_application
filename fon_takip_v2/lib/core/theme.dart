import 'package:flutter/material.dart';

/// Sade, tek renkli tema: siyah/beyaz zemin, renk yalnızca veride
/// (kâr-zarar ve grafik serileri).
abstract final class AppTheme {
  static const font = 'Inter';

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ColorScheme _scheme(Brightness b) {
    final dark = b == Brightness.dark;
    final base = ColorScheme.fromSeed(
      seedColor: const Color(0xFF18181B),
      brightness: b,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
    );
    return dark
        ? base.copyWith(
            primary: const Color(0xFFFAFAFA),
            onPrimary: const Color(0xFF0A0A0B),
            surface: const Color(0xFF0A0A0B),
            onSurface: const Color(0xFFF4F4F5),
            onSurfaceVariant: const Color(0xFF8E8E96),
            surfaceContainerLowest: const Color(0xFF0E0E10),
            surfaceContainerLow: const Color(0xFF141416),
            surfaceContainer: const Color(0xFF18181B),
            surfaceContainerHigh: const Color(0xFF202024),
            surfaceContainerHighest: const Color(0xFF27272A),
            outline: const Color(0xFF52525B),
            outlineVariant: const Color(0xFF232327),
          )
        : base.copyWith(
            primary: const Color(0xFF0A0A0B),
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: const Color(0xFF0A0A0B),
            onSurfaceVariant: const Color(0xFF71717A),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFF7F7F8),
            surfaceContainer: const Color(0xFFF2F2F3),
            surfaceContainerHigh: const Color(0xFFECECEE),
            surfaceContainerHighest: const Color(0xFFE4E4E7),
            outline: const Color(0xFFA1A1AA),
            outlineVariant: const Color(0xFFEDEDF0),
          );
  }

  static ThemeData _build(Brightness b) {
    final scheme = _scheme(b);
    final base = ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      fontFamily: font,
    );
    final text = base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: text.copyWith(
        displaySmall: text.displaySmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -1.2,
        ),
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
        ),
        titleLarge: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        titleMedium: text.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          fontFamily: font,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
          letterSpacing: -0.6,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.onSurface, width: 1.2),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.onSurface,
        labelStyle: TextStyle(
          fontFamily: font,
          color: scheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: font,
          color: scheme.surface,
          fontWeight: FontWeight.w600,
        ),
        checkmarkColor: scheme.surface,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: font,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: const StadiumBorder(),
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.surfaceContainerHighest),
          textStyle: const TextStyle(
            fontFamily: font,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.onSurface,
        foregroundColor: scheme.surface,
        elevation: 2,
        shape: const CircleBorder(),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.onSurface,
          selectedForegroundColor: scheme.surface,
          side: BorderSide(color: scheme.surfaceContainerHighest),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.surfaceContainerHighest,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.surfaceContainer,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: font,
            fontSize: 11.5,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: s.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 23,
            color: s.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.surfaceContainer,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.onSurface,
        contentTextStyle: TextStyle(fontFamily: font, color: scheme.surface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        iconColor: scheme.onSurfaceVariant,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.onSurface,
        linearTrackColor: scheme.surfaceContainer,
      ),
    );
  }
}

/// Karşılaştırma ve dağılım grafiklerindeki seri renkleri.
abstract final class SeriesColors {
  static const gold = Color(0xFFD99A06);
  static const bist = Color(0xFFDB2777);
  static const usd = Color(0xFF16A34A);
  static const eur = Color(0xFF2563EB);
}
