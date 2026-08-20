# Research Loop — UI/UX & Performance Optimization
**Dự án:** Mê Truyện Chữ (Flutter, thư mục `metruyen_moi`)
**Ngày:** 2026-08-19 · 14:00 ICT
**Loại:** Phân tích + đề xuất (KHÔNG sửa code)
**Trạng thái build:** `flutter analyze` → *No issues found* (sạch, không warning/error)

> File này là tài liệu research vòng lặp UI/UX & performance. Chỉ ghi phát hiện và đề xuất;
> không đụng tới code app hay các file `docs/*` khác.

---

## 1. Phạm vi đã rà soát

Đã đọc toàn bộ luồng chính + dịch vụ then chốt:

- **Pages:** `home_page.dart`, `detail_page.dart`, `reader_page.dart`, `search_page.dart`,
  `reading_page.dart`, `account_page.dart`, `download_page.dart`, `source_page.dart`.
- **Reader nhóm:** `reader_page.dart`, `reader/reader_settings_sheet.dart`,
  `reader/reader_settings_controls.dart`, `reader/reader_chapter_list_sheet.dart`,
  `reader/reader_scroll_keeper.dart`.
- **Services/Utils:** `metruyen_api.dart`, `feed_cache.dart`, `utils/image_cache.dart`,
  `services/source/source_http.dart`, các `*_backend.dart` (lấy `truyenfull`, `metruyenchu` làm đại diện),
  `epub_store.dart`, `epub_builder.dart`, `epub_download_service.dart`.
- **Theme:** `theme/app_theme.dart`, `theme/tokens.dart`, `theme/reader/reader_theme.dart`,
  `theme/reader/reader_settings.dart`, `widgets/app_cover.dart`, `widgets/story_cover.dart`,
  `widgets/story_list_tile.dart`.

**Điểm mạnh đã có (nên giữ):** decode ảnh đúng cỡ hiển thị (`decodeWidth`/`memCacheWidth`),
stale-while-revalidate cho trang chủ + `prefetchCovers`, isolate cho epub/json nặng
(`feed_cache`, `epub_store`, `epub_builder`, `metruyenchu` AES), scroll keeper bỏ qua frame
dao động, `ValueListenable` cho % đọc, `_LocalSlider` tách rebuild slider khỏi sheet, index
scroll cho danh sách chương.

---

## 2. Bảng ưu tiên

| Hạng mục | Tác động | Vị trí | Đề xuất |
|---|---|---|---|
| 1. Kéo slider font/rợn dòng → rebuild toàn trang đọc | Jank khi kéo; relayout hàng trăm đoạn văn mỗi nấc | `reader_page.dart:415` (`onChanged: setState`), `reader_settings_sheet.dart` | P1 — cô lập subtree chữ bằng `ValueNotifier<ReaderSettings>` + `ValueListenableBuilder` |
| 2. Parse HTML chapter chạy trên main isolate (nguồn cào HTML) | Đứng hình/giật frame khi mở chương ở nguồn chậm | `truyenfull_backend.dart:200-213`, `source_http.dart:142` (json.decode) | P1 — bọc parse nặng vào `Isolate.run` (theo precedent `metruyenchu`/epub) |
| 3. `BackdropFilter` (sigma 10) vùng header khi cuộn | Repaint/composite toàn vùng mỗi frame lúc collapse | `detail_page.dart:447`, `detail_page.dart:563` | P2 — dùng `ImageFiltered` tĩnh thay `BackdropFilter`; giữ `RepaintBoundary` |
| 4. Header `LayoutBuilder` + `AnimatedOpacity` mỗi frame cuộn | Recompute/relayout title mỗi scroll event | `detail_page.dart:311-318` | P2 — thay bằng `FlexibleSpaceBar`/so sánh `maxHeight` không rebuild cả title |
| 5. `prefetchCovers` giữ `ImageStreamListener` không gỡ | Tích luỹ listener qua nhiều trang (RAM dùng dần) | `utils/image_cache.dart:55-57` | P2 — gỡ listener khi decode xong / dùng flag bounded |
| 6. Chuyển nguồn `clear()` toàn bộ image cache | Bìa mới bị decode lại toàn bộ, flicker thoáng | `main.dart:84-85` | P3 — chỉ clear theo source/URL prefix, giữ disk cache |
| 7. Chữ phụ + icon lock trong danh sách chương alpha thấp | Tương phản thấp (a11y) trên nền sáng | `reader_chapter_list_sheet.dart:216,250,261,268` | P3 — nâng alpha/đổi `onSurfaceVariant` đảm bảo ≥ 4.5:1 |
| 8. `HapticFeedback.lightImpact()` đồng bộ mỗi lần lật chương | Trễ nhỏ trên UI thread khi lật nhanh | `reader_page.dart:354` | P3 — fire-and-forget / bỏ qua khi đang kéo sheet |

