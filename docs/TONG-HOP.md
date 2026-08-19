# 📋 MeTruyen — Báo cáo tổng hợp (chạy qua đêm → sáng)

> Ngày: 2026-08-18 · Tổng hợp toàn bộ research + verify live (curl). Chi tiết đầy đủ trong 2 file đi kèm.

## 1. UI/UX & Performance
**Báo cáo đầy đủ**: [`review-ui-ux-performance.md`](review-ui-ux-performance.md)

App đã **tốt về nền** (lazy-load, cache tầng, isolate, skeleton, nav desktop, bootstrap không chặn frame; `flutter analyze` = **0 lỗi**).

**Ưu tiên sửa (impact/cost):**

| # | Hạng mục | Tác động | Vị trí |
|---|----------|----------|--------|
| **P1** ⚠️ | **Blur toàn màn hình** sigma 24/30 | Mượt cuộn nhất | `detail_page.dart:437,552` |
| **P2** | Thống nhất decode-width prefetch/render | RAM + trúng cache | `image_cache.dart:35`/`app_cover.dart:89` |
| **P3** | Gộp 3×`setState` + wrap hero | Mượt load thêm | `home_page.dart` + 3 file | ✅ setState gộp đã làm (working tree); RepaintBoundary hero optional |
| ~~P4~~ | ~~Feed cache JSON → `compute()`~~ | ✅ **đã xong trong nhánh làm dở** (working tree có `Isolate.run` read+write, chung batch TTL-cache, chưa commit) | `feed_cache.dart` |
| **P5** | Thêm `Semantics` hero/dots | Accessibility | `home_page.dart` | ✅ đã làm (dòng 583/614) |
| **P7** | Trích `PaginatedListController` | Bảo trì 4 màn | 4 màn danh sách | ⏳ **chưa làm — còn lại duy nhất** |

> 🔍 **Review riêng reader/reading/search 19-08**: [`review-reader-search-perf.md`](review-reader-search-perf.md) — 3 file mới cover. Các điểm đáng sửa: R1 load-more **im lặng** (reading+search — UX cao, làm chung), R2 prefetch cover sai cỡ `poster.list@66` (reading), R3 slider cỡ chữ rebuild cả trang (reader, chương dài giật), R4 Semantics `_TapZone` + `ExcludeSemantics` icon (accessibility). Không rò controller/timer; không work nặng trên UI thread trong build.
> 🔍 **Review detail/account/download/widgets 19-08**: [`review-detail-account-download.md`](review-detail-account-download.md) — D1 chặn reader khi chương locked (`detail:405`), D2 `_loadList` không in-flight guard (`download:63`), D3 avatar fail = vòng trống (`account:62`), D4 hero không announce vị trí (`home:583`), D5 `_openFolder` empty catch, D6 không cancel download đơn lẻ, D8 text block fixed 112px overflow (large-text).

> ✅ **Đang làm dang dở (chưa commit)**: bộ TTL-cache `_Entry` trong `metruyen_api.dart` (detail/chapter-list/related/chapters-P1) — code rất sạch (key theo nguồn, clear khi đổi nguồn), `flutter analyze` sạch. → **P4 (feed cache `compute()`) bổ trợ trực tiếp hướng này, chưa ai cover.**
> 📝 **Đã review riêng 19-08**: [`review-ttl-cache-metruyen-api.md`](review-ttl-cache-metruyen-api.md) — code đáng commit; 2 đề xuất nâng cấp (prune entry hết hạn để ko phình RAM phiên + micro-nit throttle 1-key). Không có bug chặn.
> 🔍 **Review toàn bộ batch đang làm dở (852 dòng)**: [`review-batch-dang-lam.md`](review-batch-dang-lam.md) — tìm được **1 bug TB thật** (`_navFuture` không reset → mục lục chết âm thầm sau 1 lần lỗi/rỗng, `reader_page.dart:171`) + vài note nhỏ. Nên sửa trước khi commit.

## 2. Nguồn truyện mới
**Báo cáo đầy đủ**: [`nguon-moi-de-xuat.md`](nguon-moi-de-xuat.md)

Đã probe **hàng chục tên miền (live 18-08)** + đối chiếu toàn bộ 74 nguồn vBook × 36 nguồn app.

