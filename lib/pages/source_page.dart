import 'package:flutter/material.dart';

import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/responsive.dart';
import '../widgets/glass_card.dart';
import '../widgets/status_views.dart';

/// Tab "Nguồn truyện": chọn nguồn truyện — liệt kê thẳng từ `SourceRegistry`,
/// thêm nguồn mới là tự hiện ở đây.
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

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _switchSource(NovelSource s) {
    widget.prefs.saveSource(s);
    widget.api.switchSource(
      s,
    ); // kích hoạt dựng lại toàn app + khôi phục phiên mới
  }

  /// Lọc nhanh theo tên/host/mô tả — danh sách ~40 nguồn nên gõ 2-3 ký tự
  /// là tìm thấy, khỏi cuộn. Bỏ dấu chưa áp dụng: gõ "nguon tieng anh" vẫn
  /// không khớp "Tiếng Anh" — chấp nhận vì nguồn hiếm khi đặt tên vậy.
  bool _matches(NovelSource s) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return s.label.toLowerCase().contains(q) ||
        s.host.toLowerCase().contains(q) ||
        s.description.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final sources = [
      for (final s in SourceRegistry.all)
        if (_matches(s)) s,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Nguồn truyện')),
      body: ContentWidth(
        maxWidth: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            Expanded(
              child: sources.isEmpty
                  ? EmptyView.noMatches(
                      hint:
                          'Thử gõ chính xác hơn — khớp theo tên, host hoặc mô tả.',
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
                          _SourceTile(
                            source: sources[i],
                            selected: sources[i] == widget.api.source,
                            onTap: () => _switchSource(sources[i]),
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

class _SourceTile extends StatelessWidget {
  final NovelSource source;
  final bool selected;
  final VoidCallback onTap;
  const _SourceTile({
    required this.source,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final caps = source.capabilities;
    return GlassCard(
      style: selected ? GlassCardStyle.hero : GlassCardStyle.card,
      padding: AppSpace.rowPadding,
      onTap: selected ? null : onTap,
      child: Row(
        children: [
          Icon(
            selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            color: selected ? palette.accentOnSurface : palette.textFaint,
            size: 20,
          ),
          const SizedBox(width: AppSpace.normal + 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        source.label,
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ..._badges(context, caps),
                  ],
                ),
                if (source.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      source.description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                Text(
                  source.host,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.textFaint,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Badge khả năng — chỉ hiện thứ **đáng nói** với người dùng:
  /// đồng bộ tiến độ (hay ngược lại: chỉ lưu máy), và đăng nhập Google.
  /// Icon-only nên mỗi badge kèm [Semantics] để screen-reader đọc đúng.
  List<Widget> _badges(BuildContext context, SourceCapabilities caps) {
    return [
      Semantics(
        label: caps.readingSync
            ? 'Đồng bộ tiến độ đọc'
            : 'Chỉ lưu tiến độ trên máy này',
        child: _badge(
          context,
          caps.readingSync
              ? Icons.cloud_done_outlined
              : Icons.cloud_off_outlined,
          tooltip: caps.readingSync
              ? 'Đồng bộ tiến độ đọc'
              : 'Chỉ lưu tiến độ trên máy này',
        ),
      ),
      if (source.googleAuth != null)
        Semantics(
          label: 'Có đăng nhập Google',
          child: _badge(
            context,
            Icons.login_rounded,
            tooltip: 'Có đăng nhập Google',
          ),
        ),
    ];
  }

  Widget _badge(
    BuildContext context,
    IconData icon, {
    required String tooltip,
  }) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: tooltip,
        child: Icon(icon, size: 14, color: palette.textFaint),
      ),
    );
  }
}
