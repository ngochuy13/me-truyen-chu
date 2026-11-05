import 'package:flutter/material.dart';

import '../../services/json.dart';
import 'reader_font.dart';
import 'reader_theme.dart';

export 'reader_font.dart';
export 'reader_theme.dart';

/// Khoảng cỡ chữ và giãn dòng cho phép.
const kReaderFontMin = 14.0;
const kReaderFontMax = 30.0;
const kReaderLineHeightMin = 1.3;
const kReaderLineHeightMax = 2.4;

/// Lề trái/phải của cột chữ (px).
const kReaderPaddingMin = 8.0;
const kReaderPaddingMax = 48.0;
const kReaderPaddingDefault = 22.0;

/// Khoảng trống giữa hai đoạn văn (px).
const kReaderParagraphGapMin = 0.0;
const kReaderParagraphGapMax = 40.0;
const kReaderParagraphGapDefault = 18.0;

/// Độ sáng trong trình đọc — phủ một lớp tối lên trang, 1 = không phủ. Chặn
/// dưới để không lỡ tay kéo về đen kịt rồi không thấy gì mà kéo lại.
const kReaderBrightnessMin = 0.3;
const kReaderBrightnessMax = 1.0;

/// Tốc độ tự cuộn (px/giây).
const kAutoScrollSpeedMin = 10.0;
const kAutoScrollSpeedMax = 150.0;
const kAutoScrollSpeedDefault = 40.0;

/// Tuỳ chọn hiển thị của trình đọc.
///
/// Giữ **id** của nền/font chứ không giữ chỉ số trong bảng: chèn thêm một tông
/// màu là mọi chỉ số đã lưu lệch hết, còn id thì không.
@immutable
class ReaderSettings {
  final double fontSize;
  final double lineHeight;
  final String themeId;
  final String fontId;

  /// Lề trái/phải của cột chữ.
  final double horizontalPadding;

  /// Khoảng trống dưới mỗi đoạn văn.
  final double paragraphGap;

  /// Căn đều hai bên thay vì căn trái.
  final bool justify;

  /// Độ sáng của trang đọc ([kReaderBrightnessMin]..1).
  final double brightness;

  /// Giữ màn hình không tự tắt khi đang mở trình đọc.
  final bool keepScreenOn;

  /// Chạm mép trái/phải để lật lên/xuống một màn, giữa để ẩn/hiện thanh công cụ.
  final bool tapToPage;

  /// Tốc độ tự cuộn (px/giây).
  final double autoScrollSpeed;

  const ReaderSettings({
    required this.fontSize,
    required this.lineHeight,
    required this.themeId,
    required this.fontId,
    this.horizontalPadding = kReaderPaddingDefault,
    this.paragraphGap = kReaderParagraphGapDefault,
    this.justify = false,
    this.brightness = kReaderBrightnessMax,
    this.keepScreenOn = true,
    this.tapToPage = false,
    this.autoScrollSpeed = kAutoScrollSpeedDefault,
  });

  /// Đọc từ một map (khoá đã lưu hoặc gói sao lưu). Khoá nào thiếu/hỏng thì
  /// lấy của [fallback], số ngoài khoảng thì kẹp về ngưỡng.
  factory ReaderSettings.fromJson(
    Map<String, Object?> m, {
    required ReaderSettings fallback,
  }) {
    double num(String k, double or, double min, double max) =>
        Json.decimal(m[k], or: or).clamp(min, max).toDouble();
    bool flag(String k, bool or) {
      final v = m[k];
      return v is bool ? v : or;
    }

    final f = fallback;
    return ReaderSettings(
      fontSize: num('fontSize', f.fontSize, kReaderFontMin, kReaderFontMax),
      lineHeight: num(
        'lineHeight',
        f.lineHeight,
        kReaderLineHeightMin,
        kReaderLineHeightMax,
      ),
      themeId: Json.text(m['themeId'], or: f.themeId),
      fontId: Json.text(m['fontId'], or: f.fontId),
      horizontalPadding: num(
        'horizontalPadding',
        f.horizontalPadding,
        kReaderPaddingMin,
        kReaderPaddingMax,
      ),
      paragraphGap: num(
        'paragraphGap',
        f.paragraphGap,
        kReaderParagraphGapMin,
        kReaderParagraphGapMax,
      ),
      justify: flag('justify', f.justify),
      brightness: num(
        'brightness',
        f.brightness,
        kReaderBrightnessMin,
        kReaderBrightnessMax,
      ),
      keepScreenOn: flag('keepScreenOn', f.keepScreenOn),
      tapToPage: flag('tapToPage', f.tapToPage),
      autoScrollSpeed: num(
        'autoScrollSpeed',
        f.autoScrollSpeed,
        kAutoScrollSpeedMin,
        kAutoScrollSpeedMax,
      ),
    );
  }

