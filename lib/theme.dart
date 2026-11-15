import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// UNTAXPOINT admin – clean, professional design tokens.
/// Neutral surfaces, one indigo accent, flat cards with hairline borders.
class AppColors {
  static const ink = Color(0xFF111827); // primary text
  static const muted = Color(0xFF6B7280); // secondary text
  static const faint = Color(0xFF9CA3AF); // tertiary text / disabled
  static const bg = Color(0xFFF5F6F8); // page background
  static const line = Color(0xFFE5E7EB); // borders & dividers
  static const subtle = Color(0xFFF3F4F6); // hover / chips
  static const surface = Colors.white;

  /// Brand accent (kept under the old name so every screen picks it up).
  static const violet = Color(0xFF4F46E5);
  static const indigo = Color(0xFF4338CA);
  static const pink = Color(0xFFDB2777);
  static const orange = Color(0xFFEA580C);
  static const sky = Color(0xFF0284C7);
  static const teal = Color(0xFF0D9488);
  static const amber = Color(0xFFD97706);
  static const green = Color(0xFF16A34A);
  static const red = Color(0xFFDC2626);
  static const purple = Color(0xFF7C3AED);
}

/// Accent palettes. Each entry is a single solid colour (two equal stops),
/// so widgets that used to draw gradients now draw flat colour.
class AppGradients {
  static const primary = [AppColors.violet, AppColors.violet];
  static const sunset = [AppColors.orange, AppColors.orange];
  static const ocean = [AppColors.sky, AppColors.sky];
  static const mint = [AppColors.teal, AppColors.teal];
  static const gold = [AppColors.amber, AppColors.amber];
  static const forest = [AppColors.green, AppColors.green];
  static const berry = [AppColors.purple, AppColors.purple];
  static const ruby = [AppColors.red, AppColors.red];
  static const hero = [AppColors.violet, AppColors.violet];

  static const all = [primary, ocean, mint, berry, gold, forest];

  static LinearGradient linear(List<Color> c) =>
      LinearGradient(colors: c, begin: Alignment.topLeft, end: Alignment.bottomRight);

  /// Stable accent for any text (e.g. an event title).
  static List<Color> forKey(String key) {
    var h = 0;
    for (final c in key.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return all[h % all.length];
  }

  /// Map a single accent colour (used by older call sites) to a palette entry.
  static List<Color>? forColor(Color? c) {
    if (c == null) return null;
    switch (c.toARGB32()) {
      case 0xFF1B873F:
        return forest;
      case 0xFF6E4BC9:
        return berry;
      case 0xFFB26A00:
        return gold;
      case 0xFF0B6BCB:
        return ocean;
      case 0xFFC62828:
        return ruby;
    }
    return [c, c];
  }
}

/// Headings. Weights above w700 are capped for a calmer look.
TextStyle displayStyle(double size, {Color color = AppColors.ink, FontWeight weight = FontWeight.w700}) => GoogleFonts.inter(
      fontSize: size,
      fontWeight: weight.value > FontWeight.w700.value ? FontWeight.w700 : weight,
      color: color,
      letterSpacing: size >= 24 ? -0.4 : -0.2,
      height: 1.2,
    );

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.violet,
    brightness: Brightness.light,
    primary: AppColors.violet,
    secondary: AppColors.indigo,
    error: AppColors.red,
    surface: Colors.white,
  ).copyWith(
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    outline: AppColors.line,
    outlineVariant: AppColors.line,
    surfaceContainerHighest: AppColors.subtle,
  );

  final text = GoogleFonts.interTextTheme().apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);
  final r8 = BorderRadius.circular(8);
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: r8, borderSide: BorderSide(color: c, width: w));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    textTheme: text,
    scaffoldBackgroundColor: AppColors.bg,
    canvasColor: Colors.white,
    hoverColor: AppColors.subtle,
    splashFactory: NoSplash.splashFactory,
    visualDensity: VisualDensity.standard,
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 24),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: const Border(bottom: BorderSide(color: AppColors.line)),
      foregroundColor: AppColors.ink,
      titleTextStyle: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: AppColors.line)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
      floatingLabelStyle: const TextStyle(color: AppColors.violet, fontWeight: FontWeight.w500),
      hintStyle: const TextStyle(color: AppColors.faint),
      prefixIconColor: AppColors.muted,
      suffixIconColor: AppColors.muted,
      border: border(AppColors.line),
      enabledBorder: border(const Color(0xFFD1D5DB)),
      disabledBorder: border(AppColors.line),
      focusedBorder: border(AppColors.violet, 1.5),
      errorBorder: border(AppColors.red),
      focusedErrorBorder: border(AppColors.red, 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.violet,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: r8),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFD1D5DB)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: r8),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.violet,
        shape: RoundedRectangleBorder(borderRadius: r8),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: AppColors.muted, shape: RoundedRectangleBorder(borderRadius: r8)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.subtle,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      labelStyle: const TextStyle(fontSize: 12.5, color: AppColors.ink),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      titleTextStyle: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.ink),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(borderRadius: r8, side: const BorderSide(color: AppColors.line)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: r8),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.violet,
      unselectedLabelColor: AppColors.muted,
      indicatorColor: AppColors.violet,
      dividerColor: AppColors.line,
      labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.violet : null),
    ),
    checkboxTheme: CheckboxThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.violet),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(6)),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.fuchsia: FadeUpwardsPageTransitionsBuilder(),
    }),
  );
}

/// Plain page background (kept as a widget so MaterialApp.builder stays the same).
class MeshBackground extends StatelessWidget {
  const MeshBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(color: AppColors.bg, child: child);
}
