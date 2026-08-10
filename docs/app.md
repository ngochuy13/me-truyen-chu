# Kiến trúc ứng dụng

App Flutter (`metruyen_moi`), Material 3, chạy được **Windows / Android / iOS / Web**.
Không dùng package quản lý state nặng — chỉ `ChangeNotifier` + `setState`, đủ gọn cho quy mô này.

## Sơ đồ layer

```
┌─────────────────────────────────────────────┐
│  pages/  (UI theo màn hình)                  │
│  home · detail · reader · reading · account  │
└───────────────┬─────────────────────────────┘
                │ gọi
┌───────────────▼─────────────────────────────┐
│  services/  (logic & IO)                     │
│  MeTruyenApi · ChapterCrypto · AuthController │
│  Prefs                                        │
└───────────────┬─────────────────────────────┘
                │ trả về
┌───────────────▼─────────────────────────────┐
│  models/  (dữ liệu bất biến, fromJson)       │
│  Story · Chapter · ChapterContent · Reading  │
│  AppUser                                      │
└─────────────────────────────────────────────┘
   widgets/ · theme/ · utils/  dùng chung
```

## Cấu trúc thư mục `lib/`

| Đường dẫn | Vai trò |
|-----------|---------|
| `config.dart` | Hằng số toàn cục — `AppConfig.apiBaseUrl`. |
| `main.dart` | Bootstrap: khởi tạo services, `RootShell` (điều hướng), `AppScrollBehavior` (kéo chuột trên desktop), theme. |
| **models/** | | |
| `story.dart` | `Story` + `Poster` (bìa nhiều cỡ). Parse khoan dung (String↔num, author list/object). |
| `chapter.dart` | `Chapter` (metadata chương). |
| `chapter_content.dart` | `ChapterContent` (đã giải mã, `paragraphs`, `nextId`/`prevId`). |
| `reading.dart` | `Reading` (truyện + tiến độ), getter `remaining`. |
| `app_user.dart` | `AppUser` (hồ sơ đã đăng nhập). |
| **services/** | | |
| `metruyen_api.dart` | Client REST: header, phân trang, enum bộ lọc, xử lý lỗi. **Trái tim của app.** |
| `chapter_crypto.dart` | Giải mã DRM chương (AES-128-CBC tương thích CryptoJS). |
| `auth.dart` | `AuthController` (ChangeNotifier): login/logout/restore, đồng bộ token vào API. |
| `prefs.dart` | `Prefs`: lưu bộ lọc, cỡ chữ, theme đọc, phiên đăng nhập qua `shared_preferences`. |
| **pages/** | | |
| `home_page.dart` | Danh sách truyện + bộ lọc + carousel nổi bật. Lưới/​danh sách theo bề rộng. |
| `detail_page.dart` | Chi tiết truyện. **Desktop:** 2 cột (thông tin \| danh sách chương). Nút "Đọc tiếp", dải "Cùng tác giả" / "Cùng đăng bởi". |
| `reader_page.dart` | Trình đọc: cỡ chữ, 3 theme (Sáng/Vàng/Tối), điều hướng chương, `trackReading`. |
| `reading_page.dart` | Danh sách "Đang đọc" (cần đăng nhập). |
| `account_page.dart` | Đăng nhập / hồ sơ người dùng. |
| **widgets/** | `glass.dart` (GlassContainer, LiquidBackground), `story_list_tile.dart` (StoryListTile + StoryPosterCard), `story_cover.dart`, `status_views.dart` (loading/empty/error), `related_stories.dart` (dải truyện gợi ý ở trang chi tiết), `app_logo.dart`. |
| **theme/** | `app_theme.dart` — hệ thống thiết kế (xem [style-guide.md](style-guide.md)). |
| **utils/** | `responsive.dart` (Breakpoints, ContentWidth), `formatters.dart` (định dạng số lượt xem…). |

## Luồng dữ liệu chính

**Đọc 1 chương** (ví dụ điển hình nhất):

```
ReaderPage._load()
  → api.fetchChapterContent(id)
      → sinh hash 16 ký tự (ChapterCrypto.randomHash)
      → GET /chapters/{id}?hash=...        (lấy base64)
      → ChapterCrypto.decrypt(content, hash)  (AES giải mã)
      → tách \n thành paragraphs
  → hiển thị
  → api.trackReading(id)  (POST /readings, ngầm — lưu tiến độ)
```

**Khởi động app:**

```
main() → Prefs.load() → MeTruyenApi() → AuthController.restore()
       → nếu có token đã lưu: gán vào api, GET /account
       → runApp(RootShell)
```

## Điều hướng & responsive

- **`RootShell`** đổi bố cục theo bề rộng (`Breakpoints`):
  - rộng (≥720px): **NavigationRail** bên trái (desktop).
  - hẹp: **NavigationBar** dưới cùng (phone).
- Số cột lưới truyện: `Breakpoints.storyColumns(width)` → 1/2/3/4/5 cột.
- `ContentWidth` giới hạn bề rộng nội dung (mặc định 1200px) để dễ đọc trên màn rộng.
- `AppScrollBehavior` bật kéo bằng chuột/trackpad/stylus (mặc định Flutter desktop không cho kéo).

## Bền vững & khử lỗi (bài học đã gặp)

| Vấn đề | Cách xử lý |
|--------|-----------|
| API lặp trang (chương / truyện trùng) | Khử trùng bằng `Set<int>` id + điều kiện dừng phân trang. |
| `next`/`previous` là số **hoặc** object | Helper `_chapterId()` chấp nhận cả hai. |
| `review_score` là chuỗi | `Story._asInt/_asDouble` tolerant String. |
| Chương "trắng" | Bắt cả `ApiException` lẫn lỗi chung trong reader. |
| Ảnh bìa nhảy cao/thấp | `AspectRatio(3/4)` cố định cho bìa + `Expanded` cho text. |
| Top bar khó đọc khi scroll | App bar kính mờ (`BackdropFilter` + surface bán trong suốt). |

## Chạy & build

```bash
cd metruyen_moi
flutter pub get
flutter run -d windows        # hoặc -d chrome / <device android>
flutter analyze               # phải "No issues found!"
flutter pub run flutter_launcher_icons   # sinh icon launcher
```

> 💡 Trên Windows, nếu build lỗi `LNK1168` → tiến trình cũ còn chạy:
> `Get-Process metruyen_moi | Stop-Process -Force` rồi build lại.

## Phụ thuộc (pubspec)

| Package | Dùng cho |
|---------|----------|
| `http` | Gọi REST API. |
| `crypto` | SHA1 (suy khoá giải mã). |
| `encrypt` | AES-128-CBC giải mã chương. |
| `shared_preferences` | Lưu bộ lọc, phiên, tuỳ chọn đọc. |
| `google_fonts` | Be Vietnam Pro (UI) + Noto Serif (đọc). |
| `flutter_launcher_icons` (dev) | Sinh icon launcher đa nền tảng. |

## Bảo mật

> ⚠️ **Không commit bí mật thật.** Trước khi push cần rà:
> - Mật khẩu / email không được hardcode trong `account_page.dart`.
> - Token API không nằm trong file JS/nguồn nào.
> - Token GitHub không lọt vào lịch sử commit.
>
> Token lưu runtime nên đặt trong `shared_preferences` (đã làm), không trong mã nguồn.
