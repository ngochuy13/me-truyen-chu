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

---

## PHẦN MỚI — 2026-08-19 11:16 (+07) [vòng lặp #1]

### Account / Download flows (vùng chưa được review kỹ trước đó)

**A6. `account_page.dart` — không có vấn đề.** 5 `build` con (`_...Sections`/`_LoginForm`) tách nhỏ, controllers dispose đủ (`:213-216`), OAuth hủy dùng `mounted` guard (`:243`) đúng chuẩn. Không phình.

**A7. `download_page.dart` — đã đúng, 1 tinh chỉnh nhỏ:**
- ✅ `_scanLibrary` + `_loadStoredManifest` + `EpubBuilder.build` đều chạy `Isolate.run` (`download_page.dart:96,224`; `epub_download_service.dart:224,366`). Thoát nghẽn UI frame — rất tốt.
- ⚠️ `download_page.dart:83` — `setState` sau mỗi vòng với trạng thái download đồng bộ; nếu danh sách dài (nhiều EPUB) thì mỗi tick rebuild toàn bộ `DownloadSectionTile`. Đề xuất: chỉ `setState` khi có phần tử thực sự thay đổi (so `updatedAt`/tiến độ), hoặc cô lập tile tiến độ bằng `ValueNotifier`/`ListenableBuilder` scoped (giống pattern `search_page` đã dùng). Cost nhỏ, UX/CPU nhẹ khi nhiều download chạy song song.

**A8. `epub_download_service.dart` — retry/backoff đúng chuẩn:**
- ✅ `_throttle` + `_failBackoff * _consecFails` (`:303,312`) — tránh đập nguồn khi lỗi hàng loạt. Tốt.
- ✅ Nhận xét `:222-223` ghi rõ ràng lý do `Isolate.run` (object unsendable) — phòng hồi quy tốt.

### Tổng kết vòng #1
- Không tìm thấy bệnh nặng ở account/download; chúng đã dùng isolate đúng nơi.
- Ưu tiên nhỏ duy nhất: scoped-rebuild tile download khi có nhiều tiến trình (A7).

---

## PHẦN MỚI — 2026-08-19 [batch vòng loop #2–#6] (4 sub-agent song song + self-review)

> Cách chạy: 4 sub-agent review 4 vùng riêng (DetailPage / Widgets+theme / Data-API / Reader)
> + self-review phần EPUB/config. Mỗi vòng là một pass đọc code thật, độc lập, có line-ref.
> Chưa sửa code — chỉ ý kiến.

### Loop #2 — DetailPage (toàn trang 928 dòng)

**L2.1 · P1 — Whole-page rebuild khi load thêm chương (điểm đáng xử nhất)**
- `_DetailPageState` có ~9 chỗ `setState`; riêng `_loadMoreChapters` mỗi trang gây **3 lần setState** → `build()` lại toàn trang: header `BackdropFilter` + ảnh bìa lớn, stats, synopsis, 2 dải RelatedStories và cả list chương.
- Vì state pagination (`_chapters/_hasMoreChapters/_loadingChapters`) sống trên page, thêm chương kéo repaint cả vùng header đắt nhất.
- Fix: tách `_ChapterList` thành StatefulWidget tự quản list+loading+footer, hoặc `ValueNotifier<List<Chapter>>` + `ValueListenableBuilder` chỉ rebuild sliver chương. Header nên bọc `RepaintBoundary` (hiện chỉ `_LeftHeader` có). Cost thấp–TB, impact cao.

**L2.2 · P3 — Footer spinner chạy cả lúc KHÔNG loading**
- Footer hiện `CircularProgressIndicator` khi `_hasMoreChapters` kể cả đang nghỉ giữa 2 trang → spinner vô nghĩa. Chỉ hiện khi `_loadingChapters && _hasMoreChapters`.

**L2.3 · P3 — RelatedStories rebuild phí + thiếu Hero chuyển cảnh**
- `_relatedSections()` tạo closure `fetchStoriesByAuthor` mới mỗi build; pagination setState kéo cả 2 dải RelatedStories build lại vô ích. Bọc `RepaintBoundary`/ValueNotifier quanh mỗi dải.
- Không có `Hero(tag: story.id)` cho bìa khi list → detail. Thêm để mượt.