---

## 3. Phát hiện chi tiết

### P1-1 — Kéo slider cài đặt đọc rebuild toàn trang **ReaderPage**
- **Vị trí:** `reader_page.dart:410-424` (`_openSettings`), `reader_settings_sheet.dart:78-86`.
- **Phân tích:** `showReaderSettings` nhận `onChanged: (next) => setState(() => _settings = next)`.
  Kéo slider "Cỡ chữ"/"Giãn dòng" bắn liên tục (mỗi nấc trượt), và mỗi lần đó **rebuild toàn bộ**
  `ReaderPage` — Scaffold, AppBar, `_navBar`, và đặc biệt là cây chữ của chương (có thể vài trăm
  `Text`). `_buildBody` cũng tính lại `titleStyle`/`paragraphStyle` mỗi rebuild. Trên chương dài,
  đây là nguồn jank chính khi kéo slider, dù sheet đang che lên trên.
- **Chi phí:** Cao trên chương dài (relayout + relayout lười nhưng vẫn build lại toàn widget chữ
  đang thấy mỗi nấc).
- **Đề xuất:** 
  1. Đưa `ReaderSettings` vào `ValueNotifier<ReaderSettings>`; trong reader chỉ bọc phần cây chữ
     (body) bằng `ValueListenableBuilder` — kéo slider chỉ rebuild phần text, không chạm AppBar/nav.
  2. Hoặc `onChanged` chỉ update một biến + `markNeedsLayout` cho riêng viewport chữ; giữ nguyên
     pattern `onCommitted` lưu đĩa.

### P1-2 — Parse HTML chapter chạy trên main isolate ở nguồn cào HTML
- **Vị trí:** `truyenfull_backend.dart:200-213`, đại diện cho nhóm nguồn HTML (`*_backend.fetchChapterContent`);
  `source_http.dart:140-146` (`json.decode(utf8.decode(...))` trên UI cho response lớn).
- **Phân tích:** Khác `metruyenchu` (dùng `chapterContentAsync` → isolate cho AES), các nguồn cào
  HTML parse đồng bộ ngay trên main isolate sau khi có response. Regex quét toàn bộ HTML một chương
  là CPU-bound vài chục–vài trăm ms tuỳ độ dài — block frame đúng lúc người dùng đang chờ mở
  chương. Nguồn slowest (truyenfull family, đã được ghi chú là chậm) chịu nặng nhất.
- **Chi phí:** Trung bình–cao, phụ thuộc độ dài chương; hiện rõ trên điện thoại yếu.
- **Đề xuất:** Bọc lời gọi `_parse.chapterContent(...)` vào `Isolate.run` (làm sẵn trong
  `reader_page._offlineChapter`/`epub_builder.parseParagraphs` — mẫu có sẵn trong codebase). Cache
  kết quả như cũ. Response JSON lớn của `decodeBody` cũng nên cân nhắc decode isolate nếu chứng được
  chậm.

### P2-3 — `BackdropFilter` vùng header tái composite khi cuộn
- **Vị trí:** `detail_page.dart:447-452` (narrow header), `detail_page.dart:563-567` (desktop header).
- **Phân tích:** `BackdropFilter` phải composite toàn bộ vùng (blur nền động) mỗi frame. Header
  `SliverAppBar` pinned + `FlexibleSpaceBar` → không phải scroll nào cũng vẽ lại, nhưng mỗi giai đoạn
  thu gọn sẽ repaint vùng lớn. Đã giảm sigma 24→10 (ghi chú có sẵn), đúng hướng. Blur đè lên **một
  ảnh tĩnh** (bìa) nên không cần động.
- **Chi phí:** Cao nhất trên desktop rộng; thoáng khi cuộn header.
- **Đề xuất:** Với background là ảnh tĩnh, thay `BackdropFilter` bằng `ImageFiltered` (blur 1 lần,
  rẻ) hoặc giảm sigma thêm / đóng băng blur trong lúc user đang scroll. Giữ `RepaintBoundary`.

