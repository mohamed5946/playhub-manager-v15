/// هوية Apple HIG Dark — ألوان Apple فقط، بدون أي أزرق/سماوي.
/// خلفية سوداء مسطّحة، أخضر نظام #30D158 هو اللون الوحيد المميّز.
library;

import 'package:flutter/material.dart';

class AppColors {
  // Apple backgrounds (dark mode) — flat black base
  static const bg = Color(0xFF000000); // systemBackground
  static const bgSecondary = Color(0xFF1C1C1E); // secondarySystemBackground
  static const bgTertiary = Color(0xFF2C2C2E); // tertiarySystemBackground
  static const surface = Color(0xFF1C1C1E);
  static const surfaceLight = Color(0xFF2C2C2E);

  // Apple systemGreen (dark) — the single accent
  static const accent = Color(0xFF30D158);
  static const green = Color(0xFF30D158);

  // Apple text
  static const textPrimary = Color(0xFFFFFFFF); // label
  static const textMuted = Color(0x99EBEBF5); // secondaryLabel rgba(235,235,245,0.6)
  static const systemGray = Color(0xFF8E8E93);
  static const separator = Color(0xFF38383A);

  // Apple status colors (dark values)
  static const success = Color(0xFF30D158); // available
  static const running = Color(0xFFFF9F0A); // systemOrange
  static const warning = Color(0xFFFF9F0A); // systemOrange
  static const danger = Color(0xFFFF453A); // systemRed
  static const paused = Color(0xFFFFD60A); // systemYellow
  static const maintenance = Color(0xFFFF453A); // systemRed

  // Glass tokens (Apple frosted glass / Liquid Glass)
  static const glassFill = Color(0x14FFFFFF); // white 8%
  static const glassBorder = Color(0x24FFFFFF); // white 14%
  static const glassTopEdge = Color(0x38FFFFFF); // white 22%
}

ThemeData buildAppTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.accent,
      secondary: AppColors.accent,
      surface: AppColors.surface,
      error: AppColors.danger,
      onPrimary: Color(0xFFFFFFFF),
      onSurface: AppColors.textPrimary,
    ),
    textTheme: base.textTheme
        .apply(
          bodyColor: AppColors.textPrimary,
          displayColor: AppColors.textPrimary,
          fontFamily: 'Cairo',
          fontFamilyFallback: const ['Segoe UI', 'Tahoma'],
        )
        .copyWith(
          displayLarge: base.textTheme.displayLarge?.copyWith(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
          headlineLarge: base.textTheme.headlineLarge?.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
          headlineMedium: base.textTheme.headlineMedium?.copyWith(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
          headlineSmall: base.textTheme.headlineSmall?.copyWith(
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 17),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 16),
          labelLarge: base.textTheme.labelLarge?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        fontFamily: 'Cairo',
      ),
    ),
    cardTheme: CardTheme(
      color: AppColors.glassFill,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.glassBorder),
      ),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: const Color(0xEB1C1C1E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.glassBorder),
      ),
      titleTextStyle: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        fontFamily: 'Cairo',
      ),
      contentTextStyle: const TextStyle(
        fontSize: 16,
        color: AppColors.textPrimary,
        fontFamily: 'Cairo',
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.glassFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.glassBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.glassBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.accent, width: 2),
      ),
      labelStyle: const TextStyle(color: AppColors.textMuted, fontSize: 16),
      hintStyle: TextStyle(color: AppColors.textMuted.withOpacity(0.6)),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        elevation: 6,
        shadowColor: AppColors.accent.withOpacity(0.45),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.glassBorder),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.accent),
    ),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: AppColors.accent.withOpacity(0.25),
      backgroundColor: AppColors.glassFill,
      labelStyle: const TextStyle(color: AppColors.textPrimary),
      side: const BorderSide(color: AppColors.glassBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.accent.withOpacity(0.25)
                : AppColors.glassFill),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.accent
                : AppColors.textPrimary),
        side: WidgetStateProperty.all(
            const BorderSide(color: AppColors.glassBorder)),
        shape: WidgetStateProperty.all(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14))),
      ),
    ),
    tabBarTheme: const TabBarTheme(
      indicatorColor: AppColors.accent,
      labelColor: AppColors.textPrimary,
      unselectedLabelColor: AppColors.textMuted,
      labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      unselectedLabelStyle: TextStyle(fontSize: 16),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.systemGray),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? AppColors.accent
              : AppColors.bgTertiary),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.accent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.bgSecondary,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentTextStyle: const TextStyle(
          fontSize: 16, color: AppColors.textPrimary),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.separator,
      thickness: 1,
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      selectedIconTheme: IconThemeData(color: AppColors.accent, size: 26),
      unselectedIconTheme:
          IconThemeData(color: AppColors.textMuted, size: 24),
      selectedLabelTextStyle:
          TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700),
      unselectedLabelTextStyle: TextStyle(color: AppColors.textMuted),
      labelType: NavigationRailLabelType.all,
      indicatorColor: Color(0x4030D158),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      // حركة تنقل ناعمة مقصودة لكل الشاشات (القسم 15.1)
      TargetPlatform.windows: _SoftSlideTransitionsBuilder(),
      TargetPlatform.linux: _SoftSlideTransitionsBuilder(),
      TargetPlatform.macOS: _SoftSlideTransitionsBuilder(),
    }),
  );
}

class _SoftSlideTransitionsBuilder extends PageTransitionsBuilder {
  const _SoftSlideTransitionsBuilder();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(-0.04, 0), end: Offset.zero)
            .animate(curved),
        child: child,
      ),
    );
  }
}

/// خلفية التطبيق: أسود مسطّح (Apple systemBackground) مع لمعة رمادية
/// محايدة خفيفة جدًا في الأعلى — بلا أي لون أو تدرج أزرق.
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.bg,
      child: Stack(
        children: [
          Positioned(
            top: -180,
            right: -120,
            child: Container(
              width: 520,
              height: 520,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withOpacity(0.04),
                    Colors.white.withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}
