import 'package:flutter/material.dart';

/// Một lựa chọn font cho trình đọc.
class ReaderFont {
  /// Khoá bền dùng để lưu — **không đổi** sau khi phát hành.
  final String id;
  final String name;
  final TextStyle Function(TextStyle base) apply;

  const ReaderFont({required this.id, required this.name, required this.apply});
}

/// Font hệ thống + các font đọc được **bundle sẵn trong assets** (xem pubspec
/// `flutter.fonts`): mở là đọc được ngay, không tải mạng, đúng font cả khi
/// offline. Trước đây những font này đi qua `google_fonts` tải runtime — giờ
/// nhúng thẳng nên bỏ cả việc chờ mạng lẫn phụ thuộc mạng khi đổi font.
/// Variable font (Lora/Inter/Nunito/Merriweather) Flutter tự map `fontWeight`
/// sang trục `wght`; BeVietnamPro khai 4 trọng số tĩnh.
/// Mặc định: serif cho ra cảm giác đọc sách giấy.
final kDefaultReaderFont = ReaderFont(
  id: 'noto-serif',
  name: 'Noto Serif',
  apply: (base) => base.copyWith(fontFamily: 'NotoSerif'),
);

final kReaderFonts = <ReaderFont>[
  ReaderFont(id: 'system', name: 'Hệ thống', apply: (base) => base),
  kDefaultReaderFont,
  ReaderFont(
    id: 'lora',
    name: 'Lora',
    apply: (base) => base.copyWith(fontFamily: 'Lora'),
  ),
  ReaderFont(
    id: 'merriweather',
    name: 'Merriweather',
    apply: (base) => base.copyWith(fontFamily: 'Merriweather'),
  ),
  ReaderFont(
    id: 'be-vietnam-pro',
    name: 'Be Vietnam Pro',
    apply: (base) => base.copyWith(fontFamily: 'BeVietnamPro'),
  ),
  ReaderFont(
    id: 'inter',
    name: 'Inter',
    apply: (base) => base.copyWith(fontFamily: 'Inter'),
  ),
  ReaderFont(
    id: 'nunito',
    name: 'Nunito',
    apply: (base) => base.copyWith(fontFamily: 'Nunito'),
  ),
];

ReaderFont readerFontById(String? id) => kReaderFonts.firstWhere(
  (f) => f.id == id,
  orElse: () => kDefaultReaderFont,
);
