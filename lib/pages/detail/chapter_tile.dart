import 'package:flutter/material.dart';

import '../../models/chapter.dart';

class ChapterTile extends StatelessWidget {
  final Chapter chapter;
  final VoidCallback onTap;
  const ChapterTile({super.key, required this.chapter, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: onTap,
      dense: true,
      leading: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '${chapter.index}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
      title: Text(
        chapter.name.isEmpty ? 'Chương ${chapter.index}' : chapter.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium,
      ),
      trailing: Icon(
        chapter.isLocked ? Icons.lock_outline : Icons.chevron_right,
        size: 18,
        color: theme.colorScheme.outline,
      ),
    );
  }
}
