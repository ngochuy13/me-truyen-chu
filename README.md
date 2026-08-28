# Mê Truyện Chữ (metruyen_moi)

Ứng dụng **Flutter** đọc truyện chữ (web novel) trực tuyến, tổng hợp từ nhiều nguồn, kèm trình đọc tuỳ biến, tải EPUB và đồng bộ nhiều thiết bị.

## Tính năng

- **Đa nguồn truyện**: tổng hợp từ hàng chục nguồn (metruyencv, truyenfull, truyendocmoi, truyenchuvip, doctruyenvn, ztruyen, yeutruyen...). Kiến trúc plugin — thêm nguồn mới không cần sửa code lõi.
- **Trang chủ**: hero carousel, danh sách truyện theo bộ lọc (mới nhất / xem nhiều / đánh giá / bình luận; đang ra / hoàn thành; nam / nữ) và cuộn vô hạn.
- **Tìm kiếm**: gợi ý theo lịch sử, truyện hot.
- **Chi tiết truyện**: bìa lớn, tác giả, thể loại, thống kê (chương / lượt xem / đánh giá / cất giữ), tóm tắt mở rộng, danh sách chương phân trang, truyện liên quan.
- **Trình đọc (Reader)**: chuyển trang mượt, ghi nhớ vị trí đọc, tuỳ chỉnh font & giao diện đọc (nhiều chủ đề), phím tắt, toàn màn hình.
- **Đang đọc**: theo dõi tiến độ (chương đang đọc / còn lại).
- **Tải EPUB**: tải truyện/chương về, quản lý bộ sưu tập đã tải, bộ nhớ cache.
- **Sao lưu & Đồng bộ**: backup file, đồng bộ tiến độ/đánh dấu nhiều máy qua Firestore (dữ liệu mã hoá, không cần backend riêng).
- **Tài khoản**: đăng nhập/đăng ký, đăng nhập bằng Google (Firebase).
- **Giao diện**: Material, chủ đề tuỳ biến, font nhúng sẵn (đọc offline không chờ mạng).

## Công nghệ

- **Flutter / Dart** — đa nền tảng (Windows, macOS, Linux, iOS, Android, Web).
- `http` — gọi API / crawl HTML nguồn truyện.
- `cached_network_image`, `shared_preferences`, `connectivity_plus`, `file_picker`, `webview_flutter`.
- `encrypt` / `crypto` / `archive` — mã hoá & xử lý EPUB / dữ liệu đồng bộ.
- **Firebase Auth + Firestore** (REST, không cần SDK riêng) cho đăng nhập và đồng bộ.

## Cấu trúc thư mục

```
lib/
  main.dart                 Điểm khởi chạy, khởi tạo prefs/EPUB paths
  config.dart               Cấu hình API, Firebase key, project đồng bộ
  models/                   story, chapter, chapter_content, reading, category, app_user...
  pages/
    home_page.dart          Trang chủ + bộ lọc + hero carousel
    search_page.dart        Tìm kiếm, lịch sử, truyện hot
    detail_page.dart        Chi tiết truyện + danh sách chương
    reader_page.dart        Trình đọc (settings, epub loader, scroll keeper...)
    reading_page.dart       Truyện đang đọc
    download_page.dart      Tải / sao lưu / đồng bộ / quản lý EPUB
    source_page.dart        Chọn & quản lý nguồn truyện
    account_page.dart       Trang tài khoản, đăng nhập
  services/
    sources/                Mỗi nguồn một thư mục: backend + mapper + parser + site
    source/                 Khung nguồn chung: registry, capabilities, http, mapper
    epub/                   Sinh & tải EPUB, manifest, store
    sync/                   Đồng bộ Firestore (mã hoá, code đồng bộ)
    auth.dart, backup.dart, metruyen_api.dart...
  theme/                    Chủ đề app + reader (font, settings)
  utils/                    formatter, image cache, responsive
  widgets/                  cover, list tile, glass_card, skeleton, status views...
```

Kiến trúc nguồn truyện:
```
lib/services/sources/<nguồn>/
  <nguồn>_backend.dart   Gọi HTTP / API riêng của nguồn
  <nguồn>_parser.dart    Phân tích HTML/JSON thành model chung
  <nguồn>_mapper.dart    Map về model thống nhất của app
  <nguồn>_site.dart      Khai báo nguồn trong registry
```

## Chạy

Yêu cầu: Flutter SDK (3.12+).

```bash
flutter pub get
flutter run -d windows   # hoặc -d <device> (macos, chrome, android...)
```

Sinh lại icon launcher (nếu đổi `assets/icon/app_icon.png`):

```bash
dart run flutter_launcher_icons
```

## Cấu hình

- **Nguồn truyện**: base URL nằm ngay trong từng `services/sources/<nguồn>/` — thêm nguồn mới không cần sửa `lib/config.dart`.
- **Đồng bộ & đăng nhập**: cần Firebase Web API key và project id trong `lib/config.dart` (đã cấu hình sẵn). Dữ liệu đồng bộ được mã hoá trước khi ghi lên Firestore; xem `docs/dong-bo-khong-can-be.md`.
- **Tài khoản nguồn**: một số tính năng (đồng bộ đang đọc của nguồn metruyen) cần Bearer token đăng nhập từ trình duyệt (DevTools → Network → header `authorization`).

## Tài liệu

Chi tiết nghiên cứu, API, review hiệu năng/UX, hướng dẫn thêm nguồn nằm trong [`docs/`](docs/README.md).

## Giấy phép

Xem [LICENSE](LICENSE).
