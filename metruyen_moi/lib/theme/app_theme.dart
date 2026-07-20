import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Hệ giao diện "Grid" — macOS desktop bình tĩnh, phẳng, gần như borderless.
///
/// Nguyên tắc: phân tách bằng **shadow mềm + hairline 1px** (không viền đậm),
/// bề mặt trắng/than chì rất nhạt, accent xanh `#2F5BEA`, bo góc thang macOS
/// (nút 8 · card 12 · menu 6), system font. Sáng & tối luôn song hành — mọi
/// màu resolve từ token trong [AppPalette], không hardcode ở call site.
class AppTheme {
  AppTheme._();

  // ----- Token compat (giữ tên cũ, ánh xạ sang tông Grid calm) -----
  // Logo & vài chỗ điểm nhấn còn tham chiếu; cho về accent dịu thay vì gradient
  // rực rỡ kiểu Aurora cũ.
  static const List<Color> brandColors = [
    Color(0xFF5C7CF0),
    Color(0xFF2F5BEA),
    Color(0xFF3550C8),
  ];

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: brandColors,
  );

  /// Đốm nền — để rất mờ, gần như không thấy (triết lý "calm, phẳng").
  static const List<Color> blobColors = [
    Color(0xFFDDE4F6),
    Color(0xFFE9E9E7),
    Color(0xFFE4E7F2),
  ];

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final p = AppPalette(brightness);
    final scheme = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: brightness,
    ).copyWith(
      primary: p.accent,
      onPrimary: Colors.white,
      primaryContainer: p.accentWash,
      onPrimaryContainer: p.accentOnSurface,
      secondary: p.accentOnSurface,
      surface: p.windowBg,
      onSurface: p.textPrimary,
      surfaceContainerLowest: p.windowBg,
      surfaceContainerLow: p.cardBg,
      surfaceContainer: p.cardBg,
      surfaceContainerHigh: p.cardBgHover,
      surfaceContainerHighest: p.cardBgHover,
      onSurfaceVariant: p.textSecondary,
      outline: p.textFaint,
      outlineVariant: p.divider,
    );

    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: scheme.surface,
    );

    final textTheme = _textTheme(base.textTheme, p);
    const shrink = MaterialTapTargetSize.shrinkWrap;

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: p.windowBg,
      // Top bar phẳng, không fill/blur đậm — chỉ là hàng nội dung trên pane.
      appBarTheme: AppBarTheme(
        backgroundColor: p.windowBg,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      // Card nội dung: fill nhạt, bo 12, không viền — nổi bằng hairline + shadow.
      cardTheme: CardThemeData(
        elevation: 0,
        color: p.cardBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: p.divider),
        ),
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        side: BorderSide.none,
        backgroundColor: p.cardBg,
        selectedColor: p.accent,
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.cardBg,
        hintStyle: textTheme.bodyMedium?.copyWith(color: p.textFaint),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: p.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
      ),
      // Nút macOS: bo 8 (không stadium), gọn, shrinkWrap để không trôi trong hộp 48.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          tapTargetSize: shrink,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          tapTargetSize: shrink,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          side: BorderSide(color: p.divider),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          tapTargetSize: shrink,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: textTheme.labelLarge,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.windowBg,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: p.divider),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.panelBg,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.accentWash,
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelSmall),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.panelBg,
        indicatorColor: p.accentWash,
        selectedIconTheme: IconThemeData(color: p.accentOnSurface),
        selectedLabelTextStyle:
            textTheme.labelMedium?.copyWith(color: p.accentOnSurface),
        unselectedLabelTextStyle: textTheme.labelMedium,
      ),
      dividerTheme: DividerThemeData(color: p.divider, space: 1, thickness: 1),
    );
  }

  /// Thang chữ theo guide (system font, heading w600). Base là font hệ thống
  /// (SF Pro / Roboto) — hỗ trợ tiếng Việt tốt, khỏi tải font qua mạng.
  static TextTheme _textTheme(TextTheme base, AppPalette p) {
    TextStyle h(double size) => TextStyle(
        fontSize: size, fontWeight: FontWeight.w600, color: p.textPrimary);
    TextStyle b(double size, {Color? color}) => TextStyle(
        fontSize: size, fontWeight: FontWeight.w400, color: color ?? p.textPrimary);
    return base
        .copyWith(
          headlineSmall: h(25),
          titleLarge: h(22),
          titleMedium: h(17),
          titleSmall: h(14.5),
          bodyLarge: b(16.5),
          bodyMedium: b(15),
          bodySmall: b(13.5, color: p.textSecondary),
          labelLarge: h(14.5),
          labelMedium: h(13),
          labelSmall: h(12),
        )
        .apply(bodyColor: p.textPrimary, displayColor: p.textPrimary);
  }

  /// Font serif cho trình đọc (cảm giác đọc sách) — giữ nguyên.
  static TextStyle readerFont({
    required double fontSize,
    required Color color,
    double height = 1.75,
  }) {
    return GoogleFonts.notoSerif(fontSize: fontSize, color: color, height: height);
  }
}

/// Bảng màu Grid resolve theo brightness. Light = giấy trắng ấm + mực gần đen;
/// Dark = than chì sâu + mực trắng ngà. Không nơi nào gõ lại hex.
class AppPalette {
  final Brightness brightness;
  const AppPalette(this.brightness);

  bool get _d => brightness == Brightness.dark;
  Color _p(Color light, Color dark) => _d ? dark : light;

  Color get windowBg => _p(const Color(0xFFFFFFFF), const Color(0xFF0A0A0A));
  Color get panelBg => _p(const Color(0xFFF9F9F8), const Color(0xFF141414));
  Color get cardBg => _p(const Color(0xFFF3F3F2), const Color(0xFF1E1E1E));
  Color get cardBgHover => _p(const Color(0xFFECECEA), const Color(0xFF252525));
  Color get divider => _p(const Color(0x14000000), const Color(0x1FFFFFFF));

  Color get accent => const Color(0xFF2F5BEA);
  Color get accentOnSurface => _p(const Color(0xFF2F5BEA), const Color(0xFF6E8BFF));
  Color get accentWash => _p(const Color(0xFFE7ECFD), const Color(0xFF1B2540));

  Color get textPrimary => _p(const Color(0xFF1A1A18), const Color(0xFFF5F5F5));
  Color get textSecondary => _p(const Color(0xFF62615B), const Color(0xFFA8A8A2));
  Color get textFaint => _p(const Color(0xFF8E8D86), const Color(0xFF6E6E68));
}
