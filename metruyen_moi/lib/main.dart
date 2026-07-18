import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const MeTruyenApp());

class MeTruyenApp extends StatelessWidget {
  const MeTruyenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Truyện Mới Nhất',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.deepOrange,
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      home: const StoryListPage(),
    );
  }
}

/// Một truyện lấy từ API metruyencv.
class Story {
  final int id;
  final String name;
  final String slug;
  final String author;
  final String statusName;
  final int latestIndex;
  final String synopsis;
  final String poster;

  Story({
    required this.id,
    required this.name,
    required this.slug,
    required this.author,
    required this.statusName,
    required this.latestIndex,
    required this.synopsis,
    required this.poster,
  });

  factory Story.fromJson(Map<String, dynamic> json) {
    final poster = json['poster'];
    final authorList = json['author'];
    String authorName = 'Đang cập nhật';
    if (authorList is List && authorList.isNotEmpty) {
      authorName = authorList.first['name']?.toString() ?? authorName;
    } else if (json['author_name'] != null) {
      authorName = json['author_name'].toString();
    }
    return Story(
      id: json['id'] as int,
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      author: authorName,
      statusName: json['status_name']?.toString() ?? '',
      latestIndex: (json['latest_index'] as num?)?.toInt() ?? 0,
      synopsis: json['synopsis']?.toString() ?? '',
      poster: (poster is Map ? poster['150'] : null)?.toString() ?? '',
    );
  }
}

class MeTruyenApi {
  static const _base = 'https://backend.metruyencv.com/api';

  /// Lấy danh sách truyện mới nhất (sắp xếp theo ngày đăng giảm dần).
  static Future<List<Story>> fetchNewest({int page = 1, int limit = 20}) async {
    final uri = Uri.parse(
      '$_base/books?limit=$limit&page=$page&sort=-published_at',
    );
    final res = await http.get(uri, headers: const {
      'accept': 'application/json, text/plain, */*',
      'x-app': 'MeTruyenChu',
      'Referer': 'https://metruyencv.com/',
    });
    if (res.statusCode != 200) {
      throw Exception('Lỗi API ${res.statusCode}');
    }
    final body = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final data = body['data'] as List<dynamic>? ?? [];
    return data
        .map((e) => Story.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

class StoryListPage extends StatefulWidget {
  const StoryListPage({super.key});

  @override
  State<StoryListPage> createState() => _StoryListPageState();
}

class _StoryListPageState extends State<StoryListPage> {
  final List<Story> _stories = [];
  final ScrollController _scroll = ScrollController();
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (_scroll.position.pixels >=
          _scroll.position.maxScrollExtent - 300) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await MeTruyenApi.fetchNewest(page: _page);
      setState(() {
        _stories.addAll(list);
        _page++;
        _hasMore = list.isNotEmpty;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _stories.clear();
      _page = 1;
      _hasMore = true;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Truyện Mới Nhất'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_stories.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_stories.isEmpty && _error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 8),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            FilledButton(onPressed: _load, child: const Text('Thử lại')),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        controller: _scroll,
        itemCount: _stories.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          if (index >= _stories.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return _StoryTile(story: _stories[index]);
        },
      ),
    );
  }
}

class _StoryTile extends StatelessWidget {
  final Story story;
  const _StoryTile({required this.story});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: story.poster.isEmpty
            ? const SizedBox(width: 50, height: 70, child: Icon(Icons.book))
            : Image.network(
                story.poster,
                width: 50,
                height: 70,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const SizedBox(width: 50, height: 70, child: Icon(Icons.book)),
              ),
      ),
      title: Text(
        story.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Text('Tác giả: ${story.author}',
              maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('Chương ${story.latestIndex} • ${story.statusName}',
              style: TextStyle(color: Theme.of(context).colorScheme.primary)),
        ],
      ),
      onTap: () => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          builder: (_, controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.all(16),
            children: [
              Text(story.name,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text('Tác giả: ${story.author}'),
              const SizedBox(height: 12),
              Text(story.synopsis.isEmpty
                  ? 'Chưa có giới thiệu.'
                  : story.synopsis),
            ],
          ),
        ),
      ),
    );
  }
}