### P2-4 — Header rebuild mỗi frame cuộn
- **Vị trí:** `detail_page.dart:311-318` (`LayoutBuilder` + `AnimatedOpacity` trong `FlexibleSpaceBar.title`).
- **Phân tích:** `LayoutBuilder` chạy lại mỗi thay đổi layout (mỗi frame co/giãn header), và
  `AnimatedOpacity` kích hoạt animation mỗi lần chuyển trạng thái — thừa khi chỉ cần hiện/ẩn tên.
  Vùng title nhỏ nên chi phí thấp, nhưng gộp với P2-3 làm header pin trở nên đắt.
- **Đề xuất:** Dùng `FlexibleSpaceBar` chuẩn với `title` tĩnh + `BackgroundOpacity` hoặc so sánh
  `collapsed` bằng cờ không cần `AnimatedOpacity` mỗi frame; tách title thành widget `const` khi có thể.

### P2-5 — `prefetchCovers` giữ `ImageStreamListener` vĩnh viễn
- **Vị trí:** `utils/image_cache.dart:50-57`.
- **Phân tích:** Mỗi lần prefetch gắn `ImageStreamListener((_, _) {})` và **không bao giờ gỡ**. Comment
  giải thích có chặn (≤10/lần) nên ổn, nhưng qua nhiều trang (home load-more, search, reading) các
  listener tích luỹ trong `ImageImageStream`, giữ `ImageInfo` và cả stream sống.
- **Chi phí:** Thấp, tăng dần theo số trang đã mở trong phiên.
- **Đề xuất:** Gỡ listener trong callback khi decode xong (dùng `ImageStreamListener` với
  `onImage` có `removeListener`), hoặc fallback về `precacheImage` (tự dọn) thay vì tự nghe stream.

### P3-6 — Chuyển nguồn xoá toàn bộ image cache
- **Vị trí:** `main.dart:84-85` (`PaintingBinding.imageCache.clear()` + `clearLiveImages()`).
- **Phân tích:** Hợp lý để tránh lẫn bìa nguồn cũ ↑, nhưng xoá sạch khiến **mọi bìa nguồn mới**
  phải decode lại từ đầu (flash + tốn RAM thoáng qua). Disk cache khoá theo URL nên không mất ảnh,
  chỉ mất bản decode đang dùng.
- **Đề xuất:** Giữ ý nghĩa khi đổi nguồn, nhưng cân nhắc chỉ xoá bìa thuộc source (đã làm theo nguồn
  ở cache tầng trên) hoặc để `clearLiveImages` + không `clear` toàn bộ nếu muốn giữ decode ảnh dùng chung.

### P3-7 — Tương phản chữ phụ / icon trong danh sách chương
- **Vị trí:** `reader_chapter_list_sheet.dart:216,250,261,268` —
  `onBg.withValues(alpha: 0.4–0.55)` cho tên phụ, "Đang đọc", icon lock.
- **Phân tích:** Trên nền sáng (light/gray/sepia), chữ ở alpha ~0.45–0.55 có thể rớt dưới ngưỡng
  WCAG 4.5:1 — dễ đọc được nhưng gần giới hạn, nhất là font 12.5px.
- **Đề xuất:** Dùng token `onSurfaceVariant`/nâng alpha ≥ 0.6 cho text, giữ alpha thấp chỉ cho icon
  trang trí (lock).

### P3-8 — Haptic đồng bộ mỗi lần lật chương
- **Vị trí:** `reader_page.dart:352-355` (`_pageTurnFeedback` → `HapticFeedback.lightImpact()`).
- **Phân tích:** `lightImpact()` là platform channel đồng bộ. Lật chương nhanh (phím mũi tên /
  giữ phím) gọi liên tục → trễ nhỏ trên UI thread.
- **Đề xuất:** Bọc `await`/fire-and-forget (`unawaited`) hoặc bỏ qua khi có nhiều lần lật trong
  khoảng ngắn.

---

## 4. Hạng mục đã đánh giá nhưng KHÔNG phải vấn đề (đã xử lý tốt)
- Slider sheet: `_LocalSlider` giữ state riêng → kéo slider **không** rebuild palette/font list.
- Hero carousel: timer auto-advance có dispose, dừng khi user chạm, dot dùng `_HeroDots` riêng.
- Reader scroll keeper: bỏ qua frame dao động, `_ratioStep`, `endOfFrame`, không chờ await trong
  `_load` (tránh kẹt vòng quay).
- IndexedStack + lazy build tab: tab chưa mở không gọi API; chuyển tab không mất scroll.
- Empty/error/skeleton: phủ đều Home, Search, Detail, Reading, Reader (kể cả skeleton tông theo nền
  đọc).

---

## 5. Kết luận

