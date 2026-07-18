import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Hệ thống giao diện "Aurora Glass" (lấy cảm hứng từ Autonomous Intern):
/// nền aurora desaturated dịu, bề mặt kính mờ (blur mạnh), accent indigo→violet,
/// nút bo tròn viên thuốc, typography Be Vietnam Pro (hỗ trợ tiếng Việt tốt).
class AppTheme {
  AppTheme._();

  /// Màu thương hiệu — indigo.
  static const Color _seed = Color(0xFF6366F1);

  /// Gradient thương hiệu (indigo sáng → indigo → violet) cho hero, logo, nút.
  static const List<Color> brandColors = [
    Color(0xFF818CF8),
    Color(0xFF6366F1),
    Color(0xFF8B5CF6),
  ];

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: brandColors,
  );

  /// Accent "Pro" xanh dương → cyan — cho trạng thái được chọn / nổi bật.
  static const List<Color> proColors = [
    Color(0xFF2563EB),
    Color(0xFF06B6D4),
  ];

  static const LinearGradient proGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: proColors,
  );

  /// Các đốm màu nền aurora — xanh / mauve / slate desaturated, rất dịu.
  static const List<Color> blobColors = [
    Color(0xFF96AFD2), // xanh mờ
    Color(0xFFC8B4CD), // mauve
    Color(0xFFA5A5C8), // slate-violet
  ];

  // ----- Màu trạng thái (badge / chấm) — đồng bộ với hệ Intern -----

  /// Nền + chữ cho badge theo tông (success/info/warning/danger).
  static const Color successFg = Color(0xFF15803D);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color infoFg = Color(0xFF1D4ED8);
  static const Color infoBg = Color(0xFFDBEAFE);
  static const Color warningFg = Color(0xFFB45309);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color dangerFg = Color(0xFFB91C1C);
  static const Color dangerBg = Color(0xFFFEF2F2);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: scheme.surface,
    );

    final textTheme = GoogleFonts.beVietnamProTextTheme(base.textTheme)
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 20,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: scheme.surfaceContainerHighest,
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      // Nút chính bo tròn viên thuốc (pill) — chữ ký của hệ Intern.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          shape: const StadiumBorder(),
          textStyle: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          shape: const StadiumBorder(),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        elevation: 3,
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.4),
        space: 1,
      ),
    );
  }

  /// Font chữ serif dùng cho trình đọc (cảm giác đọc sách).
  static TextStyle readerFont({
    required double fontSize,
    required Color color,
    double height = 1.75,
  }) {
    return GoogleFonts.notoSerif(
      fontSize: fontSize,
      color: color,
      height: height,
    );
  }
}
