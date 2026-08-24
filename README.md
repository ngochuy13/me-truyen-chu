# Mê Truyện Chữ (metruyen_moi)

App Flutter đọc dữ liệu công khai từ `backend.metruyencv.com`.

## Tính năng
- **Truyện mới**: danh sách truyện với **bộ lọc** (sắp xếp: mới nhất / xem nhiều / đánh giá / bình luận; trạng thái: đang ra / hoàn thành; đối tượng: truyện nam / nữ) và cuộn vô hạn.
- **Chi tiết truyện**: bìa lớn, tác giả, thể loại, thống kê (số chương, lượt xem, đánh giá, cất giữ), giới thiệu rút gọn/mở rộng, và **danh sách chương** load thêm theo trang.
- **Đang đọc**: danh sách truyện đang theo dõi kèm tiến độ (chương đang đọc / còn lại). Cần token đăng nhập.

## Cấu trúc
```
lib/
  config.dart              cấu hình API + token
  models/                  story, chapter, reading
  services/metruyen_api.dart  client HTTP + bộ lọc + phân trang
  pages/                   home, detail, reading
  widgets/                 cover, list tile, trạng thái loading/lỗi/rỗng
  utils/formatters.dart    rút gọn số, "cách đây..."
```

## Chạy
```bash
flutter pub get
flutter run -d windows   # hoặc -d <device>
```

## Trang "Đang đọc"
Cần Bearer token của tài khoản metruyencv. Sửa `readingToken` và `userId`
trong [lib/config.dart](lib/config.dart). Token có hạn — nếu báo lỗi 401,
lấy token mới từ trình duyệt (DevTools → Network → header `authorization`).