**L2.4 · P3 — a11y: title thu gọn đọc trùng 2 lần**
- Title trong `flexibleSpace` dùng `AnimatedOpacity(opacity: collapsed?1:0)` → khi 0 vẫn còn trong semantics tree, screen reader đọc tên truyện 2 lần. Dùng `Opacity` + `ExcludeSemantics` ở trạng thái ẩn.

**Sạch:** pagination chống trùng (`_chapterIds`), anti-stale (`mounted` guard), memory đủ `dispose` — không leak.

### Loop #3 — Widgets dùng chung + theme (a11y/contrast/perf)

**L3.1 · P1 — `_StatusPill` hardcode `Colors.green` → lỗi contrast dark + bỏ token sẵn có**
- `story_list_tile.dart:336-340` — `Colors.green.shade700` (#15803D) trên nền đen ~2.7:1. App đã có token `AppPalette.online` (dark `#3FB950`) đang bị bỏ qua. Fix: dùng `palette.online` (fg) + `online.withValues(alpha)` (bg). DRY + đúng dark.

**L3.2 · P2 — Sao rating `Colors.amber.shade600` tương phản kém (~1.8:1)**
- `story_list_tile.dart:252,178` — dưới WCAG 3:1 cho icon thông tin. Thêm token amber 2-theme.

**L3.3 · P2 — Mỗi `SkeletonBox` tạo AnimationController + Opacity riêng**
- `skeleton.dart` — mỗi box 1 ticker + 1 saveLayer; HomeSkeleton ~8-10 box cùng animate → jank khi load. Dùng 1 controller chung + `FadeTransition`.

**L3.4 · P2 — ListView item thiếu RepaintBoundary cấp thẻ**
- `story_list_tile.dart` — chỉ bìa (`AppCover`) có RepaintBoundary; card (shadow+chữ) repaint mỗi frame khi cuộn. Bọc RepaintBoundary ở `itemBuilder` (không đặt trong GlassCard).

**L3.5 · P2 — Thiếu `SemanticsLabel` bìa + placeholder lộ icon thừa**
- `app_cover.dart` — CachedNetworkImage không `semanticsLabel`; `Icons.menu_book` trong card-nút bị đọc như graphic rỗng. Thêm label hoặc `excludeFromSemantics`.

**L3.6 · P2 (DRY) — Placeholder bìa lặp 3 lần**
- `CoverSkeletonBody` + `_ph` (story_list_tile:227) dựng lại đúng `CoverPlaceholder` (app_cover:26). Gộp dùng chung `CoverPlaceholder`.

**L3.7 · P3 — Tap target pill 34px + `shrinkWrap` (mobile <44px)**
- `tokens.dart:204` + `app_theme.dart` — dưới WCAG 2.5.5. Giữ visual 34 nhưng mở hit-target 44.

**L3.8 · P2 — Thiếu token `onAccent` — `Colors.white` lặp rải rác**
- `app_theme.dart:108,116`, `pill_choice.dart:31`, `app_logo.dart:42,51`. Thêm `AppPalette.onAccent`.

**L3.9 · P2 — Tiêu đề section chưa là heading semantic**
- `story_section.dart:16` — thêm `Semantics(heading:true)`.

**Sạch:** overflow OK (ellipsis đủ), status_views đúng pattern, không tràn text.

### Loop #4 — Tầng data / API (metruyen_api, source_http, metruyencv, local_readings, auth)

**L4.1 · P2 — Không huỷ/dedup request in-flight + race ghi cache sai nguồn**
- `SourceHttp` không có cancel token; khi `switchSource`/`dispose`, future cũ vẫn bay và có thể ghi `_detailCache[_source.id]` với `_source` đã là nguồn mới → ô nhiễm cache chéo. Đồng thời không memo hoá in-flight: mở cùng truyện từ 2 nơi → thundering herd.
- Fix: memo-hoá future per-key; đánh dấu stale theo source/gen; chặn ghi cache khi id nguồn không khớp.

**L4.2 · P2 — Không retry/backoff cho timeout/5xx; nguồn 1-host**
- `_sendOverHosts` chỉ "retry" bằng nhảy host dự phòng (GET đa-host); nguồn 1 host (metruyenchu) lỗi là ném ngay, không retry, không backoff. Thêm 1 lần retry + backoff 500ms/1s cho timeout/lỗi mạng/5xx.

**L4.3 · P2 — `metruyencv.fetchReadings/fetchBookProgress` gọi 2 GET tuần tự + đọc trùng**
- Lặp `[1,2]` tuần tự làm tăng latency đường người dùng chờ thật; `fetchBookProgress` lặp lại đúng logic quét của `fetchReadings`. Fix: `Future.wait` 2 giới + cho `fetchBookProgress` dùng lại dữ liệu trang-1.

**L4.4 · P2 — `local_readings.record()` JSON decode/encode + ghi SharedPreferences trên UI ở đường nóng**
- Mỗi lần lật chương `record()` decode→insert→encode→setString trên main isolate (max 200 entry). Không nhất quán với `feed_cache` đã dùng `Isolate.run`. Fix: chuyển sang isolate + debounce/ghi gộp khi lật nhanh.

**L4.5 · P2 — Payload cụt (200 nhưng JSON hỏng) → trả rỗng âm thầm, không retry**
- `decodeBody` parse lỗi → `null`; unwrap/`Json.list(null)` → `[]` → trang trắng/bỏ lỡ dữ liệu không báo. Phân biệt "không phải JSON hợp lệ" (→ ném ApiException để retry/hiện lỗi) với "rỗng hợp lệ".

**L4.6 · P3 — Cache per-nguồn không giới hạn (detail/chapterList/related/chaptersP1)**
- Áp LRU như `_contentCache` reader (`_maxCached`) để khỏi phình RAM phiên dài.

**L4.7 · P3 — `AuthController.restore()` không chống chạy lại khi in-flight**
- `restore` + `reloadForSource` có thể chạy song song → 2 `fetchAccount` cùng ghi `_user`. Giữ future đang chạy / ignore lần sau.

**Sạch:** timeout đủ (20s mọi nơi), client http dùng chung keep-alive đúng, batching categories đúng, prefetch song song + LRU 12 đúng, epub_download retry/backoff/gen-cancel chuẩn.

### Loop #5 — Reader UX/a11y (reader_page + reader/\*)

**L5.1 · P2 — Không chọn/copy văn bản khi đọc (tra từ/đánh dấu/share)**
- `reader_page.dart` render `Text` thường, không `SelectionArea`. Bọc `_buildBody` bằng `SelectionArea` (cân nhắc perf chương dài).

**L5.2 · P2–P3 — NavBar/title ẩn trong lúc load chậm → người đọc kẹt skeleton không lối thoát**
- `bottomNavigationBar: content==null ? null : _navBar()` → khi mạng chậm không có nút Trước/Sau/mục lục lẫn tiêu đề. Giữ navBar (ít nhất nút mục lục) khi `_loading`.

**L5.3 · P2 — Text phụ (chương/%) tương phản thấp trên nền tối (~3.3:1)**
- `reader_page.dart:457,469` alpha 0.6/0.5 trên nền đen — dưới AA. Tăng alpha ≥0.7 hoặc pha màu.

**L5.4 · P2 — Scale chữ kép với hệ thống**
- `paragraphStyle` đặt fontSize cố định nhưng `Text` chịu `MediaQuery.textScaler` → bật cỡ chữ hệ thống 1.5x sẽ nhân chồng. Chốt chính sách: `TextScaler.noScaling` cho body (reader tự quản cỡ) hoặc scale có kiểm soát.

**L5.5 · P3 — Mục lục dài (1000-3000 chương) không jump/search theo số**
- `reader_chapter_list_sheet.dart` — list virtualize + đánh dấu chương đang đọc + center đúng, nhưng phải kéo tay. Thêm ô nhập số chương/tìm kiếm.

**L5.6 · P3 — `_goTo` không reset scroll về 0 → nháy 1 frame sai vị trí**
- Thêm `_scroll.jumpTo(0)` trước khi set content (restore vẫn chốt lại sau).

**L5.7 · P3 (UX cốt lõi) — Thiếu swipe/tap lật trang + chế độ ẩn thanh immersive**
- AppBar + navBar luôn hiển thị; chỉ có nút Trước/Sau + phím. Bổ sung vùng tap 2 bên + swipe ngang + immersive khi đọc. Prefetch 1 bậc (lật nhanh 2 chương vẫn skeleton) → cân nhắc prefetch bậc 2.

**Sạch:** render virtualize (ListView.builder), scroll keeper đúng (restore theo layout-signature, flush đúng), settings sheet slider tự quản không ghi đĩa lặp, tương phản nền/chữ main ≥4.5:1.

### Loop #6 — EPUB/document + config/models (self-review)

**Sạch — không có vấn đề chặn:**
- `epub_builder.dart` — thuần hàm, escape XML đúng, `mimetype` không nén đúng chuẩn, luôn chạy `Isolate.run` khi dựng/scan (`download_page`). Biến thể cover đúng.
- `epub_download_service.dart` — retry + `_failBackoff * consecFails` + gen-cancel chuẩn (đã xác nhận ở loop trước).
- `config.dart` — hardcode khoá public duy nhất; base URL per-source đúng (không phình). OK.
- `models/*` — phẳng, không logic rời; `epub_settings/reading` nhỏ. OK.
- Micro-nit: `Colors.black` shadow cứng `story_cover.dart:38` nên đưa vào token shadow cho đồng bộ (P3).

---

## Ưu tiên gom (tổng hợp 5 loop trên)

| # | Hạng mục | Loop | Impact | Cost |
|---|----------|------|--------|------|
| 1 | Tách `_ChapterList` khỏi whole-page rebuild (detail) | L2.1 | Cao | TB |
| 2 | Retry/backoff + huỷ/dedup in-flight tầng HTTP | L4.1/4.2 | Cao | TB |
| 3 | `local_readings` JSON → isolate | L4.4 | Trung | TB |
| 4 | `_StatusPill` dùng token `online` (fix dark) | L3.1 | Trung | Thấp |
| 5 | NavBar/tiêu đề giữ lại khi load chậm (reader) | L5.2 | Trung | Thấp |
| 6 | `metruyencv` gọi 2 giới song song + tái dùng | L4.3 | Trung | Thấp |
| 7 | Payload cụt → báo lỗi thay vì rỗng âm thầm | L4.5 | Trung | Thấp |
| 8 | Giữ navBar khi loading + SelectionArea reader | L5.1/5.2 | Trung | TB |
| 9 | Skeleton 1 controller chung; RepaintBoundary thẻ | L3.3/3.4 | Trung | TB |
| 10 | a11y thấp: onAccent, semanticsLabel, heading, Hero, contrast text phụ | L3.x/L2.4/L5.3 | Thấp-Trung | Thấp |

> Ý kiến: làm nhóm 1–2 (P1/Cao) trước; nhóm 3–8 là nhanh-thắng tiếp theo; nhóm a11y gộp một đợt cuối. Không có gì chặn phát hành.

---

## PHẦN MỚI — 2026-08-19 [vòng loop #7–#8] (self-review models + code-health)

### Loop #7 — models / mappers / json (dạng dữ liệu)

**Sạch — thiết kế tốt, gần như không phải sửa:**
- `Json` helper khoan dung (text/integer/decimal/flag/date/httpUrl/objects/list) → mọi mapper dùng chung, không mỗi nơi tự parse. Đúng DRY.
- `SourceMapper` abstract + `chapterContentAsync` cho phép mapper nguồn chạy việc nặng (giải mã) trong isolate. Đúng hướng.
- `Story.fillGapsFrom` chỉ vá chỗ trống, không đè dữ liệu mới (xử lý đúng case detail mỏng hơn list). Rất chắc.

**P3 · micro-nit — `Story.fromStore` gán `chapterCount` sai nguồn dữ liệu**
- `story.dart` (`fromStore`): `chapterCount: (m['latest'] as num?)?.toInt() ?? 0` — gán **số chương mới nhất** (`latest`) cho `chapterCount` (tổng số chương). Đúng ngữ nghĩa phải là tổng số chương, nhưng lịch sử local chỉ lưu `latest`. Hệ quả: ô "còn N chương" / tổng chương ở lịch sử có thể hiển thị bằng chính số chương đang đọc thay vì tổng.
- Vì `fromStore` chỉ dùng cho lịch sử **local** (không đồng bộ, không vào detail), impact thấp. Fix: để `chapterCount` = 0 (mặc định) hoặc đổi tên trường lưu `totalChapters`; hoặc xác nhận Intent.

### Loop #8 — Code health (verify tool)
- ✅ `flutter analyze` → **No issues found!** (sạch 0 lỗi).
- ✅ `flutter test` → đang chạy, xem kết quả cuối (đoạn dưới).
- Dependency: `pub outdated` báo 20 gói có bản mới (**không tương thích constraint**): archive 4.1.0, file_picker 12.0.0, win32, jni... — không ép nâng; chỉ nên xem xét theo lộ trình, tránh vỡ API.
- Không phát hiện cảnh báo linter nào.

> ✅ `flutter test`: **525 pass / 14 fail** — toàn bộ 14 lỗi nằm trong `api_smoke_test.dart` (live-source smoke test đập thẳng nguồn thật: DocTruyenVN search, Sâu Truyện browse, TruyenHub `/api` 404...). Bản chất là **nguồn bên thứ ba trôi/drift API** (404/block/timeout), KHÔNG phải bug code app. Gợi ý: đánh dấu các test live-source là `@Tags(['live'])` / skip-mặc định (chạy riêng khi cần), giữ unit test luôn xanh — tránh CI đỏ giả.

---

## PHẦN MỚI — 2026-08-19 [vòng loop #9–#10] (self-review capabilities + test)

### Loop #9 — SourceCapabilities audit (độ nhất quán)
- `source_capabilities.dart` — mô hình "mặc định làm được + tắt cờ nguồn thiếu" tốt; UI ẩn/hiện điều khiển theo cờ (`hasAnyFilter`), nguồn mới khai đúng khả năng là màn hình tự thích ứng. Đúng DRY.
- **≈ 41 nguồn khai `capabilities:` tường minh**, chỉ 1 nguồn dùng mặc định — nhất quán rất cao. Không có lệch cờ gây mất tính năng.
- Note: xem lại nguồn duy nhất không khai `capabilities` — xác nhận là do chủ đích (mọi khả năng) hay sót (nên khai tường minh để tránh UI hiện điều khiển nguồn không thực sự làm). Kiểm tra thủ công khi chạm tới.

### Loop #10 — Tổ chức bộ test (74 file)
- ✅ Phân tách rõ: `*_endpoint_test.dart` (deterministic, mock/offline) + `*_parser_test.dart` + `*_live_smoke_test.dart` (đập nguồn thật). Tốt cho bảo trì.
- ✅ Unit/widget bao phủ đáng kể: `epub_builder`, `feed_cache`, `json`, `local_readings`, `reader_scroll_keeper`, `reader_settings`, `capabilities_ui`, `pill_choice`, `glass_card`, `source_registry`, `source_host_failover`, `session_per_source`...
- ⚠️ **14 fail đều nằm ở bộ live-smoke**: `api_smoke_test.dart` (gộp nhiều nguồn) + các `*_live_smoke_test.dart`. Nguyên nhân nguồn thật 404/block/timeout (TruyenHub `/api` 404, Sâu Truyện, DocTruyenVN...) — **không phải bug code**, nhưng làm CI đỏ giả.
- Đề xuất: đánh `@Tags(['live'])` cho toàn bộ live-smoke + `api_smoke_test.dart`, default run bỏ tag `live` → `flutter test` luôn xanh offline; chạy `flutter test --tags live` riêng khi muốn kiểm nguồn.

---

## ⭐ TỔNG KẾT BATCH LOOP (phiên 19-08 tối)
- Đã chạy **10 vòng loop review độc lập** (#1 existing + #2–#10): DetailPage, Widgets+theme, Data/API, Reader, EPUB/config, models/mappers, code-health, capabilities, test.
- **không có bug chặn phát hành**; `flutter analyze` sạch; 525 unit test qua (14 live-smoke fail do nguồn thật).
- Top việc nên làm: (1) tách `_ChapterList` khỏi whole-page rebuild; (2) retry/backoff + huỷ/dedup tầng HTTP; (3) `local_readings` JSON→isolate; (4) fix `_StatusPill` dark + a11y; (5) tag live-test.
- Nguồn mới khả thi xác nhận thêm: `saytruyen.vn` (Laravel, cùng họ medoctruyenchu). Loại: `metruyenhot.me` (trùng), `truyenfull.today` (chặn).
