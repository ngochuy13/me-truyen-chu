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
| **P7** | Trích `PaginatedListController` | Bảo trì 4 màn | 4 màn danh sách | ✅ **đã làm (nhánh `opt/split-reader-page`)** — `lib/widgets/paginated_list_controller.dart` ~230 dòng, migrate home/search/reading; `download_page` KHÔNG migrate: list đã tải là quét thư mục cục bộ 1-lần, không phân trang máy chủ → không khớp controller |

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

---

# Phiên 19-08 buổi tối — batch review loop #2–#6 + nguồn mới bổ sung

## Review UI/UX/performance — 5 loop mới
Đã chạy **4 sub-agent song song** (DetailPage / Widgets+theme / Data-API / Reader) + **self-review** (EPUB/config/models). Ghi đầy đủ vào [`review-ui-ux-performance.md`](review-ui-ux-performance.md).
- **Điểm nổi bật (chưa có ở batch trước):**
  - 🟥 P1: DetailPage **whole-page rebuild** khi load thêm chương → tách `_ChapterList` (L2.1).
  - 🟧 P2: tầng HTTP thiếu **retry/backoff + huỷ/dedup in-flight** (L4.1/4.2); `local_readings` JSON trên UI (L4.4); `_StatusPill` bỏ token `online` lỗi dark (L3.1); reader giữ navBar khi load chậm + SelectionArea (L5.x).
  - 🟨 a11y: onAccent, semanticsLabel bìa, heading section, Hero, contrast text phụ.
- Không có gì chặn phát hành. Ưu tiên làm: nhóm 1–2 → 3–8 → a11y.

## Nguồn truyện mới — bổ sung 19-08
Thêm vào [`nguon-moi-de-xuat.md`](nguon-moi-de-xuat.md):
- ✅ Verify curl: `saytruyen.vn` (Laravel), `metruyenhot.me` (WP), `truyentv.online` (⚠️ nghi re-host TruyenTV), `truyensachay.net`/`dammy.me` (18+ — để ngoài mặc định).
- ⚠️ Cần browse: `truyenfull.today`, `truyencom.com`, `truyendichmienphi.com`, `truyenhay.co`, `kiemhiep.net`, `tienhieptruyen.com`, `truyenwikidich.net`.
- Vẫn giữ **4 nguồn ưu tiên cao** từ bảng trước (truyennet.org, medoctruyenchu.net, truyensach.com, docln.sbs).

## ⚠️ Cảnh báo chạy tới sáng (nhắc lại)
**Research/background là session-only** — agent chỉ hoạt động khi có phiên/tin nhắn; không tự chạy nền tới sáng mai được. Muốn chạy thật sự lặp lại qua đêm phải **giữ terminal/phiên mở** (hoặc thiết lập scheduled run thủ công). Batch này đã giao đủ 5 loop + nguồn mới để bạn kiểm tra ngay trong phiên.

---

# Phiên 24-08 — đóng backlog UX im lặng (nhánh `opt/fix-silent-ux-bugs`, từ `main`, chưa push/merge)

| Mục | Trạng thái | File:line | Ghi chú |
|-----|-----------|-----------|---------|
| **D3** avatar lỗi = vòng trống | ✅ | `lib/pages/account_page.dart:65-74` | Đổi `backgroundImage` → `foregroundImage`, luôn đặt icon `person` làm `child` nên ảnh hỏng hiện icon thay vì vòng trống. Chỉ thay `CircleAvatar` (class `_ProfileHeader`, impact LOW 1 importer). |
| **D2** `_loadList` thiếu in-flight guard | ✅ | `lib/pages/download_page.dart:63-75` | Bọc `_loadList` tái dùng future đang chạy thay vì chạy 2 lượt quét song song; body cũ chuyển `_doLoadList`. Impact MEDIUM (5 caller, 1 process) — không đổi signature/contract. |
| **D5** `_openFolder` empty catch | ✅ | `lib/pages/download_page.dart:156-163` | Bỏ `catch (_)` im lặng → snackbar báo lỗi khi mở thất bại. Impact LOW (0 upstream). |

