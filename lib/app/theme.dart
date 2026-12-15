import 'package:material_ui/material_ui.dart';

import '../core/constants/business_categories.dart';

abstract final class AppTheme {
  /// Bordo `locale` logosuyla birebir uyumlu ana marka rengi.
  static const Color seedColor = Color(0xFF8E191F);
  static const Color brandCrimson = Color(0xFF8E191F);
  static const Color brandCream = Color(0xFFFAF7F2);

  /// 2. Arayüz — Kurumsal çalışma alanı renkleri.
  static const Color businessSlateDark = Color(0xFF1B212C);
  static const Color businessSurface = Color(0xFFF2F4F7);

  /// 3. Arayüz — Yönetici komuta merkezi renkleri.
  static const Color adminNavyDark = Color(0xFF14182B);
  static const Color adminGold = Color(0xFFC88A19);
  static const Color adminSurface = Color(0xFFF1F3F8);

  // İlan türlerine özel yüksek kontrastlı vurgu renkleri
  static const Color campaignAccent = Color(0xFFC2511A);
  static const Color eventAccent = Color(0xFF5B3FA8);
  static const Color announcementAccent = Color(0xFF0E7490);
  static const Color jobAccent = Color(0xFF1A6E52);

  static Color accentForPostType(PostType type) {
    return switch (type) {
      PostType.campaign => campaignAccent,
      PostType.event => eventAccent,
      PostType.announcement => announcementAccent,
      PostType.job => jobAccent,
    };
  }

  static ThemeData light() => individual();

  /// 1. Arayüz: Locale Bireysel (sıcak krem + bordo).
  static ThemeData individual() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.light,
    );
    final colorScheme = baseScheme.copyWith(
      primary: brandCrimson,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFF9E5E6),
      onPrimaryContainer: const Color(0xFF5E0F14),
      surface: brandCream,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: brandCream,
      appBarBg: Colors.white,
      appBarFg: colorScheme.onSurface,
      cardBorderColor: const Color(0xFFE8E0D8).withValues(alpha: 0.9),
      inputBorderColor: const Color(0xFFDCD2C8),
      tabSelectedColor: colorScheme.primary,
      tabUnselectedColor: colorScheme.onSurfaceVariant,
      tabIndicatorColor: colorScheme.primary,
    );
  }

  /// 2. Arayüz: Locale Kurumsal (koyu antrasit üst bar + slate yüzey + bordo aksan).
  static ThemeData business() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.light,
    );
    final colorScheme = baseScheme.copyWith(
      primary: brandCrimson,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFF9E5E6),
      onPrimaryContainer: const Color(0xFF5E0F14),
      secondary: businessSlateDark,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFE2E7F0),
      onSecondaryContainer: businessSlateDark,
      surface: businessSurface,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: businessSurface,
      appBarBg: businessSlateDark,
      appBarFg: Colors.white,
      cardBorderColor: const Color(0xFFD9DFE7),
      inputBorderColor: const Color(0xFFCBD4DF),
      tabSelectedColor: Colors.white,
      tabUnselectedColor: Colors.white70,
      tabIndicatorColor: const Color(0xFFF6C2C4),
    );
  }

  /// 3. Arayüz: Locale Yönetici (derin lacivert üst bar + altın/bordo vurgu + temiz gri yüzey).
  static ThemeData admin() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: adminNavyDark,
      brightness: Brightness.light,
    );
    final colorScheme = baseScheme.copyWith(
      primary: const Color(0xFF28357A),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE3E7FA),
      onPrimaryContainer: adminNavyDark,
      secondary: adminGold,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFFCF1DA),
      onSecondaryContainer: const Color(0xFF6E4704),
      surface: adminSurface,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: adminSurface,
      appBarBg: adminNavyDark,
      appBarFg: Colors.white,
      cardBorderColor: const Color(0xFFD7DCE8),
      inputBorderColor: const Color(0xFFC5CDDF),
      tabSelectedColor: Colors.white,
      tabUnselectedColor: Colors.white70,
      tabIndicatorColor: const Color(0xFFF5C96A),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBg,
    required Color appBarBg,
    required Color appBarFg,
    required Color cardBorderColor,
    required Color inputBorderColor,
    required Color tabSelectedColor,
    required Color tabUnselectedColor,
    required Color tabIndicatorColor,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        backgroundColor: appBarBg,
        foregroundColor: appBarFg,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: appBarFg,
          letterSpacing: -0.25,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: tabSelectedColor,
        unselectedLabelColor: tabUnselectedColor,
        indicatorColor: tabIndicatorColor,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: cardBorderColor),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        selectedColor: colorScheme.primaryContainer,
        checkmarkColor: colorScheme.primary,
        side: BorderSide(color: inputBorderColor.withValues(alpha: 0.9)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: inputBorderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: inputBorderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        height: 70,
        indicatorColor: colorScheme.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
