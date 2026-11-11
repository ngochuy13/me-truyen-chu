import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/story.dart';
import '../../services/aggregate/cross_source_search.dart';
import '../../services/source/novel_source.dart';

/// Trạng thái của block "Nguồn truyện" ở trang chi tiết: các bản đã biết sẵn
/// (thẻ gộp từ trang chủ mang theo) + các bản dò được thêm ở nguồn khác.
class OtherSourcesController extends ChangeNotifier {
  OtherSourcesController({
    required Story story,
    required this.currentSourceId,
    required this.search,
    required this.sources,
    // ignore: prefer_initializing_formals — tham số public, field private
  }) : _story = story;

  /// Bản đang xem — [start] thay bằng bản chi tiết đầy đủ (tác giả đúng hơn
  /// bản tóm tắt ở danh sách, so khớp đỡ trượt).
  Story _story;

  /// Nguồn của bản đang xem (đã lùi về nguồn của facade khi `sourceId` rỗng).
  final String currentSourceId;
  final CrossSourceSearch search;
  final List<NovelSource> sources;

  StreamSubscription<CrossSourceProgress>? _sub;
  List<Story> _found = const [];
  int _done = 0;
  int _total = 0;
  bool _searching = false;

  bool get searching => _searching;
  int get done => _done;
  int get total => _total;

  /// Các bản ở nguồn khác, mỗi nguồn một bản: bản biết sẵn trước, bản dò được
  /// sau; nhiều chương hơn đứng trước để nguồn "đủ chương" dễ thấy nhất.
  List<Story> get options {
    final seen = <String>{currentSourceId};
    final out = [
      for (final s in [..._story.mirrors, ..._found])
        if (seen.add(s.sourceId)) s,
    ];
    out.sort((a, b) => chapterTotal(b).compareTo(chapterTotal(a)));
    return out;
  }

  /// Bắt đầu dò (gọi sau khi có tên + tác giả đầy đủ).
  void start([Story? latest]) {
    if (latest != null) _story = latest;
    _sub?.cancel();
    _searching = true;
    notifyListeners();
    _sub = search
        .find(
          _story,
          sources: sources,
          skipSourceIds: {
            currentSourceId,
            for (final m in _story.mirrors) m.sourceId,
          },
        )
        .listen(_onProgress, onDone: _onDone);
  }

  /// "Tìm lại": bỏ nhớ đệm phiên rồi dò từ đầu.
  void retry() {
    CrossSourceSearch.forget(_story);
    _found = const [];
    start();
  }

  void _onProgress(CrossSourceProgress p) {
    _found = p.found;
    _done = p.done;
    _total = p.total;
    notifyListeners();
  }

  void _onDone() {
    _searching = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
