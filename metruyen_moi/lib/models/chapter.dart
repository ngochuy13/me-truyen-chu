/// Một chương trong danh sách chương (`/chapter?bookId=`).
class Chapter {
  final String id;
  final String name;
  final int index; // `number`
  final int wordCount;
  final int viewCount;
  final bool isLocked;

  const Chapter({
    required this.id,
    required this.name,
    required this.index,
    required this.wordCount,
    required this.viewCount,
    required this.isLocked,
  });

  factory Chapter.fromJson(Map<String, dynamic> json) {
    return Chapter(
      id: json['_id']?.toString() ?? '',
      name: (json['name']?.toString() ?? '').trim(),
      index: (json['number'] as num?)?.toInt() ?? 0,
      wordCount: (json['wordCount'] as num?)?.toInt() ?? 0,
      viewCount: (json['totalViews'] as num?)?.toInt() ?? 0,
      isLocked: json['isLock'] == true ||
          ((json['price'] as num?)?.toInt() ?? 0) > 0,
    );
  }

  /// Chương từ backend lonoapp (id số, `index`, `is_locked`, `unlock_price`).
  factory Chapter.fromLono(Map<String, dynamic> json) {
    return Chapter(
      id: (json['id'] ?? '').toString(),
      name: (json['name']?.toString() ?? '').trim(),
      index: (json['index'] as num?)?.toInt() ?? 0,
      wordCount: (json['word_count'] as num?)?.toInt() ?? 0,
      viewCount: (json['view_count'] as num?)?.toInt() ?? 0,
      isLocked: json['is_locked'] == true ||
          ((json['unlock_price'] as num?)?.toInt() ?? 0) > 0,
    );
  }
}

/// Mục rút gọn từ `/chapter/select-list` — đủ để điều hướng chương trước/sau.
class ChapterNavItem {
  final String id;
  final int number;
  final bool isLocked;

  const ChapterNavItem({
    required this.id,
    required this.number,
    required this.isLocked,
  });

  factory ChapterNavItem.fromJson(Map<String, dynamic> json) {
    return ChapterNavItem(
      id: (json['value'] ?? json['_id'])?.toString() ?? '',
      number: (json['number'] as num?)?.toInt() ?? 0,
      isLocked: json['isLock'] == true,
    );
  }

  /// Từ danh sách chương lonoapp (id số, `index`).
  factory ChapterNavItem.fromLono(Map<String, dynamic> json) {
    return ChapterNavItem(
      id: (json['id'] ?? '').toString(),
      number: (json['index'] as num?)?.toInt() ?? 0,
      isLocked: json['is_locked'] == true,
    );
  }
}
