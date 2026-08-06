# Thêm một nguồn truyện mới

App gom mọi nguồn về **một hợp đồng chung** để bốn màn chính chạy y hệt nhau:

| Màn | Cần gì từ nguồn |
|-----|-----------------|
| **Danh sách** (mới cập nhật + lọc) | `fetchStories`, `searchStories`, `fetchCategories`, `fetchStoryDetail`, `fetchChapters`, `fetchChapterSelectList`, `fetchChapterContent` |
| **Xếp hạng** | `fetchRanking` |
| **Đang đọc** | `trackReading`, `fetchReadings`, `fetchBookProgress` |
| **Tài khoản** | `login`, `register`, `restoreSession`, `fetchAccount` |

Thêm nguồn = **thêm một thư mục + một dòng**. Không đụng `models/`, không đụng
`pages/`.

## Kiến trúc

```
lib/services/
├── json.dart                     đọc JSON khoan dung, mọi mapper dùng chung
├── novel_backend.dart            HỢP ĐỒNG (interface) của một nguồn
├── metruyen_api.dart             facade: giữ nguồn đang chọn, UI chỉ gọi lớp này
├── source/
│   ├── novel_source.dart         mô tả nguồn (id, nhãn, host, khả năng, build)
│   ├── source_capabilities.dart  nguồn làm được gì -> UI ẩn/hiện theo
│   ├── source_http.dart          mixin: URL + header + timeout + log + retry 401
│   ├── source_mapper.dart        HỢP ĐỒNG dịch JSON -> model
│   └── source_registry.dart      danh bạ nguồn
└── sources/
    ├── metruyenchu/              ┐ mỗi nguồn một thư mục:
    │   ├── metruyenchu_backend.dart   gọi HTTP + khai NovelSource
    │   ├── metruyenchu_mapper.dart    JSON của nguồn -> model của app
    │   └── metruyenchu_crypto.dart    giải mã nội dung (nếu nguồn có mã hoá)
    └── metruyencv/               ┘
```

Vì sao tách `mapper` khỏi `models/`: model là **dữ liệu thuần**, không biết
nguồn nào tồn tại. Trước đây mỗi model phải đẻ thêm một factory `fromXxx` cho
từng nguồn — tới nguồn thứ ba là phải sửa cả sáu file model.

## Các bước

### 1. `sources/<tên>/<tên>_mapper.dart`

Dịch JSON thô sang model dùng chung. Dùng `Json.*` để nuốt kiểu lệch chuẩn
(id lúc số lúc chuỗi, điểm lúc `8.5` lúc `"8.5"`, ảnh lúc chuỗi lúc mảng).

```dart
class AbcMapper extends SourceMapper {
  const AbcMapper();

  @override
  Story story(JsonMap json) => Story(
        id: Json.text(json['id']),
        name: Json.text(json['title']),
        latestIndex: Json.integer(json['chapters']),
        poster: Poster(url: Json.httpUrl(json['cover'])),
        // ...
      );

  // category, chapter, chapterNav, user, reading, chapterContent
}
```

`SourceMapper` đã cho sẵn `stories()`, `chapters()`, `readings()`… để map cả
mảng — không cần tự viết vòng lặp.

### 2. `sources/<tên>/<tên>_backend.dart`

Hiện thực `NovelBackend`, trộn `SourceHttp` để khỏi viết lại phần gọi mạng, rồi
khai `NovelSource`:

