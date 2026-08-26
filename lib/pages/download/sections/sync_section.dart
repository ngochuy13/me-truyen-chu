import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../services/sync/sync_code.dart';
import '../../../services/sync/sync_service.dart';
import 'section_shared.dart';

/// Khối "Đồng bộ nhiều máy": bật bằng một mã, mọi máy gõ cùng mã là chung tủ
/// truyện. Không có backend riêng — dữ liệu nằm mã hoá trên Firestore.
class SyncSection extends StatelessWidget {
  const SyncSection({
    super.key,
    required this.onEnable,
    required this.onJoin,
    required this.onSyncNow,
    required this.onDisable,
    this.busy = false,
  });

  /// Máy đầu tiên: tự sinh mã mới.
  final VoidCallback onEnable;

  /// Máy sau: gõ lại mã của máy đầu.
  final VoidCallback onJoin;

  final VoidCallback onSyncNow;
  final VoidCallback onDisable;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sync = SyncService.instance;
    return ValueListenableBuilder<SyncStatus>(
      valueListenable: sync.status,
      builder: (context, status, _) {
        final code = sync.code;
        final running = busy || status.busy;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle('Đồng bộ nhiều máy'),
            if (code == null)
              ..._off(context, running)
            else
              ..._on(context, code, status, running),
            const SizedBox(height: 6),
            Text(
              code == null
                  ? 'Bật ở máy này để lấy một mã đồng bộ, rồi gõ đúng mã đó ở '
                        'máy khác. Tủ truyện và chỗ đọc dở tự khớp giữa các máy. '
                        'Dữ liệu được mã hoá bằng chính mã đó — không có mã thì '
                        'không ai đọc được, kể cả chỗ lưu.'
                  : 'Giữ mã này cẩn thận: mất mã là mất đường vào dữ liệu đã '
                        'đồng bộ, và ai có mã cũng đọc được tủ truyện của bạn.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _off(BuildContext context, bool running) => [
    Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: running ? null : onEnable,
            icon: const Icon(Icons.cloud_sync_outlined, size: 18),
            label: const Text('Bật đồng bộ'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: running ? null : onJoin,
            icon: const Icon(Icons.login_outlined, size: 18),
            label: const Text('Nhập mã có sẵn'),
          ),
        ),
      ],
    ),
  ];

  List<Widget> _on(
    BuildContext context,
    SyncCode code,
    SyncStatus status,
    bool running,
  ) {
    final theme = Theme.of(context);
    return [
      // Mã hiện to, bấm là chép — máy sau cần gõ lại đúng chuỗi này.
      InkWell(
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: code.pretty));
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Đã chép mã đồng bộ.')),
            );
          }
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  code.pretty,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: 'monospace',
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(
                Icons.copy_outlined,
                size: 18,
                color: theme.colorScheme.outline,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: running ? null : onSyncNow,
              icon: running
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync, size: 18),
              label: Text(running ? 'Đang đồng bộ...' : 'Đồng bộ ngay'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: running ? null : onDisable,
              icon: const Icon(Icons.link_off, size: 18),
              label: const Text('Tắt'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        _statusLine(status),
        style: theme.textTheme.bodySmall?.copyWith(
          color: status.phase == SyncPhase.error
              ? theme.colorScheme.error
              : theme.colorScheme.outline,
        ),
      ),
    ];
  }

  static String _statusLine(SyncStatus status) {
    if (status.phase == SyncPhase.error) return status.message;
    final at = status.lastSyncAt;
    if (at == null) return 'Chưa đồng bộ lần nào.';
    return 'Đồng bộ lần cuối: ${_when(at)}.';
  }

  static String _when(DateTime at) {
    final gap = DateTime.now().difference(at);
    if (gap.inMinutes < 1) return 'vừa xong';
    if (gap.inHours < 1) return '${gap.inMinutes} phút trước';
    if (gap.inDays < 1) return '${gap.inHours} giờ trước';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(at.day)}/${two(at.month)} ${two(at.hour)}:${two(at.minute)}';
  }
}

/// Hỏi mã đồng bộ của máy kia. Trả `null` nếu huỷ.
///
/// Kiểm mã ngay khi gõ (chứ không đợi bấm nút) vì gõ sai một ký tự là trỏ sang
/// một document hoàn toàn khác — im lặng tạo ra tủ truyện trống thay vì báo lỗi
/// sẽ khiến người dùng tưởng đồng bộ hỏng.
Future<SyncCode?> askSyncCode(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<SyncCode>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) {
        final parsed = SyncCode.tryParse(controller.text);
        return AlertDialog(
          title: const Text('Nhập mã đồng bộ'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Mở app ở máy đã bật đồng bộ, chép mã ở đó rồi gõ vào đây.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  letterSpacing: 1.2,
                ),
                decoration: const InputDecoration(
                  hintText: 'XXXX-XXXX-XXXX-XXXX-XXXX',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Huỷ'),
            ),
            FilledButton(
              onPressed: parsed == null
                  ? null
                  : () => Navigator.pop(dialogContext, parsed),
              child: const Text('Kết nối'),
            ),
          ],
        );
      },
    ),
  );
}

/// Xác nhận trước khi tắt đồng bộ — nói rõ cái gì mất, cái gì không.
Future<bool?> askDisableSync(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    title: const Text('Tắt đồng bộ?'),
    content: const Text(
      'Máy này sẽ quên mã đồng bộ. Tủ truyện và tiến độ trên máy vẫn còn '
      'nguyên, dữ liệu trên mạng cũng không bị xoá — gõ lại đúng mã là kết '
      'nối lại được.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: const Text('Huỷ'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(dialogContext, true),
        child: const Text('Tắt'),
      ),
    ],
  ),
);
