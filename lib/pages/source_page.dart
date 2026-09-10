import 'package:flutter/material.dart';

import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../services/sync/sync_service.dart';
import '../theme/tokens.dart';
import '../utils/responsive.dart';
import '../utils/vietnamese.dart';
import 'source/source_explainer.dart';
import 'source/source_tile.dart';
import '../widgets/status_views.dart';

/// Tab "Nguồn truyện" — liệt kê thẳng từ `SourceRegistry`, thêm nguồn mới là
/// tự hiện ở đây. Màn này làm **hai việc tách bạch**:
///
/// * **Chọn nguồn** (nút tròn): chỉ quyết định *đăng nhập bằng tài khoản của
///   nguồn nào*. Trang chủ không phụ thuộc lựa chọn này nữa — nó gom truyện của
///   mọi nguồn đang bật.
/// * **Bật / tắt nguồn** (nút công tắc): nguồn tắt thì không góp truyện vào
///   trang chủ lẫn tìm kiếm nữa. Đây mới là thứ đổi nội dung người dùng thấy.
class SourcePage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  const SourcePage({super.key, required this.api, required this.prefs});

  @override
  State<SourcePage> createState() => _SourcePageState();
}

class _SourcePageState extends State<SourcePage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// Đang xem cả nguồn đã tắt (để bật lại) hay không.
  bool _showHidden = false;

  @override
  void initState() {
    super.initState();
    // Danh sách đã tắt đọc thẳng từ [Prefs] mỗi lần dựng (không giữ bản sao),
    // nhưng phải có ai đó gọi dựng lại: một lượt đồng bộ chạy nền có thể tắt
    // hoặc bật nguồn ngay lúc màn đang mở.
    SyncService.instance.status.addListener(_onSync);
  }

  @override
  void dispose() {
    SyncService.instance.status.removeListener(_onSync);
    _search.dispose();
    super.dispose();
  }

  void _onSync() {
    if (mounted) setState(() {});
  }

  void _switchSource(NovelSource s) {
    widget.prefs.saveSource(s);
    widget.api.switchSource(
      s,
    ); // kích hoạt dựng lại toàn app + khôi phục phiên mới
  }

  /// Nguồn **đang đăng nhập** không bao giờ tính là đã tắt: file sao lưu từ máy
  /// khác có thể tắt đúng nguồn máy này đang dùng, tắt nốt nó khỏi danh sách
  /// thì không còn dòng nào sáng lên để biết mình đang đăng nhập ở đâu.
  bool _isHidden(NovelSource s) =>
      s.id != widget.api.source.id && widget.prefs.hiddenSources.contains(s.id);

  /// Tắt / bật lại một nguồn, kèm snackbar **Hoàn tác** — bấm nhầm công tắc thì
  /// lấy lại được ngay, không phải đi tìm trong danh sách đã tắt.
  Future<void> _setHidden(NovelSource s, bool hidden) async {
    final changed = await widget.prefs.setSourceHidden(s.id, hidden);
    if (!changed || !mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            hidden
                ? 'Đã tắt ${s.label} — trang chủ không lấy truyện ở đây nữa.'
                : 'Đã bật lại ${s.label}.',
          ),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () => _setHidden(s, !hidden),
          ),
        ),
      );
  }

  /// Lọc nhanh theo tên/host/mô tả — danh sách ~40 nguồn nên gõ 2-3 ký tự là
  /// tìm thấy, khỏi cuộn. So khớp **không dấu**: gõ "truyen dich" vẫn ra
  /// "Truyện Dịch", vì không ai gõ dấu khi đang tìm nhanh.
  bool _matches(NovelSource s) {
    if (_query.isEmpty) return true;
    final q = foldForMatch(_query);
    if (q.isEmpty) return true;
    return foldForMatch(s.label).contains(q) ||
        foldForMatch(s.host).contains(q) ||
        foldForMatch(s.description).contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hiddenCount = SourceRegistry.all.where(_isHidden).length;
    final activeCount = SourceRegistry.all.length - hiddenCount;
    final sources = [
      for (final s in SourceRegistry.all)
        if (_matches(s) && (_showHidden || !_isHidden(s))) s,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Nguồn truyện')),
      body: ContentWidth(
        maxWidth: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SourceExplainer(activeCount: activeCount),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.loose,
                AppSpace.normal,
                AppSpace.loose,
                12,
              ),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Lọc theo tên, host, mô tả…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Xoá bộ lọc',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
            if (hiddenCount > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.loose,
                  0,
                  AppSpace.normal,
                  AppSpace.normal,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.toggle_off_outlined,
                      size: 16,
                      color: palette.textFaint,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Đang tắt $hiddenCount nguồn',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _showHidden = !_showHidden),
                      child: Text(_showHidden ? 'Thu lại' : 'Xem'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: sources.isEmpty
                  ? EmptyView(
                      icon: Icons.filter_alt_off_outlined,
                      message: 'Không có nguồn nào khớp.',
                      hint: hiddenCount > 0 && !_showHidden
                          ? 'Còn $hiddenCount nguồn đang tắt — xem cả nhóm đó để tìm tiếp.'
                          : 'Thử gõ chính xác hơn — khớp theo tên, host hoặc mô tả.',
                      action: hiddenCount > 0 && !_showHidden
                          ? FilledButton.tonalIcon(
                              onPressed: () =>
                                  setState(() => _showHidden = true),
                              icon: const Icon(Icons.toggle_on_outlined),
                              label: const Text('Xem nguồn đã tắt'),
                            )
                          : TextButton(
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                              child: const Text('Xoá bộ lọc'),
                            ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.loose,
                        0,
                        AppSpace.loose,
                        AppSpace.section,
                      ),
                      children: [
                        for (var i = 0; i < sources.length; i++) ...[
                          SourceTile(
                            source: sources[i],
                            selected: sources[i] == widget.api.source,
                            hidden: _isHidden(sources[i]),
                            onTap: () => _switchSource(sources[i]),
                            // Nguồn đang đăng nhập không có công tắc: tắt nó
                            // xong là hết đường quay lại đổi nguồn khác.
                            onToggleHidden:
                                sources[i].id == widget.api.source.id
                                ? null
                                : () => _setHidden(
                                    sources[i],
                                    !_isHidden(sources[i]),
                                  ),
                          ),
                          if (i != sources.length - 1)
                            const SizedBox(height: 8),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