Codebase đã chủ động tối ưu ở mức tốt (decode-width, isolate cho epub/json, stale-while-revalidate,
tách rebuild). Hai lỗ hổng đáng làm trước nhất nằm ở **trang đọc**: (1) kéo slider cài đặt rebuild
toàn trang đọc gây jank trên chương dài, và (2) các nguồn cào HTML parse chương trên main isolate gây
đứng hình lúc mở chương — cả hai đều có hướng khắc phục rẻ nhờ mẫu isolate/ValueListenable đã có sẵn
trong repo. Sau đó là loạt tối ưu vẽ lại header chi tiết (BackdropFilter + LayoutBuilder) và làm sạch
listener prefetch để phiên dài không tích lũy tài nguyên. Các hạng mục P3 (tương phản, haptic, cache
xoá toàn bộ) là tinh chỉnh nhỏ, không khẩn. Ưu tiên triển khai P1 trước, P2 theo sau; không có rào
cản kỹ thuật nào ngoài việc thay cơ chế state của reader.


---

## 6. Vòng 2 — 2026-08-19 · 15:30 ICT

> Loop 2: rà lại các trang còn lại + dịch vụ lưu trữ tiến độ đọc. **KHÔNG sửa code.**
> Build vẫn sạch: `flutter analyze` → *No issues found*.

### 6.1 Đã có từ trước (đừng làm lại)
- **P1-1** kéo slider cài đặt rebuild toàn `ReaderPage` → đã ghi ở mục 2/P1-1.
- **P1-2** parse HTML chapter trên main isolate (`source_http.dart`, `*_backend.fetchChapterContent`) → đã ghi.
- **P2-5** `prefetchCovers` giữ `ImageStreamListener` không gỡ → đã ghi.
- **L4.4** (từ `review-ui-ux-performance.md`) `local_readings.record()` `jsonEncode` trên main isolate → đã phát hiện trước — không liệt kê lại.

### 6.2 Bảng hạng mục mới của vòng này

| Hạng mục | Tác động | Vị trí | Đề xuất |
|---|---|---|---|
| 1. NEW — `ReadingProgressStore.save()` `jsonEncode` + `_pruned` trên main isolate, trong hot path cuộn đọc | Trễ/giật thoáng mỗi 500ms cuộn + khi lật chương (flush) trên chương dài, nhiều chương đang mở | `services/reading_progress.dart:84,106-127` (gọi từ `reader_scroll_keeper.dart:151-153,177-189`) | P2 — chuyển `_pruned` + `jsonEncode` sang `Isolate.run` (mẫu `feed_cache`/`epub_store` có sẵn), trả về chuỗi rồi `setString` trên main |
| 2. NEW — `ReaderScrollKeeper._onScroll` tạo `Timer` mới mỗi lần trong dải 500ms | Một `Timer` treo chờ mỗi nhịp cuộn khi chưa ghi — dư thừa | `reader_scroll_keeper.dart:151-154` | P3 — khi `_saveTimer != null` chỉ cập nhật `_dirty`, không tạo thêm timer |
| 3. Nhắc lại đã tốt (không phải vấn đề) | — | `detail_page.dart`, `reader_page.dart` | `RepaintBoundary` quanh `_HeaderBackground`, `_StatsRow` dùng skeleton riêng, `_LocalSlider` tách rebuild, index-scroll sheet chương, offset-pixel restore đã đúng hướng |

### 6.3 Phát hiện chi tiết — hạng mục MỚI đáng chú ý nhất vòng này

**NEW (P2) — `ReadingProgressStore.save()` encode + prune trên main isolate, trong hot path đọc**
- **Vị trí:** `services/reading_progress.dart:84` (`jsonEncode(_pruned(table))`) và `_pruned`
  (`reading_progress.dart:106-127`); người gọi là `ReaderScrollKeeper._save()` qua
  `reader_scroll_keeper.dart:177-189`, được kích hoạt bởi `Timer(_saveEvery=500ms)` mỗi khi người dùng
  cuộn chương.
- **Phân tích:** Mảnh riêng so với `local_readings.record()` (L4.4). Khi cuộn một chương dài, sau mỗi
  500ms cuộn liên tục, `_save` được gọi → `_pruned` dựng lại toàn bộ map (`JsonMap`) của **toàn bộ
  bảng tiến độ** (nhiều bộ × nhiều chương, tối đa 400 entry) để cắt LRU, rồi `jsonEncode` toàn bộ trên
  UI thread. Trên chương dài + nhiều chương đang mở, mỗi chu kỳ 500ms là một đợt build map + encode
  hàng trăm entry — đúng lúc người dùng đang cuộn (frame cháy).