**Bằng chứng:** `flutter analyze` = No issues found (3.6s) · `flutter test test/account_logged_in_test.dart test/capabilities_ui_test.dart` = pass · `dart format` vùng code sửa = sạch.
**Ghi chú phát hiện:** toàn repo hiện **chưa format-sạch ở `main`** (`dart format .` đổi ~182 file — đa số file test/source, có thể do version format). Không trộn vào commit này; nên đóng bằng 1 commit "format" riêng ở phiên sau.

---

# Phiên 25-08 — mượt reader: R3 tách pane text (nhánh `opt/r3-reader-text-pane`, từ `main`, chưa push/merge)

| Mục | Trạng thái | File:line | Ghi chú |
|-----|-----------|-----------|---------|
| **R3** slider cỡ chữ rebuild toàn reader | ✅ | `lib/pages/reader/reader_text_pane.dart` (mới, 137 dòng) + `lib/pages/reader_page.dart` (_openSettings, _buildBody) | Tách cột chữ (Scrollbar + ListView + end-cap) thành `ReaderTextPane` lắng nghe `ValueNotifier<ReaderSettings>` preview. Kéo slider cỡ chữ/giãn dòng giờ chỉ relayout pane, không rebuild appbar/chrome/vùng tap; đổi nền/font (rời rạc) vẫn rebuild cả trang. Commit giá trị khi nhả tay rồi lưu + restore vị trí. `reader_page.dart` giảm 869 → 827 dòng. |

**Bằng chứng:** `flutter analyze` = No issues found (3.3s) · `flutter test test/reader_settings_sheet_test.dart test/reader_scroll_keeper_test.dart test/reader_settings_test.dart` = pass (17 tests) · `dart format` 2 file = sạch · `detect_changes` risk LOW, 0 process ảnh hưởng.
**Chưa đo mượt thật:** chưa chạy timeline DevTools trên chương dài; kỳ vọng hết giật khi kéo slider vì phạm vi rebuild giảm từ cả Scaffold xuống còn cột chữ.

---

# Phiên 25-08 (tiếp) — chẻ `reader_page.dart` (nhánh `opt/split-reader-page`, từ `opt/r3-reader-text-pane`, chưa push/merge)

| Mục | Trạng thái | File:line | Ghi chú |
|-----|-----------|-----------|---------|
| **Chẻ reader 823 → 392** | ✅ | `lib/pages/reader_page.dart` (823→**392**) | Base từ nhánh R3 (đã tách text pane) để không trùng công. Dời sang `lib/pages/reader/`: `ReaderView` (build body + nav bar + mở sheet mục lục/cài đặt), `ReaderSkeleton`, `ReaderPara`, `ReaderEpubLoader` (offline epub), `ReaderKeyHandler` (bàn phím), `ReaderContentService` (offline-first + cache phiên + prefetch). **Logic dời nguyên, không viết lại**; các sheet action (`_openSettings`/`_openChapterList`) chuyển vào view với callback, hành vi giữ y. Impact `ReaderPage` LOW (4 caller); `detect_changes` không có process bị ảnh hưởng. |

**Bằng chứng:** `flutter analyze` = No issues found (2.8s) · `flutter test` (bộ không-mạng) = **356 pass** · `dart format` vùng sửa = sạch.
**Dòng thật:** `reader_page.dart` 392 · `reader/view.dart` 328 · `content_service` 92 · `key_handler` 78 · `epub_loader` 59 · `skeleton` 37 · `para` 50.
**Ghi chú:** không có widget-test cho reader (chỉ `reader_settings_*`/`reader_scroll_keeper`), nên giữ logic dời nguyên + dựa analyze/bộ 356 test. Đã revert format churn 2 file sheet (không trộn vào commit).

---

