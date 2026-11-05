import 'package:flutter/material.dart';

import '../../services/content_filter.dart';
import 'content_rule_dialog.dart';

/// Trang "Lọc nội dung": danh sách quy tắc xoá/thay chữ rác trong chương, áp
/// cho mọi truyện. Bật/tắt từng quy tắc, chạm để sửa, thùng rác để xoá.
class ContentRulesPage extends StatelessWidget {
  final ContentRuleStore store;

  const ContentRulesPage({super.key, required this.store});

  static Route<void> route(ContentRuleStore store) =>
      MaterialPageRoute(builder: (_) => ContentRulesPage(store: store));

  Future<void> _edit(BuildContext context, [ContentRule? rule]) async {
    final saved = await showContentRuleDialog(context, initial: rule);
    if (saved != null) await store.upsert(saved);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lọc nội dung')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add),
        label: const Text('Thêm quy tắc'),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: store.revision,
        builder: (context, _, _) {
          final rules = store.rules;
          if (rules.isEmpty) return const _EmptyRules();
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: rules.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) => _RuleTile(
              rule: rules[i],
              onTap: () => _edit(context, rules[i]),
              onToggle: (v) => store.upsert(rules[i].copyWith(enabled: v)),
              onDelete: () => store.remove(rules[i]),
            ),
          );
        },
      ),
    );
  }
}

class _RuleTile extends StatelessWidget {
  final ContentRule rule;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  const _RuleTile({
    required this.rule,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final replace = rule.replace.isEmpty ? 'xoá đi' : '→ "${rule.replace}"';
    return ListTile(
      onTap: onTap,
      leading: Switch.adaptive(value: rule.enabled, onChanged: onToggle),
      title: Text(rule.find, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(rule.regex ? 'Regex · $replace' : replace),
      trailing: IconButton(
        tooltip: 'Xoá quy tắc',
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
    );
  }
}

class _EmptyRules extends StatelessWidget {
  const _EmptyRules();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_alt_off_outlined,
              size: 48,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              'Chưa có quy tắc nào.\nNhấn giữ một đoạn rác trong lúc đọc rồi '
              'chọn "Lọc bỏ", hoặc bấm "Thêm quy tắc".',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
