import 'package:flutter/material.dart';

import '../../theme/reader/reader_theme.dart';

/// Ô tìm chương trong mục lục của trình đọc — nhuộm theo tông nền đang đọc.
class ChapterSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ReaderTheme theme;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  const ChapterSearchField({
    super.key,
    required this.controller,
    required this.theme,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final onBg = theme.text;
    final hint = onBg.withValues(alpha: 0.45);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.go,
        style: TextStyle(color: onBg, fontSize: 15),
        cursorColor: onBg,
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Số chương hoặc tên chương',
          hintStyle: TextStyle(color: hint),
          prefixIcon: Icon(Icons.search, color: hint, size: 20),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Xoá',
                    icon: Icon(Icons.close, color: hint, size: 18),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
          filled: true,
          fillColor: onBg.withValues(alpha: 0.06),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}
