import 'package:flutter/material.dart';

import '../../../services/epub/epub_download_service.dart';
import 'section_shared.dart';

/// Khối truyện đang tải / chờ tải — lắng nghe trực tiếp service.
class DownloadingSection extends StatelessWidget {
  /// Huỷ một truyện theo [bookId] — do `download_page` cấp để section gọn.
  final ValueChanged<String> onCancel;

  const DownloadingSection({super.key, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final service = EpubDownloadService.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('Đang tải'),
        ValueListenableBuilder<EpubJobStatus?>(
          valueListenable: service.status,
          builder: (context, s, _) {
            final active = s != null && s.phase != EpubPhase.done;
            return ValueListenableBuilder<List<EpubPendingJob>>(
              valueListenable: service.pending,
              builder: (context, queued, _) {
                if (!active && queued.isEmpty) {
                  return Muted('Không có truyện nào đang tải.');
                }
                return Column(
                  children: [
                    if (active)
                      _ActiveCard(
                        status: s,
                        onCancel: () => onCancel(s.bookId),
                      ),
                    for (final t in queued)
                      _QueuedTile(job: t, onCancel: () => onCancel(t.bookId)),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _ActiveCard extends StatelessWidget {
  final EpubJobStatus status;
  final VoidCallback onCancel;
  const _ActiveCard({required this.status, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = status;
    final value = s.total == 0 ? null : s.done / s.total;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.title.isEmpty ? 'Truyện' : s.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                // Huỷ truyện đang tải (không đụng các mục chờ phía sau).
                IconButton(
                  tooltip: 'Huỷ',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: onCancel,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                if (s.phase == EpubPhase.waitingWifi) ...[
                  Icon(
                    Icons.wifi_off,
                    size: 15,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(_label(s), style: theme.textTheme.bodySmall),
                ),
              ],
            ),
            // Chờ WiFi thì chưa có tiến độ để hiện.
            if (s.phase != EpubPhase.waitingWifi) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: value),
              const SizedBox(height: 6),
              Text(
                '${s.done}/${s.total} chương',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _label(EpubJobStatus s) => switch (s.phase) {
    EpubPhase.listing => 'Đang lấy danh sách chương…',
    EpubPhase.downloading => 'Đang tải chương…',
    EpubPhase.error => s.message ?? 'Có lỗi khi tải.',
    EpubPhase.done => 'Đã tải xong.',
    EpubPhase.waitingWifi => 'Đang chờ WiFi để tải…',
  };
}

class _QueuedTile extends StatelessWidget {
  final EpubPendingJob job;
  final VoidCallback onCancel;
  const _QueuedTile({required this.job, required this.onCancel});

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    leading: const Icon(Icons.schedule),
    title: Text(job.title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: const Text('Chờ tải'),
    trailing: IconButton(
      tooltip: 'Huỷ',
      visualDensity: VisualDensity.compact,
      icon: const Icon(Icons.close, size: 20),
      onPressed: onCancel,
    ),
  );
}

/// Khối truyện đã tải xong về máy.
