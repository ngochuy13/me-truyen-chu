/// Thể loại truyện (`/category`). Lọc `/book?categories={id}` bằng `_id`.
class Category {
  final String id;
  final String name;
  final String slug;
  final int totalBooks;

  const Category({
    required this.id,
    required this.name,
    required this.slug,
    this.totalBooks = 0,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slugId']?.toString() ?? '',
      totalBooks: (json['totalBooks'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  bool operator ==(Object other) => other is Category && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

/// Mục "tất cả thể loại" (id rỗng = không lọc).
const Category kAllCategories = Category(id: '', name: 'Thể loại', slug: '');

/// Thể loại tĩnh cho backend lonoapp/metruyencv (id là `genres.id`).
/// Dùng làm bộ lọc `filter[genres.id]` — không có endpoint liệt kê ổn định.
const List<Category> kLonoGenres = [
  Category(id: '1', name: 'Tiên Hiệp', slug: ''),
  Category(id: '2', name: 'Kiếm Hiệp', slug: ''),
  Category(id: '3', name: 'Ngôn Tình', slug: ''),
  Category(id: '4', name: 'Đam Mỹ', slug: ''),
  Category(id: '5', name: 'Quan Trường', slug: ''),
  Category(id: '6', name: 'Võ Hiệp', slug: ''),
  Category(id: '7', name: 'Tiểu Thuyết', slug: ''),
  Category(id: '8', name: 'Đô Thị', slug: ''),
  Category(id: '9', name: 'Khoa Huyễn', slug: ''),
  Category(id: '10', name: 'Huyền Huyễn', slug: ''),
  Category(id: '11', name: 'Dị Giới', slug: ''),
  Category(id: '12', name: 'Dị Năng', slug: ''),
  Category(id: '13', name: 'Quân Sự', slug: ''),
  Category(id: '14', name: 'Lịch Sử', slug: ''),
  Category(id: '15', name: 'Xuyên Không', slug: ''),
  Category(id: '16', name: 'Trọng Sinh', slug: ''),
  Category(id: '17', name: 'Trinh Thám', slug: ''),
  Category(id: '18', name: 'Thám Hiểm', slug: ''),
  Category(id: '19', name: 'Linh Dị', slug: ''),
  Category(id: '20', name: 'Light Novel', slug: ''),
];
