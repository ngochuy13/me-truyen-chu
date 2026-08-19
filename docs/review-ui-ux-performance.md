# Review UI/UX & Performance — App MeTruyen

> Ngày: 2026-08-18 · Phạm vi: `metruyen_moi/lib` · Trạng thái: research + đề xuất (chưa sửa code)

## Tóm tắt

App được thiết kế **chủ động về performance và UX**, trên mức trung bình của Flutter app thông thường:
- ✅ Lazy-load & phân trang đúng ở cả 4 màn danh sách (Sliver + infinite scroll + chống trùng/anti-stale).
- ✅ Ảnh bìa decode đúng cỡ (`memCacheWidth`/`maxWidthDiskCache`).
- ✅ CPU-heavy chạy isolate (EPUB zip-build, nạp epub offline).
- ✅ Cache nhiều tầng: stale-while-revalidate feed, `_detailCache` TTL, LRU chương trong reader.
- ✅ Widget tách nhỏ + `const`, state scoped đúng. Không phình dependency.

Các vấn đề tìm được phần lớn là **tinh chỉnh**, không phải bệnh nặng.

## PHẦN A — Performance

### A1. BackdropFilter blur toàn màn hình (ưu tiên cao) ⚠️
- Ở: `detail_page.dart:440-442` (sigma 24), `:552-554` (sigma 30 desktop).
- Blur 24–30px trên dải rộng 300px toàn màn hình là nguồn drop-frame chính trên máy yếu khi cuộn header pinned.
- Đề xuất: giảm sigma ~8–10 hoặc thay bằng gradient tối tĩnh + ảnh nền mờ sẵn. Chi phí ~30 phút.

### A2. Thống nhất decode-width prefetch vs render
- `image_cache.dart:35` (maxWidth 250) vs `app_cover.dart:89-90` (width ?? 200 × dpr ≈ 600px trên dpr 3).
- Hai biến thể disk-cache khác nhau -> prefetch không trúng cache, lưu thừa 1 cỡ. Dùng chung `decodeWidth(ctx, X)`.

### A3. Chống lặp setState khi nạp thêm trang + cô lập hero
- `home_page.dart:149,154,168` — 3 lần setState kéo rebuild hero + pills. Lặp ở search/detail/reading.
- Gộp `_loading` vào 1 setState cuối; bọc hero trong `RepaintBoundary`.

### A4. JSON feed cache chạy isolate
- `feed_cache.dart:39,61` — jsonDecode/Encode toàn danh sách trên UI thread khi mở app. Đưa vào `compute()`.
- ✅ **ĐÃ XONG 19-08**: `Isolate.run` đã thêm ở cả `read` (49) + `write` (71) trong working tree (chưa commit). Không cần làm lại.

### A5. Optimize `paragraphStyle` reader
- `reader_page.dart:489-493` — TextStyle mới mỗi đoạn mỗi build. Tính 1 lần trong build.

### Điểm mạnh không nên bỏ
- `reader_page.dart:193-202` offline-first + LRU 12 chương + prefetch chương kế tiếp.
- `reader_scroll_keeper.dart` restore vị trí theo layout signature, save throttle 500ms, ratio qua ValueNotifier.

## PHẦN B — UI/UX

### B1. Skeleton — DÙNG ĐÚNG CHỖ ✅
- Skeleton lần tải đầu khắp nơi (home/search/reading/detail/reader). Spinner còn lại hợp lệ.

### B2. Empty/Error states — TỐT ✅ (`status_views.dart`)

### B3. Reader — RẤT TỐT ✅ (settings live, 8 tông nền, không nuốt màn hình)

### B4. Accessibility — LỖ HỔNG
- Hero carousel `PageView` thiếu `Semantics` (`home_page.dart:454-483`).
- `_ChapterTile` dòng dẹt khó chạm (`detail_page.dart:835-872`).
- Chữ "Nổi bật" trắng trên primary — kiểm tương phản.
- Thêm `Semantics(button:true)` cho `_HeroCard` (`:505`), `excludeSemantics` cho dots.

### B5. GlassCard — NHẤT QUÁN ✅

### B6. Navigation & bootstrap — TỐT (bổ sung main.dart)
- `main.dart:164` `_built` set — **lazy dựng tab** (tab chưa mở không gọi initState/API) + `IndexedStack` giữ state khi chuyển tab. Đúng chuẩn.
- `main.dart:28-38` `AppScrollBehavior` — cho phép kéo bằng chuột/trackpad (desktop hiếm khi bật sẵn). Tốt.
- `main.dart:61-81` bootstrap không chặn frame đầu + `_PrefSplash`. Tránh white-screen.
- `main.dart:169-181` `restore()` thử lại khi mở tab cần đăng nhập. Chăm.

### B7. Hero carousel (home) — vài tinh chỉnh
- `_HeroCard` (`home_page.dart:489-585`) — **thiếu `Semantics(button:true, label:...)`**: 2 `Text` + gradient đọc bằng TalkBack thành chuỗi rời, không báo là phần tử bấm được.
- `_HeroCarousel.onPageChanged` (`:457`) `setState` mỗi lần chuyển — nhẹ nhưng có thể dùng `PageController` + `AnimatedBuilder` selective để không rebuild cả dots column. Chi phí nhỏ.
- `PageView(viewportFraction: 0.92)` — 2 card lộ cạnh, UX tốt.

### B8. Empty states / tương phản — kiểm nhẹ
- Nút "Nổi bật" (`home_page.dart:540-547`) — chữ 11px white trên `scheme.primary`: nếu primary sáng (dark theme) có thể tụt tương phản. Nên dùng `onPrimary` thay vì hardcode `Colors.white`.

## PHẦN C — Ưu tiên (impact/cost)

| # | Hạng mục | Impact | Cost | File |
|---|----------|--------|------|------|
| P1 | Giảm sigma BackdropFilter blur | Cao | Nhỏ | detail_page 440-442, 552-554 |
| P2 | Thống nhất decode-width | Trung | Nhỏ | image_cache/app_cover |
| P3 | Gộp setState + RepaintBoundary hero | Trung | Nhỏ | home + 3 file |
| ~~P4~~ | ~~Feed cache JSON → isolate~~ | ✅ xong | xong | feed_cache |
| P5 | Thêm Semantics hero/dots | Trung | Nhỏ | home_page |
| P6 | Avatar NetworkImage trần → cached | Thấp | Nhỏ | account_page 65-68 |
| P7 | Trích PaginatedListController chung | Cao (bảo trì) | Trung–lớn | 4 màn |
| P8 | Memo paragraphStyle reader | Thấp | Nhỏ | reader_page 489-493 |

Thứ tự: P1,P2,P3 (nhanh thắng) → P5 → P7 (bảo trì). *(P4 đã xong.)*

## Kết luận
Không phát hiện vấn đề load-toàn-bộ, state-management bừa bãi, hay thiếu skeleton. Điểm yếu lớn nhất: **chi phí blur + repaint ở trang chi tiết và Home khi tải thêm trang**.