### ✅ Nguồn khả thi (7) — theo độ dễ
| # | Nguồn | Engine | Cấu trúc | Khó |
|---|-------|--------|----------|-----|
| 1 | `truyennet.org` | HTML + `itemprop` (author/image/name ở story) | `/slug`, chương `/slug/chuong-N-hash`, list `/danh-sach/truyen-{x}` | **TB** (card list không itemprop → parser riêng `div.item`, đã verify đủ selector; SortOption = header menu) |
| 2 | `medoctruyenchu.net` | Laravel + `ld+json` | ⚠️ story CHỈ `/truyen/{slug}` (`/{slug}`=404, sửa 19-08); chương `/{slug}/chuong-N` + `<div class="chapter-content">`; meta JSON-LD Book | TB–thấp |
| 3 | `truyensach.com` | Laravel render | `/story/{slug}`, chương `/story/{slug}/{N}` (`<article class="rd-story-content">`), list `/books` (card `a.book-card-home`), sort `?sort=newest|popular` | **TB** |
| 4 | `docln.sbs` (Kho LN) | Laravel Hako | `/truyen/{id}-{slug}`; list chương **server-render** `ol.list-volume` → `/c{cid}-chuong-{n}-{slug}`; nội dung chương **mã hóa** XOR+base64 (de-risk 19-08, giải mã chạy OK); **browse full `/danh-sach?truyendich=1&sapxep=*&page=N` — 115 trang ≈ 2300+ truyện** (verify 19-08) | **TB** (từ Cao; cần Dart decryptor) |
| 5 | `wikicv.org` | HTML server-render | chapter `/truyen/{slug}/chuong-{n}-...-{suffix}` 80KB/120`<p>` (đọc được, không mã hóa); khám phá `/chuong-moi` **paginate `?start=N`** (20/trang, moi sâu `start=2000` còn content) → **full browse OK**; story detail hay rate-limit 0B | **TB** (content + list-full OK de-risk 19-08) |

### ❌ Loại thêm 19-08
- **`isach.info`** — thư viện tài liệu/audio/ebook (`story.php?story=...&chapter=` ít truyện chữ, đa số tài liệu admin hướng dẫn), không phải nguồn truyện chương phù hợp.
- **`truyenaz.net`** — homepage 1164 bytes = park domain/trống.
- **`blhvip.vn`** — route 404 hết, cần JS, không cấu trúc truyện chương mở được (giữ ở danh sách thí điểm, không khả thi ngay).

### ❌ Đã loại (không mất công)
- **Cổng quảng cáo `/lander`**: `thichdoctruyen.xyz`, `truyenhd.com`, `truyenvkl.com`, `truyenyy.xyz`
- **Park domain / trống**: `truyencuatui.net` (1KB), `yeutruyenchu.com` (dir listing), `doctruyenfull.com`
- **Không phải truyện chương**: `truyenvkl.com` (WooCommerce bán sách), `sachhay24h.com` (blog review sách)
- **Trùng nguồn app**: `truyenfull.tv`(=`truyenhoan`), `truyenyy.mobi`(=`kTruyenYy`)
- **Đóng cửa / NXDOMAIN / 403**: `bachngocsach.*`, `tangthuvien`, `truyencv.com`, `metruyenchu.vn`, + hàng loạt tên biến thể park

## 3. Khuyến nghị hành động sáng mai (đã đủ cơ sở)
> 📌 **Blueprint chi tiết code từng bước:** [`blueprint-trien-khai.md`](blueprint-trien-khai.md) — selectors đã verify live, file cần tạo theo mẫu `truyenfull/`, thứ tự làm.

1. **Viết source `truyennet.org`** (mẫu `truyenfull` + parser list riêng vì card không có itemprop) — **đã verify đủ selector**, test nhanh.
2. **Viết `medoctruyenchu.net`** (có ld+json `Book` + `<div class="chapter-content">`, parser đơn giản) — đã verify.
3. **Viết `truyensach.com`** (Laravel render, card `a.book-card-home` + `article#rdStoryContent`) — đã verify; probe `?page`/`/api` khi code.
4. **Viết `wikicv.org`** — content server-render + list-full `chuong-moi?start=` (19-08 xác nhận paginate) — độ khó đã hạ TB, lên trước.
5. **Sửa P1 blur** (`detail_page.dart:437,552`) — lợi ích mượt cuộn cao, chi phí thấp.
6. ~~P4 feed cache `compute()`~~ — **đã xong** (working tree có `Isolate.run`), khỏi làm.
5. ~~P4 feed cache `compute()`~~ — **đã xong** (working tree có `Isolate.run`), khỏi làm.

## ⏰ Trạng thái phiên
- Cả 2 báo cáo đầy đủ + cron 23:30 probe nền.
- ⚠️ Cron/research nền là **session-only** — muốn chạy thật sự tới sáng phải **giữ terminal mở**.
