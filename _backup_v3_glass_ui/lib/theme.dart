import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// UNTAXPOINT "light glass" design tokens.
class AppColors {
  static const ink = Color(0xFF1B1840);
  static const muted = Color(0xFF6E7191);
  static const faint = Color(0xFFA3A6C2);
  static const bg = Color(0xFFF3F4FB);
  static const line = Color(0x141B1840);

  static const violet = Color(0xFF7C5CFF);
  static const indigo = Color(0xFF5B6CFF);
  static const pink = Color(0xFFFF5CA8);
  static const orange = Color(0xFFFF9F5A);
  static const sky = Color(0xFF38BDF8);
  static const teal = Color(0xFF14C8A8);
  static const amber = Color(0xFFFFB020);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFF43F5E);
  static const purple = Color(0xFFA855F7);
}

class AppGradients {
  static const primary = [AppColors.violet, AppColors.pink];
  static const sunset = [AppColors.pink, AppColors.orange];
  static const ocean = [AppColors.sky, AppColors.indigo];
  static const mint = [AppColors.teal, AppColors.sky];
  static const gold = [AppColors.amber, AppColors.orange];
  static const forest = [AppColors.green, AppColors.teal];
  static const berry = [AppColors.purple, AppColors.indigo];
  static const ruby = [AppColors.red, AppColors.orange];
  static const hero = [AppColors.violet, AppColors.pink, AppColors.orange];

  static const all = [primary, ocean, sunset, mint, berry, gold, forest];

  static LinearGradient linear(List<Color> c) =>
      LinearGradient(colors: c, begin: Alignment.topLeft, end: Alignment.bottomRight);

  /// Stable gradient for any text (e.g. a card label), so cards get varied but consistent colors.
  static List<Color> forKey(String key) {
    var h = 0;
    for (final c in key.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return all[h % all.length];
  }

  /// Map a single accent color (used by older call sites) to a matching gradient.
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
    return [c, Color.lerp(c, AppColors.pink, 0.5)!];
  }
}

TextStyle displayStyle(double size, {Color color = AppColors.ink, FontWeight weight = FontWeight.w800}) =>
    GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: weight, color: color, letterSpacing: -0.5, height: 1.1);

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.violet,
    brightness: Brightness.light,
    primary: AppColors.violet,
    secondary: AppColors.pink,
    error: AppColors.red,
    surface: Colors.white,
  ).copyWith(onSurface: AppColors.ink, onSurfaceVariant: AppColors.muted, outline: AppColors.faint, outlineVariant: AppColors.line);

  final text = GoogleFonts.plusJakartaSansTextTheme().apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);
  final radius14 = BorderRadius.circular(14);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    textTheme: text,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Colors.white,
    hoverColor: AppColors.violet.withValues(alpha: 0.05),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 24),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: AppColors.ink,
      titleTextStyle: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.ink),
    ),
    cardTheme: CardThemeData(
      color: Colors.white.withValues(alpha: 0.72),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.9)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: const TextStyle(color: AppColors.muted),
      floatingLabelStyle: const TextStyle(color: AppColors.violet, fontWeight: FontWeight.w600),
      prefixIconColor: AppColors.muted,
      border: OutlineInputBorder(borderRadius: radius14, borderSide: const BorderSide(color: AppColors.line)),
      enabledBorder: OutlineInputBorder(borderRadius: radius14, borderSide: const BorderSide(color: AppColors.line)),
      disabledBorder: OutlineInputBorder(borderRadius: radius14, borderSide: BorderSide(color: AppColors.line.withValues(alpha: 0.04))),
      focusedBorder: OutlineInputBorder(borderRadius: radius14, borderSide: const BorderSide(color: AppColors.violet, width: 1.6)),
      errorBorder: OutlineInputBorder(borderRadius: radius14, borderSide: const BorderSide(color: AppColors.red)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: radius14, borderSide: const BorderSide(color: AppColors.red, width: 1.6)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.violet,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: radius14),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.white.withValues(alpha: 0.6),
        side: const BorderSide(color: AppColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: radius14),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.violet,
        shape: RoundedRectangleBorder(borderRadius: radius14),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: AppColors.muted)),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      titleTextStyle: GoogleFonts.plusJakartaSans(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: AppColors.violet.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.violet,
      unselectedLabelColor: AppColors.muted,
      indicatorColor: AppColors.violet,
      dividerColor: Colors.transparent,
      labelStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.violet : null),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.violet),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(8)),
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

/// Soft, slowly drifting pastel mesh with a glow that follows the mouse.
/// Placed behind every screen (MaterialApp.builder).
class MeshBackground extends StatefulWidget {
  const MeshBackground({super.key, required this.child});
  final Widget child;

  @override
  State<MeshBackground> createState() => _MeshBackgroundState();
}

class _MeshBackgroundState extends State<MeshBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();
  final ValueNotifier<Offset?> _pointer = ValueNotifier(null);

  @override
  void dispose() {
    _c.dispose();
    _pointer.dispose();
    super.dispose();
  }

  Widget _blob(Color color, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color.withValues(alpha: 0.42), color.withValues(alpha: 0.0)]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      opaque: false,
      onHover: (e) => _pointer.value = e.position,
      onExit: (_) => _pointer.value = null,
      child: Stack(fit: StackFit.expand, children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: ColoredBox(
                color: AppColors.bg,
                child: LayoutBuilder(builder: (context, box) {
                  final w = box.maxWidth;
                  final h = box.maxHeight;
                  return AnimatedBuilder(
                    animation: _c,
                    builder: (context, _) {
                      final t = _c.value * 2 * math.pi;
                      Offset p(double ax, double ay, double r, double phase) =>
                          Offset(w * ax + math.cos(t + phase) * r, h * ay + math.sin(t + phase) * r);
                      final blobs = [
                        (p(0.10, 0.05, 60, 0), AppColors.violet, 720.0),
                        (p(0.85, 0.10, 80, 2), AppColors.pink, 620.0),
                        (p(0.70, 0.85, 70, 4), AppColors.sky, 680.0),
                        (p(0.15, 0.90, 50, 1), AppColors.orange, 520.0),
                      ];
                      return Stack(children: [
                        for (final b in blobs)
                          Positioned(left: b.$1.dx - b.$3 / 2, top: b.$1.dy - b.$3 / 2, child: _blob(b.$2, b.$3)),
                      ]);
                    },
                  );
                }),
              ),
            ),
          ),
        ),
        // Cursor spotlight
        Positioned.fill(
          child: IgnorePointer(
            child: ValueListenableBuilder<Offset?>(
              valueListenable: _pointer,
              builder: (context, pos, _) {
                if (pos == null) return const SizedBox.shrink();
                return Stack(children: [
                  Positioned(
                    left: pos.dx - 260,
                    top: pos.dy - 260,
                    child: Container(
                      width: 520,
                      height: 520,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [
                          AppColors.violet.withValues(alpha: 0.10),
                          AppColors.pink.withValues(alpha: 0.04),
                          Colors.transparent,
                        ]),
                      ),
                    ),
                  ),
                ]);
              },
            ),
          ),
        ),
        widget.child,
      ]),
    );
  }
}
