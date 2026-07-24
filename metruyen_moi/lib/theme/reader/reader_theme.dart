import 'package:flutter/material.dart';

/// Một tông nền cho trình đọc.
class ReaderTheme {
  /// Khoá bền dùng để lưu — **không đổi** sau khi phát hành.
  final String id;
  final String name;
  final Color bg;
  final Color text;

  const ReaderTheme({
    required this.id,
    required this.name,
    required this.bg,
    required this.text,
  });
}

/// Bảng nền, xếp từ sáng tới tối.
///
/// Chữ của mỗi tông được chọn sẵn cho đủ tương phản — đừng lấy nền tông này
/// ghép chữ tông kia.
const kReaderThemes = [
  ReaderTheme(
    id: 'light',
    name: 'Trắng',
    bg: Color(0xFFFDFDFB),
    text: Color(0xFF1A1A1A),
  ),
  ReaderTheme(
    id: 'gray',
    name: 'Xám',
    bg: Color(0xFFEFEFED),
    text: Color(0xFF23231F),
  ),
  ReaderTheme(
    id: 'rose',
    name: 'Hồng',
    bg: Color(0xFFF7E9E7),
    text: Color(0xFF3A2B29),
  ),
  ReaderTheme(
    id: 'sepia',
    name: 'Vàng',
    bg: Color(0xFFF3E9D2),
    text: Color(0xFF4A3B28),
  ),
  ReaderTheme(
    id: 'tan',
    name: 'Nâu',
    bg: Color(0xFFC9BCA1),
    text: Color(0xFF2E2617),
  ),
  ReaderTheme(
    id: 'taupe',
    name: 'Nâu xám',
    bg: Color(0xFFAC9C93),
    text: Color(0xFF241C18),
  ),
  ReaderTheme(
    id: 'dark',
    name: 'Tối',
    bg: Color(0xFF16181C),
    text: Color(0xFFD6D6D6),
  ),
  ReaderTheme(
    id: 'black',
    name: 'Đen',
    bg: Color(0xFF000000),
    text: Color(0xFFBFBFBF),
  ),
];

ReaderTheme readerThemeById(String? id) => kReaderThemes.firstWhere(
  (t) => t.id == id,
  orElse: () => kReaderThemes.first,
);
