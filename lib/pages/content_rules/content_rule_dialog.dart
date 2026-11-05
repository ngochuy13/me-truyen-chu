import 'package:flutter/material.dart';

import '../../services/content_filter.dart';

/// Hộp thoại thêm/sửa một quy tắc lọc. [initial] = sửa; [prefillFind] = thêm
/// mới với sẵn chữ cần tìm (vd từ đoạn văn vừa nhấn giữ trong trình đọc).
/// Trả về quy tắc đã lưu, hoặc `null` nếu huỷ.
Future<ContentRule?> showContentRuleDialog(
  BuildContext context, {
  ContentRule? initial,
  String? prefillFind,
}) {
  return showDialog<ContentRule>(
    context: context,
    builder: (_) =>
        _ContentRuleDialog(initial: initial, prefillFind: prefillFind),
  );
}

class _ContentRuleDialog extends StatefulWidget {
  final ContentRule? initial;
  final String? prefillFind;

  const _ContentRuleDialog({this.initial, this.prefillFind});

  @override
  State<_ContentRuleDialog> createState() => _ContentRuleDialogState();
}

class _ContentRuleDialogState extends State<_ContentRuleDialog> {
  late final TextEditingController _find = TextEditingController(
    text: widget.initial?.find ?? widget.prefillFind?.trim() ?? '',
  );
  late final TextEditingController _replace = TextEditingController(
    text: widget.initial?.replace ?? '',
  );
  late bool _regex = widget.initial?.regex ?? false;
  String? _error;

  @override
  void dispose() {
    _find.dispose();
    _replace.dispose();
    super.dispose();
  }

  void _save() {
    final find = _find.text;
    final error = ContentRule.validate(find, regex: _regex);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final base =
        widget.initial ??
        ContentRule(id: DateTime.now().millisecondsSinceEpoch, find: find);
    Navigator.of(
      context,
    ).pop(base.copyWith(find: find, replace: _replace.text, regex: _regex));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? 'Thêm quy tắc lọc' : 'Sửa quy tắc'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _find,
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Chữ cần tìm',
                helperText: 'Bỏ bớt phần không phải rác cho khớp đúng chỗ',
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _replace,
              decoration: const InputDecoration(
                labelText: 'Thay bằng',
                helperText: 'Để trống = xoá đi',
              ),
            ),
            const SizedBox(height: 4),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Biểu thức chính quy'),
              subtitle: const Text(
                r'Cho người rành regex; dùng $1, $2 để giữ nhóm',
              ),
              value: _regex,
              onChanged: (v) => setState(() {
                _regex = v;
                _error = null;
              }),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(onPressed: _save, child: const Text('Lưu')),
      ],
    );
  }
}
