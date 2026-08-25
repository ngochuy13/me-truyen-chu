import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_crypto.dart';

/// Fixture dựng đúng cách server `worker.metruyencv.com` gói nội dung:
/// base64(JSON Laravel) rồi chèn 16 ký tự khoá vào vị trí 17.
/// Khoá ở đây là `Ab3xQz9KmP2vR7Ls`, nội dung gốc 4 dòng.
const _content =
    'eyJpdiI6IkFBRUNBdAb3xQz9KmP2vR7Ls1FGQmdjSUNRb0xEQTBPRHc9PSIsInZhbHVlIjoi'
    'T0pyZ0M1SkFNYUhGR0xNbU8yayt3dEFIdWpsTEJXeXBlcC8zNG55UEh1TnRzbXY1WjFJS0lq'
    'eHo1MmpUZTFBbFA0K25vMVNQZVErVDJXeU5Yemsrdll5Sys4M000c25CNFI1TzZ3MmxMaW89'
    'IiwibWFjIjoiMjlhZjBmOTFmZjRlOTJjMTIwMTgyMzk3MDFiNjI0MzYzNzY2MjU0MDA1MTc1'
    'OTFiZmM2ZmRlNTE0MzgxYzc3YSIsInRhZyI6IiJ9';

void main() {
  test('gỡ ký tự rác + giải mã ra đúng văn bản', () {
    expect(
      MetruyenCvCrypto.decrypt(_content),
      'Chương 1: Thử Nghiệm\n\nĐoạn một.\n\nĐoạn hai.\n\nĐoạn ba.',
    );
  });

  test('tách đoạn và bỏ dòng tiêu đề lặp lại', () {
    expect(
      MetruyenCvCrypto.decryptParagraphs(
        _content,
        title: 'Chương 1: Thử Nghiệm',
      ),
      ['Đoạn một.', 'Đoạn hai.', 'Đoạn ba.'],
    );
  });

  test('không truyền title thì giữ nguyên dòng đầu', () {
    expect(
      MetruyenCvCrypto.decryptParagraphs(_content).first,
      'Chương 1: Thử Nghiệm',
    );
  });

  test('nội dung hỏng -> ApiException chứ không crash', () {
    expect(
      () => MetruyenCvCrypto.decrypt('quá-ngắn'),
      throwsA(isA<ApiException>()),
    );
    expect(
      () => MetruyenCvCrypto.decrypt('x' * 200),
      throwsA(isA<ApiException>()),
    );
  });
}