  Map<String, Object> toJson() => {
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'themeId': themeId,
    'fontId': fontId,
    'horizontalPadding': horizontalPadding,
    'paragraphGap': paragraphGap,
    'justify': justify,
    'brightness': brightness,
    'keepScreenOn': keepScreenOn,
    'tapToPage': tapToPage,
    'autoScrollSpeed': autoScrollSpeed,
  };

  ReaderTheme get theme => readerThemeById(themeId);
  ReaderFont get font => readerFontById(fontId);

  /// Kiểu chữ cho một đoạn văn.
  TextStyle get paragraphStyle => font.apply(
    TextStyle(fontSize: fontSize, color: theme.text, height: lineHeight),
  );

  /// Căn lề của đoạn văn.
  TextAlign get paragraphAlign => justify ? TextAlign.justify : TextAlign.start;

  /// Kiểu chữ cho tên chương.
  TextStyle get titleStyle => font.apply(
    TextStyle(
      fontSize: fontSize + 4,
      color: theme.text,
      height: 1.3,
      fontWeight: FontWeight.w800,
    ),
  );

  /// Chữ ký bố cục: đổi một trong những thứ này là chữ ngắt dòng khác đi, chỗ
  /// đọc dở tính theo pixel không còn trỏ đúng đoạn văn nữa. Lề đã nằm sẵn
  /// trong [width] (bề ngang cột chữ trừ lề).
  String layoutSignature(double width) =>
      '$fontId|$fontSize|$lineHeight|$paragraphGap|$justify|'
      '${width.toStringAsFixed(1)}';

  @override
  bool operator ==(Object other) =>
      other is ReaderSettings &&
      other.fontSize == fontSize &&
      other.lineHeight == lineHeight &&
      other.themeId == themeId &&
      other.fontId == fontId &&
      other.horizontalPadding == horizontalPadding &&
      other.paragraphGap == paragraphGap &&
      other.justify == justify &&
      other.brightness == brightness &&
      other.keepScreenOn == keepScreenOn &&
      other.tapToPage == tapToPage &&
      other.autoScrollSpeed == autoScrollSpeed;

  @override
  int get hashCode => Object.hash(
    fontSize,
    lineHeight,
    themeId,
    fontId,
    horizontalPadding,
    paragraphGap,
    justify,
    brightness,
    keepScreenOn,
    tapToPage,
    autoScrollSpeed,
  );

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    String? themeId,
    String? fontId,
    double? horizontalPadding,
    double? paragraphGap,
    bool? justify,
    double? brightness,
    bool? keepScreenOn,
    bool? tapToPage,
    double? autoScrollSpeed,
  }) => ReaderSettings(
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    themeId: themeId ?? this.themeId,
    fontId: fontId ?? this.fontId,
    horizontalPadding: horizontalPadding ?? this.horizontalPadding,
    paragraphGap: paragraphGap ?? this.paragraphGap,
    justify: justify ?? this.justify,
    brightness: brightness ?? this.brightness,
    keepScreenOn: keepScreenOn ?? this.keepScreenOn,
    tapToPage: tapToPage ?? this.tapToPage,
    autoScrollSpeed: autoScrollSpeed ?? this.autoScrollSpeed,
  );
}
