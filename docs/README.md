# Me Truyện Chữ — Tài liệu dự án

Ứng dụng Flutter đọc truyện chữ, lấy dữ liệu từ backend của **metruyencv**
(website đã đóng cửa `2026-02-10`, nhưng API vẫn hoạt động — kiểm chứng lần cuối
`2026-08-10`).

App đọc được **toàn bộ nội dung chương** trên mọi nền tảng nhờ đã dựng lại
cơ chế mã hoá (DRM) của họ và giải mã cục bộ.

## Mục lục tài liệu

| File | Nội dung |
|------|----------|
| [api.md](api.md) | Toàn bộ REST API metruyencv: endpoint, tham số, header, response, cơ chế giải mã chương (DRM). |
| [api-metruyenchu-app.md](api-metruyenchu-app.md) | API `api-app.metruyenchu.co` (Node/Mongo, auth Firebase, chương mã hoá AES). |
| [nguon-truyenfull.md](nguon-truyenfull.md) | Hai nguồn `truyenhoan.com` + `truyenfull.live` — **không có API, cào HTML**: khuôn thẻ, khác biệt đường dẫn giữa hai site, bẫy soft-404 và bẫy "N chương". Kèm danh sách nguồn khác đã chết. |
| [nguon-vbook.md](nguon-vbook.md) | Danh bạ **74 nguồn** rút từ kho extension vBook, kèm đo tình trạng tên miền `2026-08-10` (41 nguồn truyện chữ, 18 còn sống) và các cụm nhiều tên miền dùng được cho `baseUrls`. |
| [them-nguon-truyen.md](them-nguon-truyen.md) | Cách thêm một nguồn mới: hợp đồng `NovelBackend`, mapper, `SourceCapabilities`, tên miền dự phòng, nguồn không có API (cào HTML). |
| [app.md](app.md) | Kiến trúc app: cấu trúc thư mục, các layer (service / model / page / widget), luồng dữ liệu, cách chạy & build. |
| [style-guide.md](style-guide.md) | Hệ thống thiết kế: bảng màu, gradient, glassmorphism, typography, responsive, quy ước code. |
| [dong-bo-khong-can-be.md](dong-bo-khong-can-be.md) | Đồng bộ tủ truyện + tiến độ giữa nhiều máy **không cần backend**: sao lưu file JSON (đã có) và hướng dẫn dựng đồng bộ tự động qua Firestore REST + mã đồng bộ mã hoá đầu-cuối. |
| [dieu-tra-mat-dang-nhap.md](dieu-tra-mat-dang-nhap.md) | Vì sao hay bị đăng xuất: lỗi xoá phiên khi mạng hỏng (đã sửa), `flutter install` xoá dữ liệu máy, và giới hạn token của từng nguồn. |

## Tổng quan nhanh

- **Nền tảng:** Windows / Android / iOS / Web (Flutter, Material 3).
- **Ngôn ngữ:** Dart.
- **Base URL:** `https://worker.metruyencv.com/api`, tự lùi về
  `backend.metruyencv.com` / `ios.lonoapp.net` khi host chính chết
  (xem [api.md](api.md) và [them-nguon-truyen.md](them-nguon-truyen.md#tên-miền-dự-phòng))
- **Auth:** Laravel Sanctum (Bearer token), lưu bằng `shared_preferences`.
- **Tính năng:** danh sách truyện + bộ lọc, chi tiết truyện, đọc chương (giải mã tại client),
  danh sách "Đang đọc", đăng nhập, lưu tiến độ đọc, tuỳ chỉnh trình đọc (cỡ chữ / theme).

## Cấu trúc repo

```
me-truyen-chu/
├─ docs/            ← tài liệu (file này)
└─ metruyen_moi/    ← dự án Flutter
   ├─ lib/
   │  ├─ config.dart
   │  ├─ main.dart
   │  ├─ models/      (story, chapter, chapter_content, reading, app_user)
   │  ├─ services/    (metruyen_api, chapter_crypto, auth, prefs)
   │  ├─ pages/       (home, detail, reader, reading, account)
   │  ├─ widgets/     (glass, story cards, status views, app_logo…)
   │  ├─ theme/       (app_theme)
   │  └─ utils/       (responsive, formatters)
   └─ pubspec.yaml
```

> ⚠️ **Bảo mật:** Không commit token/mật khẩu thật vào repo. Xem cảnh báo trong [app.md](app.md#bảo-mật).
