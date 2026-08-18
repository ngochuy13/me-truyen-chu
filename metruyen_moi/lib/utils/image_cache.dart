import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

import '../models/story.dart';

/// Cỡ giải mã ảnh (pixel) theo kích thước hiển thị × tỉ lệ điểm ảnh màn hình.
///
/// Truyền vào `Image.network(cacheWidth: ...)` để Flutter giải mã ảnh ở đúng cỡ
/// cần hiển thị thay vì full-res — giảm mạnh RAM + thời gian decode, đỡ giật khi
/// cuộn danh sách bìa. Chặn trần để ảnh nguồn nhỏ không bị phóng to vô ích.
int decodeWidth(BuildContext context, double logicalWidth, {int cap = 720}) {
  final px = (logicalWidth * MediaQuery.devicePixelRatioOf(context)).round();
  return px.clamp(1, cap);
}

/// Tải trước bìa vào cache của `cached_network_image` để danh sách hiện ngay,
/// không nháy placeholder khi cuộn tới.
///
/// Prefetch các bìa "gần đầu" [stories] (hero + dòng đầu thấy ngay khi mở),
/// decode đúng cỡ hiển thị nhỏ — đỡ RAM + thời gian decode so với full-res.
/// Fire-and-forget: nuốt mọi lỗi vì đây chỉ là tối ưu, không được làm hỏng trang.
void prefetchCovers(List<Story> stories, {int count = 10}) {
  if (stories.isEmpty) return;
  final width = 250; // đủ cho bìa hero/dòng đầu cuộn thấy ngay
  final stop = count.clamp(0, stories.length);
  for (var i = 0; i < stop; i++) {
    final url = stories[i].poster.list;
    if (url == null || url.isEmpty) continue;
    // resolve() kích hoạt fetch + điền cache của cached_network_image (đúng
    // cache AppCover dùng). Giữ listener để ImageInfo decode xong nằm lại trong
    // ImageCache của Flutter — bìa hiện ngay khi cuộn tới. Số prefetch có chặn
    // (<=10) nên việc giữ listener là phù hợp, không lo rò rỉ.
    final stream = CachedNetworkImageProvider(
      url,
      maxWidth: width,
      errorListener: (_) {},
    ).resolve(const ImageConfiguration());
    stream.addListener(
      ImageStreamListener((_, _) {}, onError: (_, _) {}),
    );
  }
}
