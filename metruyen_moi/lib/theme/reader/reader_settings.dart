import 'package:flutter/material.dart';

import 'reader_font.dart';
import 'reader_theme.dart';

export 'reader_font.dart';
export 'reader_theme.dart';

/// Khoảng cỡ chữ và giãn dòng cho phép.
const kReaderFontMin = 14.0;
const kReaderFontMax = 30.0;
const kReaderLineHeightMin = 1.3;
const kReaderLineHeightMax = 2.4;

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

  const ReaderSettings({
    required this.fontSize,
    required this.lineHeight,
    required this.themeId,
    required this.fontId,
  });

  ReaderTheme get theme => readerThemeById(themeId);
  ReaderFont get font => readerFontById(fontId);

  /// Kiểu chữ cho một đoạn văn.
  TextStyle get paragraphStyle => font.apply(
    TextStyle(fontSize: fontSize, color: theme.text, height: lineHeight),
  );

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
  /// đọc dở tính theo pixel không còn trỏ đúng đoạn văn nữa.
  String layoutSignature(double width) =>
      '$fontId|$fontSize|$lineHeight|${width.toStringAsFixed(1)}';

  @override
  bool operator ==(Object other) =>
      other is ReaderSettings &&
      other.fontSize == fontSize &&
      other.lineHeight == lineHeight &&
      other.themeId == themeId &&
      other.fontId == fontId;

  @override
  int get hashCode => Object.hash(fontSize, lineHeight, themeId, fontId);

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    String? themeId,
    String? fontId,
  }) => ReaderSettings(
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    themeId: themeId ?? this.themeId,
    fontId: fontId ?? this.fontId,
  );
}