- **Chi phí:** Thấp–trung bình mỗi lần nhưng lặp lại mỗi 500ms cuộn + mỗi lần lật chương/flush thoát
  là điểm nóng về tần suất. `_maxEntries=400` giữ bảng lớn nhất trong các store dạng này.
- **Đề xuất:** Chuyển khối `_pruned(table)` + `jsonEncode(...)` sang `Isolate.run` — trả về `String`
  rồi `_sp.setString` trên main. Mẫu `feed_cache.dart` / `epub_store.dart` có sẵn trong repo. Cache kết
  quả encode nếu bảng không đổi.

**NEW (P3) — `ReaderScrollKeeper._onScroll` khởi tạo `Timer` thừa trong dải 500ms**
- **Vị trí:** `reader_scroll_keeper.dart:151-154`: mỗi lần `_onScroll` chạy trong khi chưa có timer,
  nó tạo `Timer` mới. Nếu người dùng cuộn liên tục, sau mỗi lần timer bắn thì lần cuộn kế lại tạo timer
  mới — đúng ý đồ (throttle) nhưng chỉ cần đặt `_dirty` khi timer còn sống.
- **Đề xuất:** Khi `_saveTimer != null`, chỉ cập nhật `_offset/_ratio/_dirty` mà không tạo thêm timer;
  gọn code + tiết kiệm một đối tượng timer.

### 6.4 Kết luận vòng 2
Không có P1 mới — hai điểm nóng P1 đã được loop trước bắt đúng (slider + parse HTML). Phát hiện mới
đáng làm nhất là **`ReadingProgressStore.save()` encode trên main isolate trong hot path đọc** (P2),
cùng hướng với L4.4 nhưng ở một store khác chạy với tần suất cao hơn (mỗi 500ms cuộn). Các hạng mục
còn lại là tinh chỉnh P3. Build sạch, không có rào cản kỹ thuật; nên gộp việc isolate hoá
ReadingProgressStore vào cùng đợt làm L4.4.


---

## 7. Vòng 3 — 2026-08-19 · 15:14 +07

> Loop 3: rà lại các phát hiện đã có (fix status) + tìm vấn đề performance MỚI ở tầng
> tab/navigation, reader skeleton, danh sách chương. **KHÔNG sửa code.**
> Build vẫn sạch: `flutter analyze` → *No issues found* (2.0s).

### 7.1 Trạng thái các phát hiện đã có (cập nhật)

**Vẫn còn (chưa sửa):**
- **P1-1** kéo slider cài đặt rebuild toàn `ReaderPage` → vẫn còn: slider
  `onChanged` ở `reader_settings_sheet.dart:86,100` gọi `widget.onChanged` →
  `reader_page.dart:415` `setState(() => _settings = next)` rebuild cả Scaffold + cây
  chữ mỗi nấc trượt. Chưa đưa vào `ValueNotifier<ReaderSettings>`.
- **P1-2** parse HTML chapter trên main isolate → vẫn còn: `truyenfull_backend.dart:200-206`
  `_parse.chapterContent(html)` đồng bộ trên main; `source_http.dart:140-146`
  `json.decode(utf8.decode(bodyBytes))` cũng chạy main. Chưa bọc `Isolate.run`.
- **P2-3** `BackdropFilter` sigma 10 → vẫn còn `detail_page.dart:447,563`.
- **P2-4** header `LayoutBuilder` + `AnimatedOpacity` → vẫn còn `detail_page.dart:311-318`.
- **P2-5** `prefetchCovers` giữ `ImageStreamListener` không gỡ → vẫn còn
  `utils/image_cache.dart:55-56`.
- **P3-6** đổi nguồn `imageCache.clear()` toàn bộ → vẫn còn `main.dart:84-85`.
- **P3-7** tương phản chữ phụ/icon trong mục lục → vẫn còn
  `reader_chapter_list_sheet.dart:216,262,268` (alpha 0.4–0.55).
- **V2-P2** `ReadingProgressStore.save()` encode/prune trên main isolate → vẫn còn
  `services/reading_progress.dart:84`. Ngoài chu kỳ timer 500ms khi cuộn, còn bị kích
  ngay trong `_goTo` lật chương: `_keeper.flush()` (`reader_scroll_keeper.dart:129-133`)
  gọi `_save()` đồng bộ → `jsonEncode(_pruned(table))` chạy ngay trên frame lật chương
  (hàng trăm entry) — càng nhấn mạnh mức ưu tiên của V2-P2.
