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
///
/// Mặc định lấy bìa to `cover ?? list` ở trần 720px — khớp AppCover / hero / lưới
/// desktop / related. Màn hình danh sách mảnh (search) render `poster.list` cỡ
/// nhỏ thì truyền [urlOf] + [width] để prefetch đúng biến thể đó, không tải thừa
/// bản 720px cho một ô bìa bé.
/// Tải trước bìa theo **đúng cỡ decode mà AppCover sẽ render** (xem
/// [decodeWidth]) — prefetch bằng cùng công thức thì đụng đúng entry
/// disk/memory cache, không lưu thừa một biến thể cỡ khác.
void prefetchCovers(
  BuildContext context,
  List<Story> stories, {
  int count = 10,
  int width = 720,
  String? Function(Story)? urlOf,
}) {
  if (stories.isEmpty) return;
  // width là cỡ logic (giống đối số AppCover), decode theo DPR màn hình thật
  // cho khớp AppCover render sau — trên dpr 3 một ô bìa 66px decode 198px, dpr 2
  // decode 132px, không còn lệch khi đổi máy/đổi tỉ lệ. Mặc định 720 logic luôn
  // ra 720px thật (trần của decodeWidth) — khớp hero/lưới desktop/related.
  final decode = decodeWidth(context, width.toDouble());
  final pick = urlOf ?? _preferCover;
  final stop = count.clamp(0, stories.length);
  for (var i = 0; i < stop; i++) {
    // Hero, lưới desktop, related đều render `cover ?? list` (xem AppCover /
    // StoryPosterCard / _HeroCard) — prefetch đúng URL đó thì bìa to mới đụng
    // đúng entry cache, không phải tải lại ảnh gốc. Chỉ prefetch `list` trước
    // đây khiến bìa to (hero/auto-advance) vẫn phải tải lại.
    final url = pick(stories[i]);
    if (url == null || url.isEmpty) continue;
    // resolve() kích hoạt fetch + điền cache của cached_network_image (đúng
    // cache AppCover dùng). Lắng nghe một lần để ImageInfo decode xong nằm lại
    // trong ImageCache của Flutter — bìa hiện ngay khi cuộn tới. Listener tự
    // gỡ khi có ảnh hoặc lỗi: prefetch được gọi nhiều lượt (đổi lọc/refresh/
    // đổi từ khoá) mà không gỡ thì listener/provider tích dần => RAM leo.
    final stream = CachedNetworkImageProvider(
      url,
      maxWidth: decode,
      errorListener: (_) {},
    ).resolve(const ImageConfiguration());
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (_, _) => stream.removeListener(listener),
      onError: (_, _) => stream.removeListener(listener),
    );
    stream.addListener(listener);
  }
}

/// Bìa ưu tiên bản to — mặc định của [prefetchCovers], khớp hero/lưới/related.
String? _preferCover(Story s) => s.poster.cover ?? s.poster.list;
