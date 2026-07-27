import 'package:flutter/material.dart';

import '../models/epub_settings.dart';
import '../services/epub/epub_download_service.dart';
import '../services/prefs.dart';

/// Cấu hình tự tải truyện ra EPUB: bật/tắt + chọn thư mục lưu, kèm trạng thái
/// đang tải của truyện hiện thời.
class DownloadSettingsPage extends StatefulWidget {
  final Prefs prefs;
  const DownloadSettingsPage({super.key, required this.prefs});

  @override
  State<DownloadSettingsPage> createState() => _DownloadSettingsPageState();
}

class _DownloadSettingsPageState extends State<DownloadSettingsPage> {
  late EpubSettings _settings = widget.prefs.epubSettings;
  late final TextEditingController _path =
      TextEditingController(text: _settings.path);

  @override
  void dispose() {
    _path.dispose();
    super.dispose();
  }

  Future<void> _save(EpubSettings next) async {
    setState(() => _settings = next);
    await widget.prefs.saveEpubSettings(next);
    // Tắt tính năng -> dừng mọi việc đang tải ngay.
    if (!next.enabled) EpubDownloadService.instance.cancelAll();
  }

  void _onToggle(bool v) => _save(_settings.copyWith(enabled: v));

  void _onPathSubmitted(String v) => _save(_settings.copyWith(path: v));

  void _resetPath() {
    _path.text = EpubSettings.defaultPath;
    _save(_settings.copyWith(path: EpubSettings.defaultPath));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Tải truyện (EPUB)')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _settings.enabled,
            onChanged: _onToggle,
            title: const Text('Tự tải chương khi đọc'),
            subtitle: const Text(
              'Mỗi truyện mở đọc sẽ tạo một file .epub và tải dần các chương '
              'còn thiếu về đó (mỗi lượt 10 chương).',
            ),
          ),
          const SizedBox(height: 12),
          Text('Thư mục lưu', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          TextField(
            controller: _path,
            onSubmitted: _onPathSubmitted,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              isDense: true,
              hintText: EpubSettings.defaultPath,
              suffixIcon: IconButton(
                tooltip: 'Về mặc định',
                icon: const Icon(Icons.restart_alt),
                onPressed: _resetPath,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Nhập xong nhấn Enter để lưu. Thư mục sẽ được tạo nếu chưa có.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 24),
          Text('Trạng thái', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          ValueListenableBuilder<EpubJobStatus?>(
            valueListenable: EpubDownloadService.instance.status,
            builder: (context, s, _) => _StatusCard(status: s),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final EpubJobStatus? status;
  const _StatusCard({required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = status;
    if (s == null) {
      return Text(
        'Chưa có truyện nào đang tải.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.outline,
        ),
      );
    }
    final progress = s.total == 0 ? null : s.done / s.total;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.title.isEmpty ? 'Truyện' : s.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(_phaseLabel(s), style: theme.textTheme.bodySmall),
            const SizedBox(height: 10),
            LinearProgressIndicator(value: progress),
            const SizedBox(height: 6),
            Text('${s.done}/${s.total} chương', style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  String _phaseLabel(EpubJobStatus s) {
    switch (s.phase) {
      case EpubPhase.listing:
        return 'Đang lấy danh sách chương…';
      case EpubPhase.downloading:
        return 'Đang tải chương…';
      case EpubPhase.done:
        return 'Đã tải xong.';
      case EpubPhase.error:
        return s.message ?? 'Có lỗi khi tải.';
    }
  }
}
