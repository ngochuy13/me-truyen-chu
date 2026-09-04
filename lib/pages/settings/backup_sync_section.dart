import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/backup.dart';
import '../../services/prefs.dart';
import '../../services/sync/sync_code.dart';
import '../../services/sync/sync_service.dart';
import '../download/download_sections.dart';

/// Khối "Sao lưu & đồng bộ" của tab Cài đặt: xuất/nhập file **và** đồng bộ
/// bằng mã, đặt cạnh nhau vì cùng trả lời một câu hỏi — "làm sao có lại dữ
/// liệu ở máy khác?" — chỉ khác thủ công với tự động.
///
/// Tự giữ cờ bận thay vì đẩy lên trang: chỉ mấy nút ở đây bị khoá khi đang
/// chạy, trang không cần biết.
class BackupSyncSection extends StatefulWidget {
  final Prefs prefs;

  const BackupSyncSection({super.key, required this.prefs});

  @override
  State<BackupSyncSection> createState() => _BackupSyncSectionState();
}

class _BackupSyncSectionState extends State<BackupSyncSection> {
  /// Đang xuất/nhập file sao lưu -> khoá nút cho khỏi chạy chồng hai lượt.
  bool _backupBusy = false;
  bool _syncBusy = false;

  // ----- Sao lưu ra file -----

  /// Xuất toàn bộ dữ liệu đọc ra một file JSON do người dùng chọn chỗ lưu.
  Future<void> _exportBackup() async {
    setState(() => _backupBusy = true);
    try {
      final json = BackupService(widget.prefs).exportJson();
      // `bytes` bắt buộc trên Android/iOS và cũng là cách file_picker tự ghi
      // file trên desktop -> truyền luôn, khỏi phải tự mở dart:io theo nền tảng.
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Lưu file sao lưu',
        fileName: BackupService.fileNameFor(DateTime.now()),
        bytes: Uint8List.fromList(utf8.encode(json)),
        type: FileType.custom,
        allowedExtensions: const ['json'],
        lockParentWindow: true,
      );
      if (!mounted) return;
      if (saved == null) return; // người dùng bấm huỷ
      _snack('Đã lưu sao lưu: $saved');
    } catch (e) {
      if (mounted) _snack('Không xuất được file sao lưu: $e');
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  /// Chọn một file sao lưu rồi trộn vào dữ liệu của máy này.
  Future<void> _importBackup() async {
    setState(() => _backupBusy = true);
    try {
      // `withData` để lấy bytes trên cả mobile lẫn desktop — trên Android
      // đường dẫn trả về là URI của SAF, mở bằng dart:io không chắc chắn.
      final picked = await FilePicker.pickFiles(
        dialogTitle: 'Chọn file sao lưu',
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
        lockParentWindow: true,
      );
      if (!mounted || picked == null || picked.files.isEmpty) return; // huỷ
      final bytes = picked.files.first.bytes;
      if (bytes == null) {
        _snack('Không đọc được nội dung file.');
        return;
      }
      // Giải mã + kiểm định dạng TRƯỚC khi hỏi: file hỏng thì đừng bắt người
      // dùng trả lời hộp thoại rồi mới báo lỗi.
      final data = BackupService.decode(utf8.decode(bytes));
      final restoreSettings = await askRestoreSettings(context);
      if (!mounted || restoreSettings == null) return; // huỷ
      final report = await BackupService(
        widget.prefs,
      ).import(data, restoreSettings: restoreSettings);
      if (!mounted) return;
      _snack(
        report.settingsRestored
            ? '${report.summary} Khởi động lại app để áp dụng cài đặt.'
            : report.summary,
      );
    } on BackupFormatException catch (e) {
      if (mounted) _snack(e.message);
    } on FormatException {
      // utf8.decode trên file nhị phân (chọn nhầm .epub chẳng hạn).
      if (mounted) _snack('File không phải văn bản JSON.');
    } catch (e) {
      if (mounted) _snack('Không nhập được file sao lưu: $e');
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  // ----- Đồng bộ nhiều máy -----

  /// Máy đầu tiên: sinh mã mới rồi chạy luôn một lượt để đẩy dữ liệu lên.
  Future<void> _enableSync() => _runSync(
    () => SyncService.instance.enableWith(SyncCode.generate()),
    done: (r) => 'Đã bật đồng bộ. ${r.summary}',
  );

  /// Máy sau: gõ lại mã của máy đầu.
  Future<void> _joinSync() async {
    final code = await askSyncCode(context);
    if (!mounted || code == null) return;
    await _runSync(
      () => SyncService.instance.enableWith(code),
      done: (r) => 'Đã kết nối. ${r.summary}',
    );
  }

  Future<void> _syncNow() =>
      _runSync(SyncService.instance.syncNow, done: (r) => r.summary);

  Future<void> _disableSync() async {
    if (await askDisableSync(context) != true || !mounted) return;
    await SyncService.instance.disable();
    if (mounted) _snack('Đã tắt đồng bộ trên máy này.');
  }

  /// Vỏ chung cho mọi thao tác đồng bộ: khoá nút, chạy, báo kết quả.
  Future<void> _runSync(
    Future<SyncResult> Function() action, {
    required String Function(SyncResult) done,
  }) async {
    setState(() => _syncBusy = true);
    try {
      final result = await action();
      if (!mounted) return;
      _snack(done(result));
    } catch (e) {
      if (mounted) _snack(SyncService.describe(e));
    } finally {
      if (mounted) setState(() => _syncBusy = false);
    }
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Sao lưu file trước, đồng bộ mã sau — cùng thứ tự với me-podcast và
      // me-truyen-tranh, để ba app đọc như một.
      BackupSection(
        busy: _backupBusy,
        onExport: _exportBackup,
        onImport: _importBackup,
      ),
      const SizedBox(height: 24),
      SyncSection(
        busy: _syncBusy,
        onEnable: _enableSync,
        onJoin: _joinSync,
        onSyncNow: _syncNow,
        onDisable: _disableSync,
      ),
    ],
  );
}
