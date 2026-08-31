# Mê Truyện Chữ (metruyen_moi)

Ứng dụng **Flutter** đọc truyện chữ (web novel) trực tuyến, tổng hợp từ nhiều nguồn, kèm trình đọc tuỳ biến, tải EPUB và đồng bộ nhiều thiết bị.

## Tính năng

- **Đa nguồn truyện**: tổng hợp từ hàng chục nguồn (metruyencv, truyenfull, truyendocmoi, truyenchuvip, doctruyenvn, ztruyen, yeutruyen...). Kiến trúc plugin — thêm nguồn mới không cần sửa code lõi.
- **Ẩn nguồn đã chết**: site đóng cửa hoặc đổi tên miền thì bấm nút mắt ở tab
  Nguồn cho nó rời danh sách; thanh "Đang ẩn N nguồn" + **Xem** luôn còn đó để
  hiện lại, snackbar có **Hoàn tác**, và **không bao giờ ẩn được nguồn đang
  dùng** (ẩn xong là hết đường đổi nguồn). Danh sách đã ẩn **đồng bộ giữa các
  máy** (đám mây lẫn file sao lưu): mỗi lần giấu/hiện lại đóng một dấu thời gian
  riêng cho từng nguồn, nên hai máy giấu hai nguồn khác nhau thì giữ cả hai, còn
  giấu/hiện cùng một nguồn thì bên ra tay sau thắng — bỏ ẩn ở máy này không bị
  máy kia ẩn lại ở vòng sau.
- **Trang chủ**: hero carousel, danh sách truyện theo bộ lọc (mới nhất / xem nhiều / đánh giá / bình luận; đang ra / hoàn thành; nam / nữ) và cuộn vô hạn.
- **Tìm kiếm**: gợi ý theo lịch sử, truyện hot.
- **Chi tiết truyện**: bìa lớn, tác giả, thể loại, thống kê (chương / lượt xem / đánh giá / cất giữ), tóm tắt mở rộng, danh sách chương phân trang, truyện liên quan.
- **Trình đọc (Reader)**: chuyển trang mượt, ghi nhớ vị trí đọc, tuỳ chỉnh font & giao diện đọc (nhiều chủ đề), phím tắt, toàn màn hình.
- **Đang đọc**: theo dõi tiến độ (chương đang đọc / còn lại).
- **Ẩn truyện khỏi "Đang đọc"**: lỡ mở thử một chương rồi bỏ thì vuốt
  trái cho nó rời danh sách — **ẩn chứ không xoá**, chỗ đọc dở còn nguyên,
  đọc lại là tự hiện ra. Thanh "Đang ẩn N truyện" + **Xem** luôn còn đó để
  lấy lại, snackbar có **Hoàn tác**, truyện đã ẩn không tính vào chấm đỏ
  "chương mới" và cũng không tốn lượt dò. Trạng thái ẩn **đồng bộ giữa các máy** theo dấu thời gian riêng của nó, tách khỏi dấu tiến độ: máy A đọc thêm còn máy B giấu thì giữ **cả hai** việc, và bỏ ẩn ở máy này không bị gói cũ của máy kia ẩn lại.
- **Chấm "N chương mới"**: truyện đang theo dõi tự dò định kỳ, ra chương mới thì
  hiện số ngay trên thẻ; mở truyện ra là mốc "đã thấy" nhảy lên, không báo lại.
- **Tải EPUB**: tải truyện/chương về, quản lý bộ sưu tập đã tải, bộ nhớ cache.
- **Sao lưu & Đồng bộ**: backup file, đồng bộ tiến độ/đánh dấu nhiều máy qua Firestore (dữ liệu mã hoá, không cần backend riêng).
- **Tài khoản**: đăng nhập/đăng ký, đăng nhập bằng Google (Firebase).
- **Giao diện**: Material, chủ đề tuỳ biến, font nhúng sẵn (đọc offline không chờ mạng).
- **Mở là có ngay**: feed trang-1 được cache ra file JSON theo từng nguồn + bộ
  lọc (stale-while-revalidate) — mở app render dữ liệu cũ ở frame đầu rồi mới
  tải nền bản mới, thay vì nhìn vòng quay.

## Hệ thiết kế (app chuẩn của bộ)

`me-truyen-chu` là **bản chuẩn UI/UX** mà `me-truyen-tranh`, `me-phim`,
`me-podcast` port theo. Luật chung:

- **Token tập trung** — `theme/tokens.dart` giữ `AppPalette` / `AppSpace` /
  `AppControl` / `AppMotion` + extension `context.palette` / `context.surface`.
  Không có màu hay khoảng cách "chế" rải rác trong page.
- **Responsive thật** — `Breakpoints` (medium 720 / expanded 1080) +
  `ContentWidth`; `NavigationRail` trên màn rộng, thanh dưới trên điện thoại;
  số cột tính theo bề rộng **nội dung** chứ không theo bề rộng màn.
- **Skeleton theo đúng hình** của nội dung sắp hiện, không phải spinner giữa
  màn — dữ liệu về thì không có cú nhảy bố cục.
- **Empty & error luôn có lối ra** — mọi màn "chưa có gì" kèm một nút đưa người
  dùng đi tiếp, mọi lỗi đều có "Thử lại". Không có ngõ cụt.
- **Accessibility** — thẻ gộp thành một nhãn cho trình đọc màn hình; thanh tiến
  độ mang giá trị thật thay vì vòng xoay vô định.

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

## Kiểm tra

```bash
dart format lib/ test/
flutter analyze     # 0 issue
flutter test        # 463 test offline
```

Ba bộ `api_smoke_test.dart` và `*_live_smoke_test.dart` **gọi mạng thật** tới
site nguồn: chúng đỏ khi máy không ra được internet hoặc khi site đổi HTML —
đó là tín hiệu về nguồn, không phải regression của app. Chạy riêng phần offline:

```bash
flutter test $(ls test/*.dart | grep -vE "api_smoke_test|live_smoke_test")
```

## Tài liệu

Chi tiết nghiên cứu, API, review hiệu năng/UX, hướng dẫn thêm nguồn nằm trong [`docs/`](docs/README.md).

## Giấy phép

Xem [LICENSE](LICENSE).
