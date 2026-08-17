import 'package:flutter/material.dart';

import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/responsive.dart';
import '../widgets/glass_card.dart';

/// Tab "Nguồn truyện": chọn nguồn truyện — liệt kê thẳng từ `SourceRegistry`,
/// thêm nguồn mới là tự hiện ở đây.
class SourcePage extends StatelessWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  const SourcePage({super.key, required this.api, required this.prefs});

  void _switchSource(NovelSource s) {
    prefs.saveSource(s);
    api.switchSource(s); // kích hoạt dựng lại toàn app + khôi phục phiên mới
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nguồn truyện')),
      body: ContentWidth(
        maxWidth: 520,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.loose,
            AppSpace.normal,
            AppSpace.loose,
            AppSpace.section,
          ),
          children: [
            Text(
              'Chọn nguồn truyện bạn muốn đọc',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
            const SizedBox(height: AppSpace.loose),
            for (final s in SourceRegistry.all) ...[
              _SourceTile(
                source: s,
                selected: s == api.source,
                onTap: () => _switchSource(s),
              ),
              if (s != SourceRegistry.all.last) const SizedBox(height: 8),
            ],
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
            child: Text(
              source.label,
              style: theme.textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
