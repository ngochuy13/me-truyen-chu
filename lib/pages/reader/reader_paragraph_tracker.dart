import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Biết đoạn văn nào đang nằm ở đầu khung nhìn — để đánh dấu trang đúng đoạn
/// người dùng đang đọc.
///
/// `ListView.builder` dựng lười và mỗi đoạn cao một kiểu, nên không suy được
/// chỉ số đoạn từ offset cuộn. Thay vào đó mỗi đoạn **đang được dựng** tự ghi
/// danh ở đây ([TrackedParagraph]); hỏi đoạn đầu màn là duyệt đúng mấy chục
/// đoạn đang sống đó.
class ReaderParagraphTracker {
  final Map<int, BuildContext> _live = {};

  void _register(int index, BuildContext context) => _live[index] = context;

  void _unregister(int index, BuildContext context) {
    if (identical(_live[index], context)) _live.remove(index);
  }

  /// Chỉ số đoạn đầu tiên còn lộ ra dưới mép trên khung nhìn (bỏ qua dải
  /// [topInset] bị thanh công cụ/tai thỏ che). `null` khi chưa dựng đoạn nào.
  int? firstVisible(ScrollPosition position, {double topInset = 0}) {
    final top = position.pixels + topInset;
    int? best;
    for (final entry in _live.entries) {
      final box = entry.value.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) continue;
      final start = viewport.getOffsetToReveal(box, 0).offset;
      if (start + box.size.height <= top) continue; // đã cuộn qua hẳn
      if (best == null || entry.key < best) best = entry.key;
    }
    return best;
  }
}

/// Bọc một đoạn văn để nó ghi danh vào [ReaderParagraphTracker] khi được dựng
/// và rút tên khi bị thu hồi.
class TrackedParagraph extends StatefulWidget {
  final ReaderParagraphTracker tracker;
  final int index;
  final Widget child;

  const TrackedParagraph({
    super.key,
    required this.tracker,
    required this.index,
    required this.child,
  });

  @override
  State<TrackedParagraph> createState() => _TrackedParagraphState();
}

class _TrackedParagraphState extends State<TrackedParagraph> {
  @override
  void initState() {
    super.initState();
    widget.tracker._register(widget.index, context);
  }

  @override
  void didUpdateWidget(TrackedParagraph old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index && identical(old.tracker, widget.tracker)) {
      return;
    }
    old.tracker._unregister(old.index, context);
    widget.tracker._register(widget.index, context);
  }

  @override
  void dispose() {
    widget.tracker._unregister(widget.index, context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
