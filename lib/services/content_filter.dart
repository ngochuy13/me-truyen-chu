import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier, immutable;
import 'package:shared_preferences/shared_preferences.dart';

import 'json.dart';

/// Một quy tắc lọc nội dung chương: tìm [find], thay bằng [replace] (rỗng =
/// xoá). Dùng để dẹp chữ quảng cáo / watermark mà nguồn chèn vào giữa truyện.
@immutable
class ContentRule {
  /// Khoá ổn định của quy tắc (millis lúc tạo).
  final int id;
  final String find;
  final String replace;

  /// `true` = [find] là biểu thức chính quy; `false` = cụm chữ thường.
  final bool regex;
  final bool enabled;

  const ContentRule({
    required this.id,
    required this.find,
    this.replace = '',
    this.regex = false,
    this.enabled = true,
  });

  /// Biên dịch [find]. Luôn không phân biệt hoa/thường: nguồn hay chèn cùng
  /// một câu quảng cáo với cách viết hoa khác nhau. Trả `null` nếu regex sai.
  RegExp? compile() {
    if (find.isEmpty) return null;
    try {
      return RegExp(
        regex ? find : RegExp.escape(find),
        caseSensitive: false,
        unicode: true,
      );
    } on FormatException {
      return null;
    }
  }

  /// Lỗi cú pháp của [find] (để báo ngay trong ô nhập), `null` nếu hợp lệ.
  static String? validate(String find, {required bool regex}) {
    if (find.trim().isEmpty) return 'Nhập chữ cần tìm';
    if (!regex) return null;
    try {
      RegExp(find, unicode: true);
      return null;
    } on FormatException catch (e) {
      return 'Biểu thức sai: ${e.message}';
    }
  }

  ContentRule copyWith({
    String? find,
    String? replace,
    bool? regex,
    bool? enabled,
  }) => ContentRule(
    id: id,
    find: find ?? this.find,
    replace: replace ?? this.replace,
    regex: regex ?? this.regex,
    enabled: enabled ?? this.enabled,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'find': find,
    'replace': replace,
    'regex': regex,
    'enabled': enabled,
  };

  static ContentRule? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final find = Json.text(raw['find']);
    if (find.isEmpty) return null;
    return ContentRule(
      id: Json.integer(raw['id']),
      find: find,
      replace: Json.text(raw['replace']),
      regex: raw['regex'] == true,
      enabled: raw['enabled'] != false,
    );
  }
}

/// Áp một bộ quy tắc lên các đoạn văn — thuần, không đụng đĩa, để test được.
class ContentFilter {
  ContentFilter(List<ContentRule> rules)
    : _compiled = [
        for (final r in rules)
          if (r.enabled)
            if (r.compile() case final re?) (re, r.replace, r.regex),
      ];

  final List<(RegExp, String, bool)> _compiled;

  bool get isEmpty => _compiled.isEmpty;

  /// Đoạn nào bị lọc tới trắng trơn thì bỏ hẳn, khỏi để lại khoảng trống.
  List<String> apply(List<String> paragraphs) {
    if (isEmpty) return paragraphs;
    return [
      for (final p in paragraphs)
        if (_applyOne(p).trim() case final out when out.isNotEmpty) out,
    ];
  }

  String _applyOne(String text) {
    var out = text;
    for (final (re, replace, isRegex) in _compiled) {
      out = isRegex
          ? out.replaceAllMapped(re, (m) => _expand(replace, m))
          : out.replaceAll(re, replace);
    }
    return out;
  }

  /// Thay `$1`, `$2`... trong chuỗi thay thế bằng nhóm bắt tương ứng.
  static String _expand(String template, Match m) =>
      template.replaceAllMapped(RegExp(r'\$(\d)'), (g) {
        final i = int.parse(g[1]!);
        return i <= m.groupCount ? (m[i] ?? '') : g[0]!;
      });
}

/// Kho quy tắc lọc nội dung (dùng chung cho mọi truyện, mọi nguồn).
class ContentRuleStore {
  ContentRuleStore(this._sp);

  final SharedPreferences _sp;

  static const _kKey = 'reader_content_rules';

  /// Tăng mỗi lần bộ quy tắc đổi — trình đọc đang mở nghe để lọc lại ngay.
  final ValueNotifier<int> revision = ValueNotifier(0);

  List<ContentRule> get rules {
    final raw = _sp.getString(_kKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final v = jsonDecode(raw);
      if (v is! List) return const [];
      return v.map(ContentRule.fromJson).whereType<ContentRule>().toList();
    } on FormatException {
      return const [];
    }
  }

  ContentFilter get filter => ContentFilter(rules);

  /// Thêm mới hoặc thay quy tắc cùng [ContentRule.id].
  Future<void> upsert(ContentRule rule) {
    final list = rules.toList();
    final i = list.indexWhere((r) => r.id == rule.id);
    if (i < 0) return save([...list, rule]);
    list[i] = rule;
    return save(list);
  }

  Future<void> remove(ContentRule rule) => save([
    for (final r in rules)
      if (r.id != rule.id) r,
  ]);

  Future<void> save(List<ContentRule> list) async {
    await _sp.setString(_kKey, jsonEncode([for (final r in list) r.toJson()]));
    revision.value++;
  }

  /// Dạng thô cho gói sao lưu tuỳ chọn.
  List<Map<String, Object>> export() => [for (final r in rules) r.toJson()];

  /// Đè bằng bản trong gói sao lưu (nhánh "phục hồi cài đặt").
  Future<void> restore(Object? raw) async {
    if (raw is! List) return;
    await save(raw.map(ContentRule.fromJson).whereType<ContentRule>().toList());
  }
}