# Phiên 25-08 — a11y reader: R4 (tiếp trên nhánh `opt/split-reader-page`, chưa push/merge)

| Mục | Trạng thái | File:line | Ghi chú |
|-----|-----------|-----------|---------|
| **R4** Semantics `_TapZone` + icon chương trước/sau | ✅ | `lib/pages/reader/reader_view.dart` (`_navBar`, ~295) | Kiến trúc `_TapZone` + chevron mờ đã bỏ từ lúc simplify → vùng chạm lật chương giờ là `GestureDetector` body touch-only, **không thêm semantics giả** (tránh nút "ma" — bottom bar là đường accessible chuẩn). Nút **Trước/Sau** là `OutlinedButton.icon`/`FilledButton.icon` có nhãn chữ `Trước`/`Sau` → đã accessible. Khe còn lại: nút **Mục lục** icon-only (`Icons.format_list_bulleted`) thiếu nhãn → bọc `Tooltip(message: 'Mục lục')` làm nhãn semantic. |

**Bằng chứng:** `flutter analyze` = No issues found (3.0s) · `dart format` sạch · diff chỉ đúng nút `_navBar` (~10 dòng, không đổi hành vi) · `detect_changes` không process ảnh hưởng.
# Phiên 25-08 — download: P1 xác nhận đã đóng + D6 huỷ 1 download đơn lẻ (nhánh `opt/d6-cancel-single-download`, từ `main`, chưa push/merge)

| Mục | Trạng thái | File:line | Ghi chú |
|-----|-----------|-----------|---------|
| **P1** blur `BackdropFilter` sigma 24/30 | ✅ (đã đóng trong code) | `lib/pages/detail_page.dart:504,619` | Xác minh: **chỉ còn 2 `BackdropFilter` toàn app, cả hai sigma 10** (đã hạ từ 24/30 kèm comment giải thích) — code đã commit từ trước, chỉ TONG-HOP chưa ghi. Không còn sigma cao nào. |
| **D6** không huỷ được 1 download đơn lẻ | ✅ | `lib/services/epub/epub_download_service.dart` (thêm `cancel`), `lib/pages/download/download_sections.dart`, `lib/pages/download_page.dart` | Thêm `cancel(bookId)` vào service (queue-remove + nếu là job đang chạy thì bump `_gen` để in-flight dừng sớm & chạy lại pipeline phần còn lại, không kẹt như `cancelAll`). `pending` đổi `List<String>` → `List<EpubPendingJob>` mang id để UI huỷ đúng mục. UI thêm nút `✕` (tooltip 'Huỷ') cho cả card đang tải lẫn từng mục chờ. Impact LOW (0 process). |

**Bằng chứng:** `flutter analyze` = No issues found (2.8s) · `flutter test` (không-mạng, bỏ live_smoke + api_smoke) = 356 pass · `dart format` vùng sửa sạch · `detect_changes` risk LOW, 0 process ảnh hưởng · diff `download_page.dart` chỉ 1 dòng logic (không kèm churn format).
**Lưu ý:** `EpubDownloadService` là singleton gắn HTTP/connectivity — không có harness test sẵn, nên `cancel` chưa có unit test trực tiếp (logic bám đúng cơ chế `_gen` sẵn có). Chưa đo mượt thật.

---

# Phiên 25-08 — chẻ `download_sections.dart` 457 → barrel (gate 4, nhánh `opt/split-reader-page`)

| Mục | Trạng thái | File:line | Ghi chú |
|-----|-----------|-----------|---------|
| **Gate 4** `download_sections.dart` > 400 | ✅ | `lib/pages/download/download_sections.dart` (457→**7**) | Dời 6 section/helper sang `lib/pages/download/sections/`: `book.dart` (DownloadedBook), `section_shared.dart` (`SectionTitle`/`Muted`), `settings_section.dart`, `downloading_section.dart` (+`_ActiveCard`/`_QueuedTile`), `downloaded_section.dart` (+`_DownloadedTile`), `cleanup_section.dart`. `download_sections.dart` thành barrel `export`. `download_page.dart` **không đổi** (import barrel giữ nguyên). Mỗi file < 150 dòng. Logic dời nguyên, không viết lại. Impact `DownloadingSection`/`DownloadedSection` LOW (1 importer). |