- **V2-P3** scroll-keeper tạo `Timer` mới mỗi dải 500ms → vẫn còn
  `reader_scroll_keeper.dart:151-154` (`_saveTimer ??= Timer(...)`).

**Đã xử lý / cải thiện (xác nhận lại):**
- **P3-8** haptic: `reader_page.dart:344-346` giờ là `static void _pageTurnFeedback()`
  gọi `HapticFeedback.lightImpact()` **không await** trong `_goTo` — đã là fire-and-forget.
  → coi như đã xử lý.
- **P2 decode-width** đã thống nhất: prefetch dùng đúng `cover ?? list` cỡ 720 khớp
  `decodeWidth` trần AppCover (`image_cache.dart:36,44`) — không còn tải thừa 250px.
- **A7 download tile** đã dùng `ValueListenableBuilder` scoped theo
  `service.status`/`service.pending` (`download/download_sections.dart:130-135`) thay cho
  setState toàn list — cải thiện so với lần review trước.
- **Home loadMore** đã gộp append + cờ loading vào 1 setState (`home_page.dart:156-158`).

### 7.2 Bảng hạng mục MỚI vòng này

| Hạng mục | Tác động | Vị trí | Đề xuất |
|---|---|---|---|
| 1. NEW — `IndexedStack` giữ tab nền sống, hero Home vẫn auto-lật timer 5s khi user ở tab khác | CPU/layout/paint phí liên tục mỗi 5s bất kể tab đang dùng; góp thêm jank trên máy yếu | `main.dart:247-253` (IndexedStack), `home_page.dart:479-491` (auto Timer) + `:494-502` (animateToPage) | P2 — dừng timer auto khi tab không hiển thị: bọc `IndexedStack` trong `TickerMode(enabled: _index==0)` **và** gate `Timer` theo tab thấy (TickerMode chỉ dừng animation theo Ticker, không dừng `Timer`); đơn giản nhất là truyền cờ `active`/pause khi RootShell đổi index |
| 2. NEW — Reader skeleton mỗi dòng 1 `AnimationController` + AnimatedBuilder/Opacity | 8-9 dòng x 1 ticker + 1 saveLayer mỗi lần mở chương đang tải (lặp pattern L3.3) | `reader_page.dart:691-737` (`_ReaderPara`) | P3 — dùng 1 controller chung + `FadeTransition`, như gợi ý L3.3, thay vì controller riêng mỗi dòng |
| 3. NEW — Danh sách chương `SliverList.separated` thiếu itemExtent + `_ChapterTile` không RepaintBoundary | List 1000-3000 chương: khi cuộn repaint vùng tile lẫn divider mỗi frame | `detail_page.dart:384-408` (`_buildChapterSliver`), `:849` (`_ChapterTile`) | P3 — thêm `itemExtent` cố định (tile dense ~56px) + bọc tile `RepaintBoundary` (nối dài ý L3.4) |

### 7.3 Phát hiện chi tiết — hạng mục MỚI đáng chú ý nhất

**NEW (P2) — Tab nền trong `IndexedStack` vẫn chạy timer/auto-advance**
- **Vị trí:** `main.dart:247-253` dựng `IndexedStack(index: _index, children: [...])` giữ
  toàn bộ tab đã `_built` (Home luôn built từ index 0); `home_page.dart:479-491`
  `_HeroCarouselState._restartTimer()` lập `Timer(5s, _autoAdvance)` và `:494-502`
  `animateToPage` mỗi 5s.
- **Phân tích:** `IndexedStack` mount + **lay out tất cả** các con, chỉ paint 1 con đang
  chọn. Vì HomePage không bị dispose khi đổi tab (đó là mục đích giữ state/scroll), cái
  `Timer` 5s của hero **không có cơ chế dừng** khi người dùng rời tab Home sang Đang
  đọc/Tải xuống/Tài khoản/Nguồn. Mỗi 5s app tự `animateToPage(450ms)` một carousel đang
  nằm ngoài màn hình → chatbot layout/paint phí, animation chạy nền liên tục suốt phiên
  mở app. Khác `TickerMode` (dừng animation Ticker-driven của nhánh ẩn), `Timer` không tự
  pause theo visibility → phải gate chủ động.
- **Chi phí:** Thấp mỗi nhịp, nhưng lặp vô hạn mỗi 5s khi app mở, không phụ thuộc tab
  đang dùng; gộp với mọi animation khác của tab ẩn làm nặng thêm tổng CPU.
