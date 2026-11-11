import 'package:flutter/material.dart';

import '../models/chapter.dart';
import '../models/reading.dart';
import '../models/story.dart';
import '../services/aggregate/cross_source_search.dart';
import '../services/aggregate/source_api_pool.dart';
import '../services/epub/epub_download_service.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../widgets/paginated_list_controller.dart';
import '../widgets/related_stories.dart';
import 'detail/detail_view.dart';
import 'detail/other_sources_controller.dart';
import 'detail/other_sources_section.dart';
import 'download/download_chapter_sheet.dart';
import 'reader_page.dart';
import 'related_list_page.dart';

/// Trang chi tiết một truyện: thông tin đầy đủ + danh sách chương.
class DetailPage extends StatefulWidget {
  /// Facade của **nguồn mà truyện này thuộc về** — không nhất thiết là nguồn
  /// đang đăng nhập (trang chủ gom mọi nguồn).
  final MeTruyenApi api;

  /// Kho facade theo nguồn, để đổi sang đọc truyện ở nguồn khác.
  final SourceApiPool pool;
  final Prefs prefs;
  final Story story;

  const DetailPage({
    super.key,
    required this.api,
    required this.pool,
    required this.prefs,
    required this.story,
  });

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  final ScrollController _scroll = ScrollController();
  final List<Chapter> _chapters = [];
  final Set<String> _chapterIds = {}; // chống trùng khi API lặp trang

  late Story _story = widget.story;
  bool _loadingDetail = true;
  String? _detailError;
  Reading? _progress; // tiến độ đọc (nếu đã đọc truyện này)

  int _chapterPage = 1;
  bool _loadingChapters = false;
  bool _hasMoreChapters = true;
  String? _chapterError;

  /// Nguồn của bản đang xem. `sourceId` rỗng = đường một-nguồn cũ -> chính là
  /// nguồn của facade đang mở trang này.
  String get _sourceId =>
      _story.sourceId.isEmpty ? widget.api.source.id : _story.sourceId;