**Bằng chứng:** `flutter analyze` = No issues found (2.9s) · `flutter test` (không-mạng) = **366 pass** · `dart format` sạch.
# Phiên 25-08 — gate #4: chẻ file page >400 dòng — account (nhánh `opt/split-account-page`, từ `main`, chưa push/merge)

| Mục | Trạng thái | File:line | Ghi chú |
|-----|-----------|-----------|---------|
| **Chẻ `account_page.dart`** 461 → 116 dòng (gate <400 ✅) | ✅ | `lib/pages/account/` (mới: `login_form.dart` 209d, `profile_header.dart` 71d; đã có: `premium_badge.dart`, `stat_row.dart`) + `lib/pages/account_page.dart` (dời code, không viết lại logic) | Dời `_LoginForm` → `LoginForm` (`account/login_form.dart`), `_ProfileHeader` → `ProfileHeader` (dùng `PremiumBadge`), bỏ bản `_PremiumBadge`/`_StatRow` private inline để page chuyển sang dùng `PremiumBadge`/`StatRow` public đã có sẵn từ trước (trước giờ chưa ai dùng — dead file được "kích hoạt"). `account_page.dart` còn `AccountPage` + `_Profile`. |

**Bằng chứng:** `flutter analyze` = No issues found · `flutter test test/account_logged_in_test.dart test/auth_restore_test.dart test/widget_test.dart test/capabilities_ui_test.dart` = pass · dời code thuần, không đổi hành vi.
# Phiên 25-08 — chẻ `detail_page.dart` (nhánh `opt/split-detail-page`, từ `main`, chưa push/merge)

| Mục | Trạng thái | File:line | Ghi chú |
|-----|-----------|-----------|---------|
| **Chẻ detail_page 980 → 200** | ✅ | `lib/pages/detail_page.dart` (980→**200** dòng) | Dời toàn bộ widget trình bày sang `lib/pages/detail/`: `DetailView` (build narrow/wide + 2 pane + header + chapter sliver + read bar + read actions), `HeaderBackground`, `LeftHeader`, `StatsRow`, `DetailErrorBanner`, `Genres`, `Synopsis`, `ChapterTile`, `ChapterListSkeleton`+`ReadBarSkeleton`. State giữ nguyên logic (`_loadDetail`/`_loadMoreChapters`/D1 `_openChapterOrBlock`). **Kèm P1 sigmma 10 giữ nguyên.** Impact `DetailPage` MEDIUM (9 direct caller) — chỉ dời code, public API + hành vi không đổi. |

**Bằng chứng:** `flutter analyze` = No issues found (3.3s) · `flutter test` (bộ không-mạng) = **356 pass** · `dart format` vùng sửa = sạch.
**Dòng thật:** `detail_page.dart` 200 · `detail/detail_view.dart` 352 · các widget con 25–115.
**Ghi chú:** `lib/pages/` giờ không còn file nào > 400 dòng (detail 200, reader 869 vẫn còn — R3 đã tách text pane trên nhánh `opt/r3-reader-text-pane` chưa merge; chẻ tiếp trên main sẽ trùng công).
# Phiên 25-08 — gate #4: chẻ file page >400 — home (nhánh `opt/split-home-page`, từ `main`, chưa push/merge)

