import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Một lựa chọn font cho trình đọc.
///
/// [apply] gọi thẳng hàm của `google_fonts` thay vì tra tên bằng chuỗi — sai
/// tên font là lỗi biên dịch chứ không phải lỗi lúc chạy.
class ReaderFont {
  /// Khoá bền dùng để lưu — **không đổi** sau khi phát hành.
  final String id;
  final String name;
  final TextStyle Function(TextStyle base) apply;

  const ReaderFont({required this.id, required this.name, required this.apply});
}

/// Font hệ thống + Noto Serif (mặc định) có sẵn trong máy: mở là đọc được
/// ngay, không tải mạng, đúng font cả khi offline. Các font còn lại `google_fonts`
/// tải về khi chọn rồi nhớ lại, và đều có dấu tiếng Việt đầy đủ.
/// Mặc định: serif cho ra cảm giác đọc sách giấy.
final kDefaultReaderFont = ReaderFont(
  id: 'noto-serif',
  name: 'Noto Serif',
  // Bundle sẵn trong assets (xem pubspec) -> không qua google_fonts/mạng.
  apply: (base) => base.copyWith(fontFamily: 'NotoSerif'),
);

final kReaderFonts = <ReaderFont>[
  ReaderFont(id: 'system', name: 'Hệ thống', apply: (base) => base),
  kDefaultReaderFont,
  ReaderFont(
    id: 'lora',
    name: 'Lora',
    apply: (base) => GoogleFonts.lora(textStyle: base),
  ),
  ReaderFont(
    id: 'merriweather',
    name: 'Merriweather',
    apply: (base) => GoogleFonts.merriweather(textStyle: base),
  ),
  ReaderFont(
    id: 'be-vietnam-pro',
    name: 'Be Vietnam Pro',
    apply: (base) => GoogleFonts.beVietnamPro(textStyle: base),
  ),
  ReaderFont(
    id: 'inter',
    name: 'Inter',
    apply: (base) => GoogleFonts.inter(textStyle: base),
  ),
  ReaderFont(
    id: 'nunito',
    name: 'Nunito',
    apply: (base) => GoogleFonts.nunito(textStyle: base),
  ),
];

ReaderFont readerFontById(String? id) => kReaderFonts.firstWhere(
  (f) => f.id == id,
  orElse: () => kDefaultReaderFont,
);
