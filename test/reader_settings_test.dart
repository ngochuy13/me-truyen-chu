import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/theme/reader/reader_settings.dart';

/// Tuỳ chọn hiển thị phải sống qua lần mở app sau, và người dùng cũ (bản lưu
/// nền theo chỉ số) không được đổi nền dưới chân.
void main() {
  test('mặc định: serif, nền sepia, cỡ 26, giãn 1.3', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();

    final s = prefs.readerSettings;
    expect(s.fontId, kDefaultReaderFont.id);
    expect(s.themeId, 'sepia');
    expect(s.fontSize, 26);
    expect(s.lineHeight, kReaderLineHeightMin);
    expect(s.theme.id, 'sepia');
  });

  test('lưu rồi đọc lại nguyên vẹn', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();

    const chosen = ReaderSettings(
      fontSize: 24,
      lineHeight: 2,
      themeId: 'tan',
      fontId: 'lora',
    );
    await prefs.saveReaderSettings(chosen);

    expect(prefs.readerSettings, chosen);
    expect(prefs.readerSettings.theme.name, 'Nâu');
    expect(prefs.readerSettings.font.name, 'Lora');
  });

  test('bản cũ lưu nền theo chỉ số -> vẫn ra đúng nền', () async {
    for (final (index, id) in [(0, 'light'), (1, 'sepia'), (2, 'dark')]) {
      SharedPreferences.setMockInitialValues({'reader_theme': index});
      final prefs = await Prefs.load();
      expect(prefs.readerSettings.themeId, id);
    }
  });

  test('id lạ hoặc hỏng -> rơi về mặc định chứ không sập', () async {
    SharedPreferences.setMockInitialValues({
      'reader_theme_id': 'khong-ton-tai',
      'reader_font_id': 'khong-ton-tai',
    });
    final prefs = await Prefs.load();

    expect(prefs.readerSettings.theme.id, kReaderThemes.first.id);
    expect(prefs.readerSettings.font.id, kDefaultReaderFont.id);
  });

  test('cỡ chữ / giãn dòng ngoài khoảng bị kẹp về ngưỡng', () async {
    SharedPreferences.setMockInitialValues({
      'reader_font_size': 99.0,
      'reader_line_height': 0.1,
    });
    final prefs = await Prefs.load();

    expect(prefs.readerSettings.fontSize, kReaderFontMax);
    expect(prefs.readerSettings.lineHeight, kReaderLineHeightMin);
  });

  test('chữ ký bố cục đổi theo mọi thứ ảnh hưởng ngắt dòng', () {
    const base = ReaderSettings(
      fontSize: 19,
      lineHeight: 1.75,
      themeId: 'light',
      fontId: 'lora',
    );

    expect(base.layoutSignature(390), base.layoutSignature(390));
    expect(
      base.copyWith(themeId: 'dark').layoutSignature(390),
      base.layoutSignature(390),
      reason: 'đổi màu nền không làm chữ ngắt dòng khác',
    );
    for (final changed in [
      base.copyWith(fontSize: 20),
      base.copyWith(lineHeight: 1.8),
      base.copyWith(fontId: 'inter'),
      base.copyWith(paragraphGap: 30),
      base.copyWith(justify: true),
    ]) {
      expect(changed.layoutSignature(390), isNot(base.layoutSignature(390)));
    }
    expect(base.layoutSignature(820), isNot(base.layoutSignature(390)));
    expect(
      base.copyWith(brightness: 0.5, tapToPage: true).layoutSignature(390),
      base.layoutSignature(390),
      reason: 'độ sáng / cách lật trang không đổi bố cục chữ',
    );
  });

  test('tuỳ chọn mở rộng: lưu rồi đọc lại nguyên vẹn', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();

    final chosen = prefs.readerSettings.copyWith(
      horizontalPadding: 30,
      paragraphGap: 8,
      justify: true,
      brightness: 0.6,
      keepScreenOn: false,
      tapToPage: true,
      autoScrollSpeed: 70,
    );
    await prefs.saveReaderSettings(chosen);

    expect(prefs.readerSettings, chosen);
  });

  test('người dùng cũ chưa có khoá mở rộng -> lấy mặc định', () async {
    SharedPreferences.setMockInitialValues({'reader_font_size': 20.0});
    final s = (await Prefs.load()).readerSettings;

    expect(s.fontSize, 20);
    expect(s.horizontalPadding, kReaderPaddingDefault);
    expect(s.paragraphGap, kReaderParagraphGapDefault);
    expect(s.brightness, kReaderBrightnessMax);
    expect(s.keepScreenOn, isTrue);
    expect(s.tapToPage, isFalse);
  });

  test('khoá mở rộng hỏng hoặc ngoài khoảng -> kẹp / mặc định', () async {
    SharedPreferences.setMockInitialValues({
      'reader_settings_extra':
          '{"brightness": 0.01, "horizontalPadding": 999, "justify": "x"}',
    });
    final s = (await Prefs.load()).readerSettings;
    expect(s.brightness, kReaderBrightnessMin);
    expect(s.horizontalPadding, kReaderPaddingMax);
    expect(s.justify, isFalse);

    SharedPreferences.setMockInitialValues({
      'reader_settings_extra': '{không phải json',
      'reader_font_size': 22.0,
    });
    expect((await Prefs.load()).readerSettings.fontSize, 22);
  });
}