- **Đề xuất:** Khi RootShell đổi `_index` (khác 0), báo HomePage tạm dừng auto-timer
  (cờ `active` truyền xuống hoặc thêm listener), hoặc đưa auto-advance về dùng
  `Ticker`/`AnimationController` (dừng được qua `TickerMode`) thay vì `Timer`. Giữ
  `IndexedStack` (lợi ích giữ state/scroll đáng giá), chỉ tắt animation nền.

### 7.4 Kết luận vòng 3
Không có P1 mới — các điểm nóng P1 (slider + parse HTML) vẫn còn nguyên và chưa được
sửa. Không có phát hiện P1/P2 mới nào ở mức chặn phát hành; đáng chú ý nhất là việc
tab nền vẫn chạy auto-advance hero (P2, mới) và củng cố V2-P2 (encode tiến độ đọc cũng
bị kích ngay trong frame lật chương chứ không chỉ timer cuộn). Hai mục P3 mới (reader
skeleton per-line controller, danh sách chương thiếu itemExtent) là tinh chỉnh. Build
sạch (flutter analyze → No issues found). Ưu tiên thực thi: giữ nguyên thứ tự —
P1-1/P1-2 trước, V2-P2 kế, rồi tắt auto-timer tab nền (V3-P2).
## Vòng 4 — UI/UX scan (2026-08-19 16:26 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-19 16:27 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🖥️ Heartbeat agent — 2026-08-19 16:28 +07
- `flutter analyze` → **No issues found** (errors=0, warnings=0).
- Codebase ổn định, không có regression mới phát sinh trong phiên này.
- Ưu tiên chưa xử lý còn mở (xem đầu file): P1-1 slider rebuild ReaderPage, P1-2 parse HTML trên main isolate, P2-3 BackdropFilter header, P2-5 prefetchCovers giữ listener. Phiên sau đi sâu theo thứ tự P1 → P2.

---

## 8. Night-loop 5 — 2026-08-19 · 16:59 +07

> Loop đêm: rà tầng còn ít bị soi nhất (facade `metruyen_api.dart` + 4 list-page) +
> xác nhận lại trạng thái các mục P1. **KHÔNG sửa code.**
> `flutter analyze` → **No issues found** (3.5s, exit 0).

### 8.1 Xác nhận lại mục cũ quan trọng

- **P1-1 (slider rebuild ReaderPage) — VẪN CÒN:** `reader_settings_sheet.dart`
  `onChanged` → `reader_page.dart:415` `setState(() => _settings = next)` vẫn rebuild
  cả Scaffold + cây chữ mỗi nấc trượt. Chưa có `ValueNotifier<ReaderSettings>`.
- **P1-2 (parse HTML trên main isolate) — VẪN CÒN:** grep `Isolate.run` toàn bộ
  `services/sources/` chỉ hit **`metruyenchu_crypto.dart` (2 chỗ)** — tức chỉ nguồn
  metruyenchu chạy decode AES trong isolate. Mọi nguồn cào HTML (truyenfull family,
  madara, tieuthuyet, truyentv, ztruyen, yeutruyen…) vẫn parse đồng bộ trên main:
  `truyenfull_backend.dart:202` `_parse.chapterContent(html)` +
  `truyenfull_parser.dart:204` (regex quét HTML) — không có isolate wrapper.
  Điều này xác nhận P1-2 là **mảng rộng hơn 1 file**: không phải truyenfull riêng
  mà là ~10 backend HTML; fix nên làm ở tầng `fetchChapterContent` chung (bọc
  `chapterContentAsync`/`Isolate.run` theo precedent `metruyenchu`) thay vì per-file.

### 8.2 Phát hiện MỚI

**NEW (P2) — Lỗi load-more gây "retry storm": mỗi event scroll gọi lại `_loadMore()`**
- **Vị trí:** `home_page.dart:132-136` + `:149-177`; `search_page.dart:56-60,87-95`
  (khỏi `force`); `reading_page.dart:100-104,118-121`; cùng pattern ở
  `detail_page.dart` (load thêm chương).
- **Phân tích:** Cả 4 page đều guard `if (_loading || !_hasMore) return;` — nhưng
  **lỗi mạng không đặt cờ nào chặn retry**. Kịch bản: `_loadMore` page 2 fail →
  `_error` set, `_loading=false`, `_hasMore=true`. Người dùng cuộn chạm đáy →
  `_onScroll` fire mỗi frame/scroll-event, mỗi lần gọi lại `_loadMore()` (vì
  `_loading` vừa false) → **mỗi lần chạm đáy là một request API mới**. Trên
  CustomScrollView của Home, một lần kéo-tới-đáy-tiếp-tục sinh nhiều scroll event
  → hàng loạt request dồn dập vào đúng nguồn vừa fail (bị block/timeout) — tốn
  pin, đập nguồn, và mỗi lần request về (fail) lại `setState` 2 lần (rebuild
  CustomScrollView + footer) chồng lên nhau. Footer "Thử lại" (home_page.dart:434-440)
  cũng gọi `_loadMore()` mà không cần người dùng cuộn thêm.
