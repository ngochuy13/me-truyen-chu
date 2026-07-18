/// Một chương của truyện.
class Chapter {
  final int id;
  final String name;
  final int index;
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
      id: (json['id'] as num).toInt(),
      name: (json['name']?.toString() ?? '').trim(),
      index: (json['index'] as num?)?.toInt() ?? 0,
      wordCount: (json['word_count'] as num?)?.toInt() ?? 0,
      viewCount: (json['view_count'] as num?)?.toInt() ?? 0,
      isLocked: json['is_locked'] == true ||
          ((json['unlock_price'] as num?)?.toInt() ?? 0) > 0,
    );
  }
}
