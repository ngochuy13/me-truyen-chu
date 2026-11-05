import 'package:flutter/material.dart';

import '../../services/prefs.dart';
import '../content_rules/content_rules_page.dart';
import '../download/sections/section_shared.dart';

/// Khối "Trình đọc" trong tab Cài đặt — lối vào bộ lọc nội dung (các tuỳ chọn
/// hiển thị khác nằm ngay trong trình đọc, chỉnh tới đâu thấy tới đó).
class ReaderSection extends StatelessWidget {
  final Prefs prefs;

  const ReaderSection({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Trình đọc'),
        ValueListenableBuilder<int>(
          valueListenable: prefs.contentRules.revision,
          builder: (context, _, _) {
            final count = prefs.contentRules.rules.length;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.filter_alt_outlined),
              title: const Text('Lọc nội dung'),
              subtitle: Text(
                count == 0
                    ? 'Xoá hoặc thay chữ rác, quảng cáo trong chương'
                    : '$count quy tắc',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(
                context,
              ).push(ContentRulesPage.route(prefs.contentRules)),
            );
          },
        ),
      ],
    );
  }
}