| Mục | Trạng thái | File:line | Ghi chú |
|-----|-----------|-----------|---------|
| **Chẻ `home_page.dart`** 848 → 296 dòng (gate <400 ✅) | ✅ | `lib/pages/home/hero_carousel.dart` (mới 256d: `HeroCarousel`+`_HeroDots`+`_HeroCard`), `filter_menu.dart` (mới 63d: `FilterMenu`), `home_feed_view.dart` (mới 325d: `HomeFeedView` — appbar/listControls/storySliver/listEmpty/footer + CustomScrollView) | Dời nguyên văn, không đổi logic. `_HomePageState` giờ chỉ lo dữ liệu/lấy tin + build dựng `HomeFeedView` (nhận data + callbacks). `_HeroCarousel`→`HeroCarousel`, `_FilterMenu`→`FilterMenu` (public để page dùng). |

**Bằng chứng:** `flutter analyze` = No issues found (3.1s) · `flutter test` (không-mạng) = 356 pass · `detect_changes` risk LOW, 0 process ảnh hưởng.

---

# Phiên 25-08 — đóng 4 mục backlog còn sót trong TONG-HOP (nhánh `opt/tong-hop-close-backlog`, từ `main`, chưa push/merge)

> **Phát hiện:** 4 mục cuối trong gate **đã làm & commit xong trên `main` từ trước** nhưng TONG-HOP chưa ghi nhận → phiên này **chỉ cập nhật doc**, không sửa code (tránh làm lại, đúng luật "đừng làm lại"). Cả 5 gate đã verify xanh trên `main`.

| Mục | Trạng thái | Commit | Vị trí | Ghi chú |
|-----|-----------|--------|--------|---------|
| **R1** load-more im lặng (reading + search) | ✅ (đã xong, ghi nhận lại) | `9477dc6e` | `lib/widgets/load_more_footer.dart` (mới, 40d) + `lib/pages/reading_page.dart` + `lib/pages/search_page.dart` | Thêm `LoadMoreFooter` chung: spinner khi đang tải, nút **"Tải thêm thất bại — thử lại"** khi load-more lỗi, khoảng trống khi xong. Cả 2 màn đều đã cắm footer vào trailing item, đọc `error`/`loading` từ `PaginatedListController`. Không còn im lặng khi tải thêm thất bại. |
| **D8** text block cố định 112px vỡ khi phóng chữ hệ thống | ✅ (đã xong, ghi nhận lại) | `79d3dddd` | `lib/widgets/related_stories.dart:71-74` | `rowHeight = _cardWidth*4/3 + _textBlock * MediaQuery.textScalerOf(context).scale(1)` — khối chữ co giãn theo textScaler, phóng chữ hệ thống không tràn khối cố định. |
| **P2** thống nhất decode-width prefetch/render | ✅ (đã xong, ghi nhận lại) | `32d87ed9` | `lib/utils/image_cache.dart` + `lib/widgets/app_cover.dart` | `app_cover.dart:87,96` gọi chung `decodeWidth(context, ...)` từ `image_cache.dart` — prefetch & render đụng đúng entry cache (không decode 2 cỡ lệch nhau). |
| **TTL-cache** prune entry hết hạn | ✅ (đã xong, ghi nhận lại) | `3b9f2cbd` | `lib/services/metruyen_api.dart:285-301` | Thêm `_pruneSource`/`_pruneSingle` (`removeWhere` theo `expires`) — cache không phình vô hạn theo phiên. |

**Bằng chứng (verify lại đủ 5 gate trên `main`, HEAD `83594a3d`):**
`flutter analyze` = No issues found (3.4s) · `flutter test` (không-mạng, bỏ api/live_smoke) = **366 pass** · `dart format .` = 0 changed · max `lib/pages/` = **392 dòng** (<400).
**Kết luận gate:** toàn bộ backlog trong gate (R1/R3/R4/D1–D8/P3/P5/P7/P1/P2/TTL-prune) đã đóng trong code; `lib/pages/` không còn file > 400 dòng. **Không còn mục gate nào để làm** — các nhánh `opt/*` còn lại (d6/r3/r4/split-*) là commit cũ đã nằm trong `main`, chờ xoá/hợp nhất thủ công.