  /// Block "Nguồn truyện": dò cùng truyện này ở các nguồn đang bật khác.
  late final OtherSourcesController _others = OtherSourcesController(
    story: widget.story,
    currentSourceId: _sourceId,
    search: CrossSourceSearch(pool: widget.pool),
    sources: widget.prefs.activeSources,
  );

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadDetail();
    _loadMoreChapters();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final p = await widget.api.fetchBookProgress(widget.story.id);
    if (mounted && p != null && p.chapterId.isNotEmpty) {
      setState(() => _progress = p);
    }
  }

  @override
  void dispose() {
    _others.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 400) {
      _loadMoreChapters();
    }
  }

  Future<void> _loadDetail() async {
    try {
      final full = await widget.api.fetchStoryDetail(widget.story.id);
      // Giữ lại số liệu danh sách đã có cho nguồn nào trang chi tiết mỏng hơn.
      if (mounted) {
        setState(() {
          _story = full.fillGapsFrom(_story);
          _detailError = null;
        });
      }
    } on ApiException catch (e) {
      // Chi tiết mạng lỗi thì vẫn giữ dữ liệu tóm tắt, nhưng báo để người dùng
      // biết số liệu có thể đang "cũ" thay vì giả bộ đầy đủ.
      if (mounted) setState(() => _detailError = e.message);
    } finally {
      if (mounted) {
        setState(() => _loadingDetail = false);
        // Dò nguồn khác bằng bản chi tiết (lỗi thì vẫn còn bản tóm tắt).
        _others.start(_story);
      }
    }
  }

  Future<void> _loadMoreChapters() async {
    if (_loadingChapters || !_hasMoreChapters) return;
    setState(() => _loadingChapters = true);
    try {
      final list = await widget.api.fetchChapters(
        widget.story.id,
        page: _chapterPage,
      );
      if (!mounted) return;
      // Chỉ giữ chương chưa có (API lặp về trang đầu khi hết chương).
      final fresh = list.where((c) => _chapterIds.add(c.id)).toList();
      final total = _story.chapterCount;
      setState(() {
        _chapters.addAll(fresh);
        _chapterPage++;
        _chapterError = null;
        // Hết khi: không còn chương mới, trang trả về rỗng,
        // hoặc đã tải đủ tổng số chương.
        _hasMoreChapters =
            fresh.isNotEmpty &&
            list.isNotEmpty &&
            (total == 0 || _chapters.length < total);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _chapterError = e.message);
    } finally {
      if (mounted) setState(() => _loadingChapters = false);
    }
  }

  /// Dải "Cùng tác giả" / "Cùng đăng bởi" — id tác giả và người đăng chỉ có
  /// sau khi tải chi tiết, nên hai dải xuất hiện muộn hơn phần đầu trang.
  List<Widget> _relatedSections() {
    final uploader = _story.uploader;
    return [
      if (_story.authorId.isNotEmpty)
        RelatedStories(
          key: ValueKey('author-${_story.authorId}'),
          title: 'Cùng tác giả',
          excludeId: _story.id,
          load: () => widget.api.fetchStoriesByAuthor(_story.authorId),
          onTap: _openStory,
          onSeeAll: () => _openRelatedList(
            title: _story.author,
            kind: 'Tác giả',
            load: (page) =>
                widget.api.fetchStoriesByAuthor(_story.authorId, page: page),
          ),
        ),
      if (uploader != null)
        RelatedStories(
          key: ValueKey('uploader-${uploader.id}'),
          title: 'Cùng đăng bởi ${uploader.name}',
          excludeId: _story.id,
          load: () => widget.api.fetchStoriesByUploader(uploader.id),
          onTap: _openStory,
          onSeeAll: () => _openRelatedList(
            title: uploader.name,
            kind: 'Người đăng',
            load: (page) =>
                widget.api.fetchStoriesByUploader(uploader.id, page: page),
          ),
        ),
    ];
  }

  /// Danh sách đầy đủ của một dải gợi ý, lọc theo [title] ([kind] là lọc theo
  /// gì). Truyện trong đó cùng nguồn với truyện đang xem.
  void _openRelatedList({
    required String title,
    required String kind,
    required PaginatedPageLoader<Story> load,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RelatedListPage(
          title: title,
          subtitle: '$kind · ${widget.api.source.label}',
          load: load,
          onTap: _openStory,
        ),
      ),
    );
  }

  /// Mở một truyện khác **cùng nguồn** (dải "Cùng tác giả" / "Cùng đăng bởi").
  void _openStory(Story story) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailPage(
          api: widget.api,
          pool: widget.pool,
          prefs: widget.prefs,
          story: story.withOrigin(widget.api.source.id),
        ),
      ),
    );
  }

  /// Đọc đúng truyện này nhưng ở **nguồn khác**.
  ///
  /// `pushReplacement` chứ không `push`: đổi qua lại vài nguồn rồi bấm quay lại
  /// mà phải bấm năm lần mới thoát được trang truyện là hỏng điều hướng.
  void _openMirror(Story picked) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => DetailPage(
          api: widget.pool.of(picked.sourceId),
          pool: widget.pool,
          prefs: widget.prefs,
          story: _withSiblings(picked),
        ),
      ),
    );
  }

  /// Gắn lại danh sách nguồn cho bản [picked]: bản đang xem trở thành một
  /// mirror, các bản khác (biết sẵn lẫn vừa dò được) giữ nguyên. Không làm thì
  /// trang mới phải dò lại từ đầu mới thấy đường quay về nguồn cũ.
  Story _withSiblings(Story picked) => picked.withOrigin(
    picked.sourceId,
    mirrors: [
      _story.withOrigin(_sourceId),
      for (final m in _others.options)
        if (m.sourceId != picked.sourceId) m,
    ],
  );

  void _openReader(String chapterId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderPage(
          api: widget.api,
          prefs: widget.prefs,
          chapterId: chapterId,
          book: _story,
          chapters: _chapters,
        ),
      ),
    );
  }

  /// Mở sheet chọn số chương rồi đẩy lượt tải thủ công vào hàng đợi. Anchor ưu
  /// tiên chương đang đọc dở (nếu có), không thì chương đầu tiên.
  Future<void> _openDownload() async {
    if (_chapters.isEmpty) return;
    final anchor = _progress?.chapterIndex ?? _chapters.first.index;
    final count = await showDownloadChapterSheet(
      context,
      anchor: anchor,
      lastIndex: _story.chapterCount,
      bookName: _story.name,
    );
    if (count == null || !mounted) return;
    final sourceId = _story.sourceId.isEmpty
        ? widget.api.source.id
        : _story.sourceId;
    final queued = EpubDownloadService.instance.downloadChapters(
      sourceId: sourceId,
      book: _story,
      fromIndex: anchor,
      count: count,
    );
    _snack(
      queued
          ? 'Đã cho $count chương (từ chương $anchor) vào hàng đợi tải.'
          : 'Truyện này đang được tải rồi.',
    );
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  /// Mở reader nhưng chặn chương đang khoá (D1) — báo lý do thay vì vào trang
  /// trống/đòi quyền.
  void _openChapterOrBlock(Chapter chapter) {
    if (chapter.isLocked) {
      _snack('Chương này đang khoá — chưa đọc được.');
      return;
    }
    _openReader(chapter.id);
  }

  @override
  Widget build(BuildContext context) {
    return DetailView(
      scrollController: _scroll,
      story: _story,
      chapters: _chapters,
      progress: _progress,
      loadingDetail: _loadingDetail,
      detailError: _detailError,
      loadingChapters: _loadingChapters,
      chapterError: _chapterError,
      hasMoreChapters: _hasMoreChapters,
      relatedSections: _relatedSections(),
      sourcePicker: OtherSourcesSection(
        controller: _others,
        currentChapters: chapterTotal(_story),
        onPick: _openMirror,
      ),
      sourceLabel: SourceRegistry.find(_sourceId)?.label,
      onRetryDetail: _loadDetail,
      onRetryChapters: _loadMoreChapters,
      onOpenReader: _openReader,
      onOpenChapter: _openChapterOrBlock,
      onDownload: _chapters.isEmpty ? null : _openDownload,
    );
  }
}