```dart
const NovelSource kAbcSource = NovelSource(
  id: 'abc',                    // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện ABC',
  host: 'api.abc.com',
  description: 'Truyện tiếng Việt',
  capabilities: SourceCapabilities(
    register: false,            // nguồn không cho đăng ký trong app
    genderFilter: true,
  ),
  build: AbcBackend.new,
);

class AbcBackend extends NovelBackend with SourceHttp {
  AbcBackend({http.Client? client}) : httpClient = client ?? http.Client();

  @override
  final http.Client httpClient;
  @override
  String get baseUrl => 'https://api.abc.com';
  @override
  String get logName => 'ABC';

  final SourceMapper _map = const AbcMapper();

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
        'accept': 'application/json',
        if (json) 'content-type': 'application/json',
        if (auth && authToken != null) 'authorization': 'Bearer $authToken',
      };

  /// Bóc envelope riêng của nguồn.
  @override
  dynamic unwrap(http.Response res) { /* ... */ }

  @override
  Future<List<Story>> fetchStories({required StoryFilter filter, int page = 1}) async {
    final data = await get('books', {'page': page});   // get/post do mixin lo
    return _map.stories(data);
  }
  // ...
}
```

`SourceHttp` lo sẵn: dựng URL + query, timeout 20s, log khi debug, quy lỗi mạng
về `ApiException` tiếng Việt, và thử lại **một lần** khi 401 nếu nguồn có cài
`refreshExpiredToken()` (metruyenchu dùng để làm mới idToken Firebase).

> ⚠️ `id` là khoá lưu **phiên đăng nhập** và **nguồn đang chọn**. Đổi id =
> người dùng bị đăng xuất. (Nguồn MeTruyenCV vẫn giữ `id: 'lono'` vì lý do này
> dù tên cũ đã bỏ.)

### 3. Đăng ký

```dart
// lib/services/source/source_registry.dart
static const List<NovelSource> all = [
  kMetruyenChuSource,
  kMetruyenCvSource,
  kAbcSource,          // <- đúng một dòng
];
```

Xong. Bộ chọn nguồn ở tab Tài khoản, chỗ lưu phiên và smoke test đều tự chạy
theo `SourceRegistry.all`.

## Khả năng (`SourceCapabilities`)

Khai đúng nguồn làm được gì, UI tự thích ứng — **đừng** thêm `if (source.id ==
'abc')` vào widget.

| Cờ | Mặc định | Tắt thì |
|----|:--------:|---------|
| `register` | `true` | Màn Tài khoản ẩn nút "Đăng ký" |
| `search` | `true` | Ẩn tìm kiếm |
| `ranking` | `true` | Màn Xếp hạng báo không hỗ trợ |
| `statusFilter` | `true` | Ẩn chip Đang ra / Hoàn thành |
| `categoryFilter` | `true` | Ẩn menu thể loại |
| `genderFilter` | `false` | Ẩn menu truyện nam / nữ |
| `readingSync` | `true` | Màn Đang đọc báo không đồng bộ |
| `sorts` | đủ 6 `SortOption` | Khai đúng kiểu sắp xếp nguồn làm được; còn 1 mục thì ẩn hẳn menu sắp xếp |

> ⚠️ `sorts` là **danh sách**, không phải cờ bật/tắt. Mặc định là "làm được
> hết", nên nguồn nào chỉ chạy được vài kiểu **phải** khai thu hẹp lại, rồi
> `fetchStories` map `filter.sort` sang tham số của mình (xem
> `_kSorts` trong các file backend). Bỏ quên = UI mời người dùng chọn một kiểu
> sắp xếp mà nguồn im lặng làm ngơ.

## Kiểm thử

| File | Chạy được offline | Kiểm gì |
|------|:-----------------:|---------|
| `test/source_registry_test.dart` | ✅ | id không trùng, `build()` không singleton, `byId` fallback |
| `test/json_test.dart` | ✅ | `Json.*` nuốt được kiểu lệch chuẩn |
| `test/capabilities_ui_test.dart` | ✅ | cờ khả năng thật sự điều khiển UI |
| `test/api_smoke_test.dart` | ❌ cần mạng | duyệt → chi tiết → chương → giải mã, **chạy cho mọi nguồn trong danh bạ** |

Nguồn mới thêm vào `SourceRegistry.all` là smoke test tự chạy cho nó luôn — nếu
mapper sai kiểu hay endpoint đổi, test đỏ ngay.