- **Chi phí:** Trung bình — không crash, nhưng là vòng lặp request lỗi vô hạn mỗi
  khi cuộn chạm đáy trong thời gian nguồn đang lỗi; cũng làm `_writeFeedCache`/
  `prefetchCovers` không bao giờ chạy lại tới khi hết lỗi.
- **Đề xuất:** Thêm cờ `_retryBlocked = true` khi `_loadMore` catch ApiException
  (reset khi `_error` được xoá qua nút "Thử lại" hoặc khi scroll ra khỏi đáy
  một khoảng), guard đầu `_loadMore`: `if (_retryBlocked) return`. Hoặc throttle:
  chỉ cho phép retry khi `pixels < maxScrollExtent - 400` đã được "nhả" (user
  cuộn lên rồi mới chạm đáy lại). Áp dụng nhất quán 4 page.

**NEW (P3) — `HomeSkeleton` desktop: `columns * 3` ô skeleton GridView khi load lần đầu**
- **Vị trí:** `skeleton.dart:180-192` (`HomeSkeleton` → `GridView.builder(itemCount: columns * 3)`).
- **Phân tích:** Trên màn ≥1500px `columns=5` → 15 `StoryGridSkeleton` (mỗi cái là
  AspectRatio + gradient + 3 `SkeletonBox`, mỗi `SkeletonBox` 1 `AnimationController`
  riêng theo L3.3) → ~15 ticker chạy song song ở frame đầu. Không jank thật sự
  (skeleton chỉ sống vài trăm ms) nhưng cộng dồn với hero carousel + load API.
- **Đề xuất:** Giới hạn `itemCount: columns * 2` hoặc dùng 1 controller shimmer
  chung (gộp với fix L3.3). P3 — cosmetic.

### 8.3 Đã kiểm tra, KHÔNG phải vấn đề mới (nhắc lại)
- `metruyen_api.dart` — throttle `trackReading` 30s + `_lastServerRead` dedup
  (metruyen_api.dart:280-293) đúng hướng, đã xử lý L4.4 phần đẩy server.
  Cache TTL per-nguồn (detail 5p, chapters 10p, categories 1h) nhất quán;
  `switchSource` clear đủ 6 cache. Không có in-flight dedup (vẫn L4.1) —
  đã ghi từ trước, không lặp.
- `search_page.dart` debounce 350ms + generation guard + `ListenableBuilder`
  suffixIcon — tách rebuild gõ phím khỏi danh sách, đúng pattern.
- `reading_page.dart` `_revalidate` giữ scroll + generation guard — đúng.
- `main.dart:247-253` IndexedStack — vẫn giữ tab sống; V3-P2 (hero timer chạy
  nền khi tab ẩn) vẫn chưa fix (đã ghi vòng 3, không lặp lại).
- `_ProgressBadge` (reading_page.dart:247-261) tạo 2 `TextStyle.copyWith` mỗi
  tile mỗi build — rẻ, không đáng ghi.

### 8.4 Kết luận loop 5
- **P1 mới: 0.** P1-1/P1-2 vẫn mở và là việc đáng làm nhất; P1-2 xác nhận phạm vi
  rộng (~10 backend HTML, chỉ metruyenchu có isolate).
- **P2 mới: 1** — retry storm load-more (mới, chưa từng ghi).
- **P3 mới: 1** — HomeSkeleton desktop 15 ticker.
- Build sạch.
## Vòng 5 — UI/UX scan (2026-08-19 17:13 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download/download_sections.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/skeleton.dart
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 6 — UI/UX scan (2026-08-19 17:59 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/source/source_http.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/truyenchutop/truyenchutop_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/ztruyen/ztruyen_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/firebase_auth_rest.dart
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-19 18:44 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-19 19:30 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/detail_page.dart
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-19 20:15 +07)
      68
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 2 — UI/UX scan (2026-08-19 21:01 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/utils/image_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/account_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/app_cover.dart
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-19 21:47 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/feed_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_crypto.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/epub/epub_download_service.dart
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-19 22:33 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 5 — UI/UX scan (2026-08-19 23:19 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download/download_sections.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/skeleton.dart
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
