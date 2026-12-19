import 'package:material_ui/material_ui.dart';

/// هویت بصری حساب‌دار: سبزآبی عمیق، طلایی گرم و کارت‌های نرم.
class AppColors {
  AppColors._();

  static const Color brand = Color(0xFF0E7C72);
  static const Color brandDark = Color(0xFF0A5B54);
  static const Color brandLight = Color(0xFF3DB8AA);
  static const Color gold = Color(0xFFD9A441);
  static const Color income = Color(0xFF159A6A);
  static const Color expense = Color(0xFFE05A4E);
  static const Color warning = Color(0xFFE8962E);
  static const Color danger = Color(0xFFD9433A);

  static const LightScheme lightScheme = LightScheme();
  static const DarkScheme darkScheme = DarkScheme();
}

class LightScheme {
  const LightScheme();
  final Color background = const Color(0xFFF4F6F3);
  final Color card = Colors.white;
  final Color textPrimary = const Color(0xFF132220);
  final Color textSecondary = const Color(0xFF6B7A77);
  final Color border = const Color(0xFFE4EAE6);
  final Color chip = const Color(0xFFEDF2EF);
}

class DarkScheme {
  const DarkScheme();
  final Color background = const Color(0xFF0B1211);
  final Color card = const Color(0xFF14201E);
  final Color textPrimary = const Color(0xFFF0F5F3);
  final Color textSecondary = const Color(0xFF9AA9A5);
  final Color border = const Color(0xFF24332F);
  final Color chip = const Color(0xFF1D2C29);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? const Color(0xFF4FC7B8) : AppColors.brand,
      onPrimary: isDark ? const Color(0xFF05201C) : Colors.white,
      secondary: AppColors.gold,
      onSecondary: const Color(0xFF2A1B00),
      surface: isDark ? AppColors.darkScheme.card : Colors.white,
      onSurface: isDark ? AppColors.darkScheme.textPrimary : AppColors.lightScheme.textPrimary,
      error: AppColors.danger,
      outlineVariant: isDark ? AppColors.darkScheme.border : AppColors.lightScheme.border,
    );

    final baseText = Typography.material2021(platform: TargetPlatform.android)
        .black
        .apply(
          fontFamily: 'Vazirmatn',
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        );

    final textTheme = baseText.copyWith(
      displayLarge: baseText.displayLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0),
      displayMedium: baseText.displayMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0),
      headlineLarge: baseText.headlineLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0),
      headlineMedium: baseText.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0),
      headlineSmall: baseText.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0),
      titleLarge: baseText.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0),
      titleMedium: baseText.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0),
      titleSmall: baseText.titleSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0),
      bodyLarge: baseText.bodyLarge?.copyWith(letterSpacing: 0, height: 1.55),
      bodyMedium: baseText.bodyMedium?.copyWith(letterSpacing: 0, height: 1.55),
      bodySmall: baseText.bodySmall?.copyWith(letterSpacing: 0, height: 1.5),
      labelLarge: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0),
      labelMedium: baseText.labelMedium?.copyWith(fontWeight: FontWeight.w500, letterSpacing: 0),
      labelSmall: baseText.labelSmall?.copyWith(letterSpacing: 0),
    );

    final background = isDark ? AppColors.darkScheme.background : AppColors.lightScheme.background;
    final card = isDark ? AppColors.darkScheme.card : Colors.white;
    final border = isDark ? AppColors.darkScheme.border : AppColors.lightScheme.border;
    final secondaryText = isDark ? AppColors.darkScheme.textSecondary : AppColors.lightScheme.textSecondary;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Vazirmatn',
      scaffoldBackgroundColor: background,
      canvasColor: background,
      splashFactory: InkSparkle.splashFactory,
      textTheme: textTheme,
      dividerColor: border,
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: border.withValues(alpha: 0.7)),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1A2825) : const Color(0xFFF3F6F4),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: textTheme.bodyMedium?.copyWith(color: secondaryText.withValues(alpha: 0.8)),
        labelStyle: textTheme.bodyMedium?.copyWith(color: secondaryText),
        prefixIconColor: secondaryText,
        suffixIconColor: secondaryText,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: border.withValues(alpha: 0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 52),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? const Color(0xFF101A18) : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: isDark ? const Color(0xFF1E3A35) : const Color(0xFFDDF1ED),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => textTheme.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? scheme.primary : secondaryText,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected) ? scheme.primary : secondaryText,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        // بدون سایه تا در همهٔ حالت‌ها ظاهری تمیز و تخت داشته باشد.
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFFE8F1EF) : const Color(0xFF1B2B28),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? const Color(0xFF132220) : Colors.white,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: secondaryText),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? AppColors.darkScheme.chip : AppColors.lightScheme.chip,
        selectedColor: scheme.primary.withValues(alpha: isDark ? 0.28 : 0.14),
        side: BorderSide.none,
        labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge?.copyWith(fontSize: 14)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primary.withValues(alpha: 0.12),
        linearMinHeight: 8,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        iconColor: scheme.onSurface,
        titleTextStyle: textTheme.titleSmall?.copyWith(color: scheme.onSurface),
        subtitleTextStyle: textTheme.bodySmall?.copyWith(color: secondaryText),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? scheme.onPrimary : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? scheme.primary : null,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFFE8F1EF) : const Color(0xFF1B2B28),
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: isDark ? const Color(0xFF132220) : Colors.white,
        ),
      ),
    );
  }
}

extension ThemeX on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get texts => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get secondaryText =>
      isDark ? AppColors.darkScheme.textSecondary : AppColors.lightScheme.textSecondary;
  Color get cardColor => isDark ? AppColors.darkScheme.card : Colors.white;
  Color get softBorder => isDark ? AppColors.darkScheme.border : AppColors.lightScheme.border;
  Color get chipColor => isDark ? AppColors.darkScheme.chip : AppColors.lightScheme.chip;
}
