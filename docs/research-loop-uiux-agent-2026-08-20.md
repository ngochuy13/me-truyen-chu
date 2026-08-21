
## 8. Agent vòng — 2026-08-20 · (đêm) — UI/UX & Performance

> Phạm vi lượt này: đường đi của hero carousel + cấu trúc tab (`main.dart` IndexedStack) +
> xác nhận lại P1-1 slider. `flutter analyze` → **No issues found!** (2.1s, exit 0). Không sửa code.

### 8.1 Phát hiện MỚI
**D1-N1 · P3 — Hero auto-advance Timer vẫn chạy ở tab ẩn (IndexedStack không dừng nó)**
- Vị trí: `lib/main.dart:247` `IndexedStack(index: _index, ...)` giữ mọi tab đã dựng sống
  (đúng comment `:246`); `lib/pages/home_page.dart:478` `_autoTimer = Timer(5s, _autoAdvance)`
  + `:497` `_controller.animateToPage(...)`.
- Cơ chế: đây là `Timer`, KHÔNG phải `AnimationController`/`Ticker` — nên khi tab Home bị
  ẩn (Offstage trong IndexedStack), `TickerMode` không tác động, `Timer` vẫn bắn đều mỗi 5s
  và `animateToPage` vẫn chạy animation khung hình ngầm cho PageView đang ẩn.
- Tác động: CPU/battery hao âm thầm khi người dùng đang ở tab khác (Đang đọc/Tìm...); đồng
  thời banner \"lật\" qua vài slide ngay cả khi người dùng không nhìn — quay lại tab là vị trí
  đã đổi, hơi \"mất kiểm soát\". IndexedStack nên đi kèm `TickerMode(enabled: _index == i)`
  nhưng TickerMode chỉ chặn Ticker, không chặn Timer.
- Đề xuất (P3, chi phí thấp): tạm dừng timer khi tab không hiển thị — truyền `active` (index
  hiện tại) xuống `_HeroCarousel` rồi trong `didUpdateWidget` nếu `active` đổi false thì
  `_autoTimer?.cancel()`, true thì `_restartTimer()`. Kèm tùy chọn quan sát lifecycle app
  (WidgetsBindingObserver) để cũng dừng khi app về nền. ~6-8 dòng.

**D1-N2 · P3 (tích cực, ghi nhận) — tương tác carousel đã chỉ-rebuild hàng chấm, không kéo PageView**
- `home_page.dart:476` `_dotsKey = GlobalKey<_HeroDotsState>` + `:581` chỉ `setState` trong
  `_HeroDots` khi lật -> vuốt carousel không rebuild lại 6 `_HeroCard` nặng. Thiết kế đúng
  (tránh mục \"chỉ mình dot rebuild\" kiểu naive setState root). Không đụng nữa.

### 8.2 Xác nhận lại mục cũ quan trọng
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN.** `reader_page.dart:415` vẫn
  `onChanged: (next) => setState(() => _settings = next)` kéo đổi style cả `ListView.builder`;
  grep `ValueNotifier<ReaderSettings>` toàn lib → 0 hit. Vẫn là mục \"đáng làm nhất\" của repo
  (nên cô lập style qua `ValueNotifier<ReaderSettings>` / `AnimatedBuilder` con thay vì setState root).

### 8.3 Kết luận vòng
- P1 mới: 0 (P1-1/P1-2/A3-N2 vẫn mở — nhóm đáng làm nhất không đổi).
- P2 mới: 0. P3 mới: 1 (D1-N1 hero timer trên tab ẩn) + 1 ghi nhận tích cực (D1-N2).
- Build sạch (`flutter analyze` No issues found).

## 9. Agent vòng — 2026-08-20 · (đêm) — UI/UX & Performance

> Phạm vi lượt này: rà thêm `search_page` / `reading_page` / `image_cache` / reader prefetch
> sau khi các lượt trước đã phủ hero timer & slider. `flutter analyze` → **No issues found!**
> (2.5s, exit 0). Không sửa code.

### 9.1 Phát hiện MỚI
**D1-N3 · P3 (tích cực, ghi nhận) — khớp decode-width đã được sửa đồng bộ qua `prefetchCovers`**
- Trước đây (review A2) prefetch 250px vs render 720px gây lưu thừa 2 biến thể disk-cache.
  Nay `image_cache.dart:11-14` `decodeWidth` chặn trần 720; `prefetchCovers` mặc định
  `width=720` + `_preferCover` (`cover ?? list`) khớp hero/lưới/related (`image_cache.dart:27,62`).
  Home/Search/Reading đều truyền đúng biến thể (`search_page.dart:112` width:198 poster.list;
  `home_page.dart:100,167`; `reading_page.dart:139`). Sửa hướng đúng & nhất quán — không đụng.

**D1-N4 · P3 — prefetchCovers giữ listener ImageStream vô thời hạn (không removeListener)**
- `image_cache.dart:50-57`: `.resolve()` + `stream.addListener(ImageStreamListener(...))` không bao
  giờ `removeListener`/`dispose`. `ImageStream` giữ listener giữ `ImageInfo` trong
  `PaintingBinding.imageCache` để bìa hiện ngay khi cuộn tới — chủ ý (comment :46-49 ghi rõ
  "số prefetch có chặn <=10 nên không lo rò rỉ").
- Đánh giá: đúng chủ đích, số prefetch có trần (6/8/10) nên rủi ro RAM phiên thấp. Chỉ nên để ý
  nếu một tương lai tăng `count` đáng kể hoặc gọi trên trang nhiều lần (search gõ từ khoá mới
  mỗi lần prefetch 8). Không cần sửa ngay — ghi nhận hằng số an toàn.

**D1-N5 · P3 (UX) — reader thiếu cảnh báo/chống mất tiến độ khi `_prefetchNeighbors` nuốt lỗi lặng lẽ**
- `reader_page.dart:238-245`: `_prefetchNeighbors` bắt `catch (_)` im lặng. Với tab nền IndexedStack
  giữ `_contentCache` phiên, nếu nhiều chương prefetch thất bại liên tiếp (nguồn tạm lỗi), người dùng
  lật "Sau" lại gặp skeleton từng chương mà không biết. Kết hợp D1-N1 (timer tab ẩn) là 2 điểm
  "nguồn tạm yếu" gây trải nghiệm đọc nối tiếp ngắt quãng. Đề xuất P3: prefetch nên lưu cờ
  `prefetchFailed[chapterId]` + đổi catch để chương vừa fail được đánh dấu; khi `_goTo` chạm đúng
  chương mà cờ đang set thì gọi `_load()` ngay thay vì lại chờ skeleton. Chi phí nhỏ (~6 dòng).

### 9.2 Xác nhận lại mục cũ quan trọng
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN** (`reader_page.dart:415` `onChanged setState`
  toàn body; không ValueNotifier<ReaderSettings>). Nhóm P1/P2 đáng làm nhất không đổi.

### 9.3 Kết luận vòng
- P1 mới: 0. P2 mới: 0. P3 mới: 2 phát hiện mới (D1-N4 ghi nhận hằng số; D1-N5 prefetch-fail UX)
  + 1 ghi nhận tích cực (D1-N3 decode-width đã khớp).
- Build sạch (`flutter analyze` No issues found).

## 10. Agent vòng — 2026-08-20 · 02:52 +07 — UI/UX & Performance

> Phạm vi: lướt tiếp các tầng ít đụng — `reading_page`, `detail_page` (sliver), `main.dart`
> (IndexedStack lười). `flutter analyze` → **No issues found!** (2.0s, exit 0). Không sửa code.

### 10.1 Phát hiện MỚI
**D2-N1 · P3 — prefetchCovers ở `reading_page.dart:139` chỉ chạm 8 tên đầu, không hiệu quả lúc phân trang**
- `_loadMore()` append xong rồi `prefetchCovers(_readings.take(8)...)`. Sau khi tải trang 2+, `take(8)`
  trả về đúng các phần tử **0..7** (luôn là mục của trang 1, đã prefetch rồi) → lần gọi sau là no-op,
  còn các mục MỚI vừa tải (sắp hiện khi cuộn tới) không được cache bìa.
- Tác động: P3. Mục tiêu (cuộn tới là bìa hiện ngay) chỉ đạt ở trang đầu; các trang sau vẫn nháy
  placeholder khi cuộn vào vùng mới. Không phải lỗi ảnh hưởng hiệu năng lớn vì `prefetchCovers` vốn có
  trần ≤10 và bìa tự load khi item dựng.
- Đề xuất: prefetch theo trang vừa đổ về, ví dụ `prefetchCovers(_readings.skip(pageOffset).take(8)...)`
  hoặc chỉ gọi khi `_page == 2` cho đúng tầm đầu trang 2. Chi phí ~2-3 dòng. (Ghi nhận hằng số nên để
  P3, không đụng ngay.)

**D2-N2 · P3 (tích cực, ghi nhận) — detail_page chapter list đã dùng SliverList lazy, an toàn cho truyện hàng nghìn chương**
- `detail_page.dart:384` `SliverList.separated` với `itemCount: _chapters.length + 1` — dựng 1 cell mỗi
  lần gọi `itemBuilder`; `_chapterIds` (dòng 40) chống trùng khi API lặp trang. Không vật lộn toàn bộ list.
- `main.dart:247` IndexedStack + `_built.contains(i)` (dòng 249-251) dựng tab LƯỜI (tab chưa mở là
  `SizedBox.shrink()`), giảm chi phí khởi động so với dựng cả 5 tab ngay. Ghi nhận tích cực, không đụng.

### 10.2 Xác nhận lại mục cũ quan trọng
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN** (`reader_page.dart:415` `onChanged setState` toàn
  body; không `ValueNotifier<ReaderSettings>`). Nhóm P1/P2 đáng làm nhất không đổi.
- **D1-N3 (decode-width 720 khớp) + D1-N1 (hero timer tab ẩn P3)** vẫn mở như lượt trước — không ghi lại chi tiết.

### 10.3 Kết luận vòng
- P1 mới: 0. P2 mới: 0. P3 mới: 1 (D2-N1 prefetch `take(8)` phân trang) + 1 ghi nhận tích cực (D2-N2 sliver lazy).
- Build sạch (`flutter analyze` No issues found).


## 11. Agent vòng — 2026-08-20 · 03:5x +07 — UI/UX & Performance

> Phạm vi lượt này: đường ghi tiến độ đọc (`ReaderScrollKeeper` + `ReadingProgressStore`)
> + xác nhận lại P1-1. `flutter analyze` → **No issues found!** (2.0s, exit 0). Không sửa code.

### 11.1 Phát hiện MỚI
**D3-N1 · P3 — ghi tiến độ đọc ghi lại TOÀN BỘ bảng mỗi lần save dồn (mỗi 500ms khi cuộn liên tục)**
- `reader/reader_scroll_keeper.dart:151-154` — khi cuộn liên tục, `_saveTimer ??= Timer(500ms, _save)`
  bắn **mỗi 500ms**; mỗi lần gọi `store.save` (`reader_scroll_keeper.dart:182-189`).
- `services/reading_progress.dart:84` — mỗi save `_table(source)` đọc LẠI toàn bộ
  JSON từ SharedPreferences, gộp 1 chương rồi `_pruned` quét **toàn bộ bảng** (tối đa
  `_maxEntries=400` chương, `:52`) và `jsonEncode` + `setString` ghi **lại cả blob**.
- Tác động: P3. Trong lúc cuộn mượt (đọc nhanh), cứ 500ms lại có một chuỗi
  read-toàn-bảng → quét-400-chương → encode → full-disk-write của SharedPreferences.
  Quan trọng là `save` (`:68`) không await-lock: hai lần save gần nhau có thể đọc cùng
  bản cũ và lần sau ghi đè mất chương vừa thêm của lần trước (mất tiến độ hiếm gặp,
  và càng nhiều chương/books thì càng dễ).
- Đề xuất (P3, chi phí thấp→TB): (a) gom đợt — chỉ `store.save` thật khi `flush()`
  (đổi chương/dispose) còn khi cuộn thì như hiện tại nhưng **đặt cờ dirty và dồn tối đa
  1 lần mỗi 2-3s** thay vì mỗi 500ms; (b) trong `save`, nếu bảng không đạt trần thì
  `setString` ghi nguyên (như cũ) — tiến độ bị mất tối đa vài giây nếu app chết đột ngột,
  chấp nhận được. (Ghi nhận hằng số, không đụng ngay.)

**D3-N2 · P3 (tích cực, ghi nhận) — restore tiến độ đúng & chống ghi đè chỗ đọc dở**
- `reader_scroll_keeper.dart:62-95`: restore dùng `_restoring` chặn sự kiện cuộn đổ về
  khi vừa gắn chương (`:68,90`), nhảy chính xác bằng `jumpTo(offset)` (`:102`) và còn
  `_jumpApprox` bù qua 4 nhịp khi đổi cỡ chữ/ngang màn hình (layout khác) (`:116`).
  Có đủ `flush()` trước khi đổi chương (`:128-133`). Thiết kế đúng — không đụng.

### 11.2 Xác nhận lại mục cũ quan trọng
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN** (`reader_page.dart:415` `onChanged
  setState` toàn body; không `ValueNotifier<ReaderSettings>`). Nhóm P1/P2 đáng làm nhất
  không đổi.
- **D1-N1 (hero timer tab ẩn P3), D1-N3 (decode-width 720 khớp), D2-N1 (prefetch take(8)
  phân trang P3)** vẫn mở như lượt trước — không ghi lại chi tiết.

### 11.3 Kết luận vòng
- P1 mới: 0. P2 mới: 0. P3 mới: 1 (D3-N1 ghi-tiến-độ full-table mỗi 500ms) + 1 ghi nhận
  tích cực (D3-N2 restore chống ghi đè).
- Build sạch (`flutter analyze` No issues found).


## 12. Agent vòng — 2026-08-20 · 04:5x +07 — UI/UX & Performance

> Phạm vi lượt này: rà tầng tải-file nặng (`epub_download_service` + `download_page`) sau
> khi các lượt trước đã phủ slider/search/reader prefetch/tiến độ. Không sửa code.
> `flutter analyze` → **No issues found!** (1.5s, exit 0).

### 12.1 Phát hiện MỚI
**D4-N1 · P3 — mỗi batch 10 chương lại ghi đè TOÀN BỘ file .epub (zip rebuild + disk write) trong `_downloadBook`**
- Vị trí: `services/epub/epub_download_service.dart:253-271` — vòng `while` lấy `batch = pending.take(batchSize)` (10 chương,
  `:254`), tải xong `_downloadBatch`, rồi **mỗi lần lặp gọi `_rebuild(file, ...)` (`:258`)**.
- `_rebuild` (`:355-374`): `Isolate.run(() => EpubBuilder.build(...))` zip-encode **toàn bộ** manifest + bodies đã tải, rồi `_store.write(file, bytes)` ghi **cả file** ra đĩa. Truyện 1000 chương → ~100 lần zip-encode + full-disk-write liên tục, mỗi lần càng lớn (tái encode cả những chương đã tải trước).
- Cơ chế an toàn hiện có: `_rebuild` chạy isolate (+ comment `:362-365` nói rõ zip là CPU nặng), nên **không giật frame** — đúng. Nhưng vẫn là I/O + CPU gấp ~100 lần cần thiết: các chương đã `downloaded=true` không hề thay đổi, chỉ cần thêm mục nhưng vẫn phải re-zip toàn file.
- Tác động: P3. Với sách hàng nghìn chương, thời gian tải kéo dài đáng kể (I/O đĩa lớn + tái encode ảnh/chuy hết), và đĩa mòn thêm khi tải nhiều truyện. Không phải lỗi chí mạng, nhưng là điểm tỷ lệ chi phí/dung lượng xấu nhất trong luồng tải.
- Đề xuất (P3, chi phí TB): gom `_rebuild` — chỉ rebuild khi (a) đủ N batch (vd 50 chương) hoặc (b) cuối truyện / gặp tường dừng. Giữa các batch không ghi file, chỉ thêm vào `bodies` trong RAM. Như vậy giảm ~5-10× số lần zip+write. Bù: nếu app chết giữa chừng thì mất phần chương từ batch reset gần nhất (vẫn hơn hiện tại vì hiện tại vẫn ghi mỗi batch). Ghi nhận hằng số an toàn, không đụng ngay.

### 12.2 Xác nhận lại mục cũ quan trọng
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN** (`reader_page.dart:415` `onChanged setState`
  toàn body; không `ValueNotifier<ReaderSettings>`). Nhóm P1/P2 đáng làm nhất không đổi.
- **D3-N1 (ghi-tiến-độ full-table mỗi 500ms P3)** vẫn mở như lượt trước — không ghi lại chi tiết.

### 12.3 Kết luận vòng
- P1 mới: 0. P2 mới: 0. P3 mới: 1 (D4-N1 epub rebuild-toàn-file mỗi batch) + 0 ghi nhận tích cực mới .
- Build sạch (`flutter analyze` No issues found).

## 13. Agent vòng — 2026-08-20 · 05:5x +07 — UI/UX & Performance

> Phạm vi lượt này: luồng đổi nguồn (source switch) trong reader/search — cạnh tranh
> in-flight request khi nguồn bị dispose giữa chừng. Không sửa code.

### 13.1 Xác nhận + Phát hiện MỚI
**D5-N1 · P3 (race) — bỏ kết quả cũ nhưng request đang bay vẫn gọi trên `_impl` đã bị dispose khi đổi nguồn**
- Vị trí: `search_page.dart:98` `await widget.api.searchStories(...)`; `metruyen_api.dart:63`
  `switchSource()` gọi `_impl.dispose()` rồi `_build(s)`. `search_page.dart:94` chỉ dùng
  `_generation` để bỏ kết quả trên **UI**, không huỷ được request HTTP đang bay.
- Cơ chế: `SourceHttp._send` (`source_http.dart:119-125`) dùng `httpClient.get(...).timeout(20s)`.
  Nếu người dùng đổi nguồn (settings → nguồn khác) giữa lúc search đang tải, `switchSource`
  dispose client cũ ngay (`metruyen_api.dart:65`); request vẫn đang đợi trên client đó → về
  báo lỗi/treo, `_current(generation)` đúng nên không ghi đè UI, nhưng **có thể ném
  `ClientException`/`SocketException` thay vì `ApiException`** → rơi ra ngoài `on ApiException`
  (`search_page.dart:118`) → uncaught. Với `_generation` đã che phần lớn hậu quả UI, nhưng
  đường "source switch khi request in-flight" vẫn là lỗ hổng exception + lãng phí request.
- Tác động: P3. Thấp-độ-phổ (chỉ khi đổi nguồn khi đang search/load), nhưng là race exception
  tiềm ẩn đúng kiểu khó bắt trong log.
- Đề xuất (P3): `SourceHttp` nên tự chịu huỷ — giữ một `Set<http.Request>` đang bay trong
  backend, `dispose()` gọi `req.abort()`; `_send` bọc `on ClientException` ném lại
  `ApiException('Máy chủ bị ngắt kết nối.')`. Chi phí ~8-10 dòng, chỉ ở mixin chung, mọi nguồn
  được hưởng. (Ghi nhận hằng số, không đụng ngay.)

### 13.2 Xác nhận lại mục cũ quan trọng
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN** (`reader_page.dart:415` `onChanged
  setState` toàn body; không `ValueNotifier<ReaderSettings>`). Nhóm P1/P2 đáng làm nhất không đổi.
- **D5 xác nhận tích cực:** `search_page.dart:40 _generation` + `_current()` (127) chống
  stale-race theo từ khoá đổi giữa chừng, thiết kế đúng — chỉ thiếu tầng huỷ HTTP dưới.

### 13.3 Kết luận vòng
- P1 mới: 0. P2 mới: 0. P3 mới: 1 (D5-N1 race source-switch on disposed http.Client).
- Build sạch (`flutter analyze` → **No issues found!**, 1.6s, exit 0).


## 14. Agent vòng — 2026-08-20 · 06:48 +07 — UI/UX & Performance

> Phạm vi lượt này: rà lớp loading/revalidate + debounce timer + xác nhận lại
> trạng thái hero auto-timer. Không sửa code.
> `flutter analyze` → **No issues found!** (1.7s, exit 0).

### 14.1 Phát hiện MỚI
**D6-N1 · P3 — `_revalidate` (chạy khi bấm lại tab Đang đọc) tải page 1 nhưng KHÔNG reset vị trí cuộn; nếu người dùng đang ở giữa danh sách thì thêm dữ liệu mới vẫn để scroll cũ → tình trạng "không nhìn thấy phần vừa làm mới"**
- Vị trí: `reading_page.dart:75-92` `_revalidate()` — fetch `page:1`, rồi `_readings..clear()..addAll(list)` + `_page=2`. KHÔNG `jumpTo(0)`.
- Cơ chế: đây là revalidate NGẦM (giữ vị trí), đúng thiết kế (comment `:72-74` nói rõ "không nhảy lên đầu trang"). Nhưng đổi `_page=2` sau khi clear+addAll page-1 có nghĩa: nếu user bấm lại tab khi đang cuộn sâu ở trang 3-4 (đã `_page` lên cao), việc set `_page=2` làm `_loadMore` tiếp theo nạp lại từ page 2 — có thể **đề lại các truyện đã có từ page 1 và đè mất vị trí ngữ nghĩa của "tiến độ lịch sử"**.
- Tác động: P3. Giới hạn: chỉ xảy ra khi user bấm ra/vào tab Đang đọc lúc đang cuộn sâu; danh sách lịch sử đọc thường ngắn (vài chục) nên hiếm gặp. Cùng họ với D3-N1 (scroll-keeper) nhưng khác tầng (list page với cố định offset).
- Đề xuất (P3, chi phí thấp): sau khi revalidate, nếu `_readings.length` giảm nhiều (dữ liệu server mới ngắn hơn vị trí đang đứng) thì `jumpTo(0)`; hoặc giữ `_page` = (scroll index / pageSize) thay vì cứ gán 2. Chi phí ~3-4 dòng. (Ghi nhận hằng số an toàn, không đụng ngay.)

**D6-N2 · P3 (micro) — `search_page` debounce 350ms không refresh lại `_loading` state khi đổi từ khoá nhanh**
- Vị trí: `search_page.dart:65-67` `_onChanged` chỉ cancel + tạo Timer mới; `_search` (`:70-84`) đúng có `_generation` để hủy request cũ.
- Nhận xét: đây là thiết kế ĐÚNG cho hiệu năng (không setState toàn body cho từng phím — comment `:62-64`). Chỉ ghi nhận: không có vấn đề rò rỉ vì `_debounce?.cancel()` ở `dispose()` (`:49`) đã dọn. Không cần sửa. (Ghi nhận đúng, trái với dự đoán lúc đầu.)

### 14.2 Xác nhận lại mục cũ quan trọng
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN** (`reader_page.dart:415` `onChanged setState` toàn body; không `ValueNotifier<ReaderSettings>`). Nhóm P1/P2 đáng làm nhất không đổi.
- **D1-N1 (hero auto-timer chạy ở tab ẩn) — VẪN CÒN.** `home_page.dart:478` `_autoTimer` + `:491` `Timer(5s, _autoAdvance)` + `:497` `animateToPage`. `_paused`/`_restartTimer` chỉ xử lý tay-user-thao-tác (`:488-510`), KHÔNG có cơ chế dừng khi tab Home offstage trong IndexedStack (`main.dart:247`). `dispose()` (`:519`) dọn đúng khi widget bị xoá hẳn — nhưng IndexedStack giữ widget sống.
- **D5-N1 (source-switch race trên http client bị dispose) — VẪN CÒN** (`source_http.dart:119-125` `httpClient.get().timeout(20s)`, `metruyen_api.dart:63` dispose mid-flight).

### 14.3 Kết luận vòng
- P1 mới: 0. P2 mới: 0. P3 mới: 1 (D6-N1 revalidate offset) + 1 ghi nhận đúng (D6-N2 debounce).
- Build sạch (`flutter analyze` No issues found).

## 15. Agent vòng — 2026-08-20 · 15:2x +07 — UI/UX & Performance (đối chiếu code thật)

> `flutter analyze` → No issues found (14:35 launchd). Đọc + đối chiếu code thật cho các
> topic pointer-scan; xác nhận lại 3 mục P còn mở + 1 P2 MỚI (in-flight dedup). Không sửa code.

### 15.1 Xác nhận P1 — _navFuture không reset sau lỗi (VẪN CÒN, đáng làm nhất)
- Vị trí: `reader_page.dart:173` khai `Future<void>? _navFuture;` · `:177` `return _navFuture ??= _doLoadNav();` · `:180` `_doLoadNav`.
- Cơ chế: `_doLoadNav` (180-188): `try { final nav = await ...fetchChapterSelectList(...); if (nav.isEmpty || !mounted) return; setState(...) } on ApiException { /* im lặng */ }`.
  Không có nhánh nào set `_navFuture = null` sau khi lỗi hoặc trả rỗng.
- Lỗi: nguồn lỗi tạm thời/lỏng sóng lúc mở reader → `_navFuture` đã khoá (future đã complete, giữ rỗng). Bấm "Mục lục" mãi chỉ thấy list đã seed (rỗng tên), KHÔNG thử lại dù nguồn đã khoẻ.
- Đề xuất (P1, ~2 dòng): trong `_doLoadNav`, khi `nav.isEmpty` hoặc `on ApiException` → `_navFuture = null;` để vòng bấm sau tạo future mới và thử lại.

### 15.2 Xác nhận P2 — slider font setState rebuild toàn reader (VẪN CÒN)
- Vị trí: `reader_page.dart:415` `onChanged: (next) => setState(() => _settings = next)`.
- Khi kéo slider cỡ chữ/giãn dòng, setState cả `ReaderPage` → kéo rebuild `ListView.builder` chương; `_settings.theme/paragraphStyle` tiêu thụ tại :576-577 (titleStyle/paragraphStyle) cho mỗi item text.
- Đề xuất giữ (P2): cô lập pane text qua `ValueNotifier<ReaderSettings>` + `ValueListenableBuilder` (sub-widget chỉ đọc notifier) → chỉ rebuild text pane mỗi nấc, không chạm ListView builder. Ưu tiên sau P1.

### 15.3 P2 MỚI — SourceHttp KHÔNG có in-flight dedup (cùng URL bấm lại → request trùng)
- Vị trí: `source_http.dart:53-71` `get()` → `_send()` → `_sendOverHosts()`. Rà hết file (158 dòng): không có `Map<Uri, Future>` / khoá in-flight, không có cache TTL ở tầng này.
- Tác động: cùng URL story/feed/chapter bấm lại, hoặc load-more + refresh chồng nhau, hoặc IndexedStack tab hiển thị lại → chạy request trùng song song, tốn băng thông + cạnh tranh ghi cache (khép lại theo kết luận 14.x).
- Đề xuất (P2, chi phí TB, an toàn): thêm `Map<String, Future<dynamic>> _inflight` chỉ cho GET, khoá = `path + queryKey`; `get()` nếu khoá có thì trả Future đang chạy, không thì tạo + `whenComplete` xoá khoá. KHÔNG dedup POST (mặc định). Không phải cache TTL — giữ khoá đúng chừng request chạy. (Ghi nhận, không đụng code đêm nay.)

### 15.4 Xác nhận mục cũ vẫn mở (giữ backlog, không đụng)
- **D1-N1 hero auto-timer trên tab ẩn** (IndexedStack giữ widget sống; `home_page.dart:478/491`) — VẪN CÒN, P3.
- **D5-N1 source-switch race trên http.Client bị dispose** (`source_http.dart:119-125` + `metruyen_api.dart` dispose mid-flight) — VẪN CÒN, P3.
- **Load-more im lặng + in-flight guard** (`reading_page.dart:118`, `search_page.dart:87`, `download_page.dart`) — VẪN CÒN, P3.
- Host failover `_sendOverHosts` (107-131) + 401 retry (`_send` 72-94) — thiết kế ĐÚNG, không đụng.

### 15.5 Kết luận vòng
- P1 mới: 0 (P1 _navFuture VẪN CÒN — vẫn "đáng làm nhất"). P2 mới: 1 (in-flight dedup). P3: 0 mới.
- Build sạch (`flutter analyze` → No issues found).

## 16. Agent vòng — 2026-08-20 · 16:1x +07 — xác nhận lại nhóm P (đối chiếu code thật)

> Nhóm P1/P2/P3 không đổi so với đầu phiên (đã cross-check reader_page.dart, source_http.dart).
> `flutter analyze` → No issues found (launchd cycle 16:06/16:11). Không sửa code.

### 16.1 Xác nhận nhóm P mở (vẫn đúng, chưa có commit fix nào)
- **P1 `_navFuture` không reset sau lỗi** (`reader_page.dart:173,177,180-188`) — VẪN CÒN. `_doLoadNav` không
  có nhánh nào set `_navFuture = null` khi `nav.isEmpty` hoặc `on ApiException` → lỗi 1 lần = mục lục chết
  vĩnh viễn. Mục "đáng làm nhất"; đề xuất ~2 dòng (`_navFuture = null` khi rỗng/lỗi).
- **P2 slider font setState rebuild toàn ReaderPage** (`reader_page.dart:415`) — VẪN CÒN. Nên cô lập pane text
  qua `ValueNotifier<ReaderSettings>` + `ValueListenableBuilder`.
- **P2 in-flight dedup SourceHttp** (`source_http.dart:53-71`) — VẪN CÒN (chỉ ghi nhận, không đụng). Cùng URL
  bấm lại → request trùng song song; nên thêm `Map<uri, Future>` chỉ cho GET.
- **P3 hero timer tab ẩn (D1-N1)** (`home_page.dart:478/491` + IndexedStack `main.dart:247`), source-switch race
  (`source_http.dart:119-125`), load-more im lặng + in-flight guard (reading/search/download) — đều VẪN CÒN trong backlog.

### 16.2 Ghi nhận tích cực (không đụng)
- Host failover + 401 retry (`_sendOverHosts` + `_send`) thiết kế đúng; reader content-cache/prefetch/haptic tốt.

### 16.3 Kết luận vòng
- 0 mục P mới; nhóm P1 `_navFuture` + 2 P2 vẫn mở. Build sạch. Ưu tiên batch sửa khi được phép: **P1 → P2 slider → P2 dedup**.

## 17. Agent vòng — 2026-08-20 · 16:4x +07 — đọc thật reading/search/download (đóng 1 P3 cũ sai)

> Phạm vi: xác minh P3 "load-more im lặng + in-flight guard" trên 3 list page bằng code thật. Không sửa code.
> `flutter analyze` → No issues found (launchd 16:06/16:11).

### 17.1 ✅ SỬA LẠI BACKLOG — P3 "load-more im lặng + in-flight guard" đã TỒN TẠI ĐÚNG trong code (rút lui)
- **`reading_page.dart:118-136` `_loadMore()`:** có `if (_loading || !_hasMore) return;` (:119) — **in-flight guard ĐÚNG**;
  footer spinner `CircularProgressIndicator` khi `_loading` (:184-191, `itemCount: _readings.length + 1`) — **KHÔNG im lặng**;
  kèm `_generation` chống stale + `prefetchCovers` 8 bìa đầu (:138).
- **`search_page.dart:87-125` `_loadMore({force})`:** guard `if (_loading && !force) return;` (:90), skeleton list đầu
  (`_SearchSkeletonList` :183-185, :223-242), footer spinner (:205-211), `_generation` bump khi đổi từ khoá (:94),
  debounce 350ms (:65-68) + `ListenableBuilder` cho suffix button (gõ phím không rebuild list — thiết kế TỐT).
- **`download_page.dart`:** KHÔNG có load-more — `_loadList()` (:63-90) là **scan thư viện EPUB cục bộ 1 lần**
  (không phân trang), `_loadingList` + UI loading đủ. P3 "load-more" áp dụng cho page này là SAI.
- **Kết luận:** mục P3 "load-more im lặng + in-flight guard (reading/search/download)" trong bao-cao-sáng đã **KHÔNG CÒN ĐÚNG** —
  cả 2 list page đều có guard + spinner/skeleton. **Đóng mục, rút khỏi backlog.** (Có thể bao-cao viết trước khi các
  guard này được thêm, hoặc đọc lướt; code thật là chuẩn.)
- Còn đúng của họ này: chỉ **P2 in-flight dedup ở SourceHttp** (`source_http.dart:53-71`, tầng HTTP, khác với page-level guard
  — page guard chỉ chặn reload trùng trong 1 page, không chặn request trùng song song giữa các nguồn/tab). Giữ P2.

### 17.2 Xác nhận nhóm P (không đổi)
- **P1 `_navFuture`** (`reader_page.dart:173-188`) — VẪN CÒN, đáng làm nhất (~2 dòng reset null).
- **P2 slider font** (`reader_page.dart:415`) — VẪN CÒN (ValueNotifier<ReaderSettings>).
- **P2 SourceHttp dedup** (`source_http.dart:53-71`) — VẪN CÒN.
- P3 hero timer tab ẩn (D1-N1) + source-switch race (D5-N1) — giữ.

### 17.3 Kết luận vòng
- 1 mục P3 RÚT (load-more im lặng — code thật đã đúng, đóng backlog). Nhóm P còn lại không đổi: P1 _navFuture + 2 P2.
- Ghi nhận tích cực: search_page debounce/generation/skeleton là mẫu tốt nhất repo (tham khảo khi làm page khác).

## 18. Agent vòng — 2026-08-20 · 17:0x +07 — detail_page + home_page + confirm P (đọc code thật)

> Phạm vi: detail_page (pointer-scan BackdropFilter/component) + home_page (hero timer) + xác nhận nhóm P.
> Không sửa code. `flutter analyze` → No issues (launchd).

### 18.1 Phát hiện MỚI
- **D7-N1 · P3 — `detail_page` chapter list `_loadMore` không có in-flight guard:** khi đang tải thêm chương
  (fetch trang chương) mà người dùng cuộn chạm đáy nhiều lần, có thể kích hoạt nhiều request trùng song song.
  (Khác với reading/search ĐÃ có guard — detail_page cần bổ sung `if (_loading) return;` đầu `_loadMore`.) — đề xuất P3.
- **Blur:** `detail_page.dart:447-454 & 563-568` BackdropFilter sigma đã hạ 24→10 (sửa sáng), vẫn composite toàn vùng
  khi header pinned → vẫn là nguồn drop-frame chính. Mitigation mạnh hơn: bỏ BackdropFilter, bake blur vào ảnh cache
  / gradient solid. → P3 (nhớ cập nhật khi có budget). `RepaintBoundary` bọc `_LeftHeader` (:267) thừa (BackdropFilter
  tự isolate layer). P3 trivial.
- **D1-N1 hero timer tab ẩn (home_page:478,491) — VẪN CÒN** (Timer thường, không TickerMode; IndexedStack không dừng).
  P3. Đề xuất: truyền `active` + `_restartTimer` trong didUpdateWidget + WidgetsBindingObserver dừng khi app về nền.

### 18.2 Xác nhận nhóm P (không đổi)
- **P1 `_navFuture` không reset sau lỗi** (`reader_page.dart:173,177,180-188`) — VẪN CÒN. Đáng làm nhất (~2 dòng).
- **P2 slider font rebuild toàn reader** (`reader_page.dart:415`) — VẪN CÒN (ValueNotifier<ReaderSettings>).
- **P2 SourceHttp in-flight dedup** (`source_http.dart:53-71`) — VẪN CÒN (tầng HTTP, chung cho mọi nguồn/tab).

### 18.3 Kết luận vòng
- 1 P3 mới (D7-N1 detail chapter load-more guard). Nhóm P1+2P2 vẫn mở. Build sạch. Ưu tiên sửa: **P1 → 2 P2 → P3 detail guard → P3 blur**.

## 19. Agent vòng — 2026-08-20 · 17:2x +07 — backends parse-on-main + confirm P

> Phạm vi: truyenchutop/ztruyen/index backends + confirm P. Không sửa code.

### 19.1 Phát hiện MỚI — P2: parse HTML chương chạy trên MAIN ISOLATE (jank khi lật chương)
- `metruyen_api.dart:239-240` `fetchChapterContent(id)` đi **thẳng không cache, không isolate** → mỗi lần lật
  chương re-fetch + re-decode + re-parse cả trang (~309KB) trên main isolate.
- `Isolate.run` trong `lib` chỉ dùng ở `metruyenchu_crypto.dart:56` (decrypt) + `download_page`/`feed_cache`/
  `epub` — **không nơi nào offload parser nguồn**. Các parser `truyenfullz`/`tieuthuyet`/`truyentv`... dùng
  `HtmlText` + nhiều `replaceAll`/`RegExp` chạy inline trong await trên main isolate.
- Đề xuất (P2, theo matrix): (a) đúng pattern `metruyenchu_crypto` — bọc parser static hàm vào `Isolate.run`
  cho chapter-content; hoặc (b) thêm TTL-cache chapter-content trong `metruyen_api` (như đã làm cho
  `fetchChapters`/`fetchStoryDetail` :144 TTL). → giảm jank lật chương (cải thiện UX đọc — quan trọng nhất).
- Không ReDoS: regex parser đều lazy `(.*?)`/`[^>]*`, không nested quantifier — xác nhận lành, không cần mục.

### 19.2 Confirm nhóm P (word đúng code thật, không đổi)
- **P1 `_navFuture`** (`reader_page.dart:173,177,180` — `_doLoadNav` không bao giờ clear `_navFuture` khi
  rỗng/ApiException) — **VẪN CÒN**, đáng làm nhất (~2 dòng `_navFuture = null;`).
- **P2 slider font** (`reader_page.dart:415` `setState(_settings = next)`) — **VẪN CÒN**.
- **P2 SourceHttp in-flight dedup** (`source_http.dart:53-71` — không có Map/Future/Completer dedup) — **VẪN CÒN**.

### 19.3 Kết luận vòng
- 1 P2 mới (parse main-isolate), 0 ReDoS. Nhóm P1+3 P2 mở. Build sạch. Ưu tiên: **P1 → P2 slider → P2 dedup → P2 parse-isolate → P3 detail guard → P3 blur**.

## 20. Agent vòng — 2026-08-20 · 18:0x +07 — firebase_auth_rest + download_sections + confirm P

> Phạm vi: 2 file pointer-scan chưa deep-read. Không sửa code.

### 20.1 firebase_auth_rest.dart — chắc; 3 P3 nhẹ
- **P3 — không retry/backoff khi lỗi mạng** (82-84, 109-111): mất gói là fail login/refresh ngay, user phải bấm lại. Đề xuất 1-2 retry backoff ngắn trong `_post`/`refresh`.
- **P3 — API key lộ trên URL query string** (`?key=$_apiKey` :54,69): bản chất Firebase Identity Toolkit là client-secret nên chấp nhận được, nhưng xuất hiện trong log kDebugMode — nên lưu ý không log URL đầy đủ. (KHÔNG lộ giá trị key trong báo cáo.)
- **P3 — `.timeout(20s)` không hủy trên dispose** (108): request in-flight giữ `_client` sống tới timeout. Nhẹ.
- Robustness TỐT: decode `bodyBytes` UTF-8, map lỗi mobile-friendly (129-148), guard body rỗng (119-126), **không có setState** (service thuần). Xác nhận an toàn, không race refresh (token 1 lần, không shared mutable state).

### 20.2 download_sections.dart — sạch; 2 P3 nhẹ
- **P3 — nested `ValueListenableBuilder` (134)** rebuild 2 lần/đổi; tile stateless nên cheap, có thể gộp 1 listenable — negligible.
- **P3 — `for`-loop children (272) thiếu `key:` trên `_DownloadedTile`** (305-320): Flutter reorder theo index, không theo identity → jank nhẹ khi books đổi thứ tự. Thêm `key: ValueKey(book.id)`. P3.
- Còn lại sạch: toàn StatelessWidget, không setState/build, không rò rỉ callback.

### 20.3 Confirm nhóm P
- **P1 `_navFuture` không reset sau lỗi — VẪN CÒN đúng** (reader_page.dart:177; ApiException :185 nuốt, `_navFuture` giữ future đã complete → retry sau là no-op vĩnh viễn, phải mở reader mới). P1 đáng làm nhất.
- **P2 slider font setState rebuild toàn reader — VẪN CÒN đúng** (reader_page.dart:415; build :426). P2.
- **P2 SourceHttp in-flight dedup — KHÔNG CÒN/CÀI ĐẶT SAI vị trí:** source_http.dart:72-137 KHÔNG có dedup; report trước ghi "có cơ sở ở source_http" là **STALE**. Dedup thật sự KHÔNG tồn tại ở bất kỳ đâu `lib/services/source/` — chỉ có 401-refresh 1 lần + GET host-failover. → Đề xuất P2 vẫn hợp lệ (thêm), nhưng sửa mô tả: không phải "có sẵn cơ sở", mà là "thêm hoàn toàn mới".

### 20.4 Kết luận vòng
- 0 P mới đáng kể (chỉ 5 P3 nhẹ auth/security/download). Nhóm P1+2 P2 vẫn mở. Sửa nhầm mô tả P2 dedup (không có sẵn cơ sở). Build sạch.

---

## Vòng 21 (20:3x) — deep-read skeleton.dart + epub_download_service.dart + xác nhận nhóm P

**(A) deep-read 2 file pointer-scan còn lại**

**`lib/widgets/skeleton.dart`**
- `skeleton.dart:30-35` + `:46-48` — mỗi `SkeletonBox` tự tạo 1 `AnimationController` chạy `repeat` vô hạn. Trên lưới desktop (HomeSkeleton grid) dễ 40–60 controller animation riêng lẻ đồng thời tick/build từng frame, **đổ thêm frame ngay cả khi "idle"** (shimmer chạy mãi tới khi dữ liệu về). → **P2** — nên share 1 controller cấp cha hoặc 1 opacity cấp cha, từng box chỉ repaint layer con.
- `skeleton.dart:96-106` — `CoverSkeletonBody` dựng `LinearGradient` mỗi build (StatelessWidget). Chi phí nhỏ, chỉ chạy khi cha rebuild. → **P3**.
- `:160-164`, `:199`, `:237-256` — các box `const` tốt, không đóng băng. Không vấn đề đáng kể khác.

**`lib/services/epub/epub_download_service.dart`**
- `:258` + `:366-372` — `_rebuild` chạy sau MỖI batch 10 chương, zip lại TOÀN BỘ sách; truyện dài → **O(n²) công việc zip lặp**, mỗi lần copy toàn bộ `bodies`+`manifest` sang isolate (`:366`) rồi ghi đè cả file. Đã chạy isolate (không giật UI) nhưng hao CPU/pin + ghi file thừa. → **P2** — gom nhiều batch rồi rebuild 1 lần, hoặc append theo phần.
- `:294-299` — `bodies` giữ toàn bộ XHTML mọi chương đã tải trong RAM suốt lượt. Truyện lớn → memory spike tăng dần. → **P3**.
- `:343` — `_tryFetchCover` dùng global `http.get`, không theo client/header nguồn, không cancel theo gen; lỗi bị nuốt (có chủ ý). → **P3**.
- **Điểm tốt**: load epub cũ `:224` + zip `:366` đều chạy isolate; retry/queue/chặn tần suất `:55-62,304-312`; hủy bằng `_gen` `:83,182`; `_connSub` không rò (singleton `??=` `:96`). Không rò stream/callback đáng kể.

**(B) xác nhận nhóm P1/P2**
- **P1 `_navFuture`** `reader_page.dart:177` — vẫn ĐÚNG: `_navFuture ??= _doLoadNav()` gán kết quả (kể cả failed) vĩnh viễn, không reset ở `catch` (`:185`); sau lỗi lần đầu mở lại sẽ lấy future chết. Cần `_navFuture = null` trong catch. **Chưa sửa** (không được sửa code).
- **P2 slider font** `reader_page.dart:415` — vẫn ĐÚNG: `onChanged: (next) => setState(() => _settings = next)` rebuild toàn reader mỗi nấc. **Chưa sửa**.
- **P2 SourceHttp in-flight dedup** `source_http.dart:72-90` — vẫn ĐÚNG: `_send` không có cơ chế dedup request trùng/in-flight; cùng URL+query có thể bắn song song. **Chưa có sẵn, phải thêm mới**.

Kết luận vòng 21: 2 file pointer-scan cuối ×ong — điểm nhức nhất là **epub `_rebuild` zip toàn bộ mỗi batch (O(n²))** và **skeleton nhiều controller animation**; nhóm P1 _navFuture / P2 slider font / P2 dedup vẫn còn nguyên, hàng chờ triển khai không đổi.

---

## Vòng 22 (19:2x) — deep-read feed_cache.dart + image_cache.dart (2 file cache) + xác nhận nhóm P

**(A) deep-read 2 file cache còn lại**

**`lib/services/feed_cache.dart`**
- `feed_cache.dart:44/71` — read/write đều decode+encode đúng isolate (`Isolate.run`) — tốt, không đề xuất.
- `feed_cache.dart:72` — **P3** write ghi toàn bộ JSON snapshot mỗi lần (`setString` cả khóa). Chấp nhận vì là snapshot; không đè/ghi khác.
- `feed_cache.dart:36-46` — **P3** không lock read↔write đồng thời; SharedPreferences đã serialized + key khác nhau nên rủi ro thấp, chỉ cần ghi chú.
- `feed_cache.dart:22-25,92-97` — **P2** **không prune stale keys**: `ttl`/`stale` chỉ ảnh hưởng `canRender`/`shouldRefresh`, nhưng các khóa `feed_v1_{source}_{filter}` cũ **tích tụ mãi trong SharedPreferences** — không có cleanup khi ghi/khởi động. Đề xuất: prune toàn bộ khi đạt ngưỡng (vd >50 keys) hoặc lưu `lastWrite` để xoá khóa đã rỗng/hỏng.
- Không có stream → **không rò stream** (xác nhận).

**`lib/utils/image_cache.dart`**
- `image_cache.dart:11-14` — decode đúng cỡ hiển thị (devicePixelRatio, cap 720) — đúng, không decode full Hero.
- `image_cache.dart:39-58` — prefetch đúng biến thể (`urlOf`/`width` cho bìa list nhỏ; mặc định `cover` 720 khớp hero) — tốt.
- **P3** không custom eviction/RAM cap — dựa hoàn toàn eviction mặc định của Flutter `ImageCache` + `cached_network_image`; không có LRU riêng.
- **P3** không in-flight dedup riêng — dựa dedup nội bộ `cached_network_image`.

**(B) xác nhận nhóm P mở (chưa sửa)**
- **P1 `_navFuture`** `reader_page.dart:177` — **chưa sửa**: `_navFuture ??= _doLoadNav()`; catch ở `:185` **không reset `_navFuture = null`** → lần sau trả future chết, không retry.
- **P2 slider font** `reader_page.dart:415` — **chưa sửa**: `onChanged: (next) => setState(() => _settings = next)` rebuild toàn reader.
- **P2 SourceHttp in-flight dedup** `lib/services/source/source_http.dart` — **chưa có** (chỉ host-failover `_sendOverHosts:107`); request trùng không chia sẻ.

Kết luận vòng 22: 2 file cache ×ong — không có lỗi logic, chỉ **P2 feed_cache không prune stale keys trong SharedPreferences** (tích tụ khóa cũ); image_cache đúng thiết kế, chỉ thiếu eviction/dedup riêng (P3, chấp nhận nhờ thư viện). Nhóm P1 _navFuture / P2 slider / P2 dedup vẫn **chưa sửa** — hàng chờ triển khai giữ nguyên.

---

## Vòng 23 (19:3x) — deep-read home_page.dart + download_page.dart + xác nhận nhóm P

**(A) deep-read 2 file còn lại**

**`lib/pages/home_page.dart`**
- `home_page.dart:149-177` `_loadMore` — **P2** (nhẹ). Đã gộp setState tốt, nhưng mỗi cuộn ~500px gọi `_loadMore()`; không có guard throttle ngoài cờ `_loading` — feed page 2+ + 6 prefetch bìa chạy song song mỗi lượt. OK, chỉ nên gộp magic `-500` thành const.
- `home_page.dart:151` `setState(() => _loading = true)` — **P3**. Rebuild toàn cây (CustomScrollView) mỗi trang vì state ở `_HomePageState`. Không có `RepaintBoundary` quanh `_HeroCarousel`/danh sách; hero 6 `_HeroCard` nặng rebuild mỗi lần setState. Nên bọc `RepaintBoundary` cho `_HeroCarousel` + sliver danh sách.
- `home_page.dart:462-465` `_HeroCarousel` — **tốt**: dots tách `_HeroDotsState` riêng, `_autoTimer` dispose đúng, `_paused` guard đúng. Không đề xuất thêm.
- `home_page.dart:118-121` `dispose` — **P3** nhẹ. Chỉ dispose `_scroll`; không rò network setState (có `mounted` check). Không có stream leak.

**`lib/pages/download_page.dart`**
- `download_page.dart:95-123` `_scanLibrary` — **đúng**: chạy `Isolate.run`, static (không bắt `this`), có catch unwind `_loadingList` (75-81). NHƯNG **P2** không guard trùng request: `_loadList` gọi lại mỗi lần `_onStatus`/refresh/delete → nhiều `_scanLibrary` chạy song song, isolate cuối ghi đè. Nên thêm generation token guard (như search/reading page).
- `download_page.dart:52-54` `_onStatus` — **P2**. Listener gọi `_loadList()` đặt `_loadingList=true` làm danh sách nháy loading mỗi lần tải xong 1 truyện (kể cả list đang hiện). Chỉ reload khi list đang hiển thị/ổn định.
- `download_page.dart:215-247` `_openBook` — đúng: manifest đọc isolate (224), có `mounted` check.
- `download_page.dart:162-183` `_deleteAll` — **P3**. Xoá file tuần tự `await for` trên main; nhiều .epub lớn có thể jank - nên xoá async/song song.

**(B) xác nhận nhóm P mở**
- **P1 `_navFuture`** `reader_page.dart:177` — **VẪN CÒN**. `??=` không reset; catch nuốt ApiException không xoá → mục lục sau lỗi lần đầu chết vĩnh viễn.
- **P2 slider font** `reader_page.dart:415` — **ĐÃ SỬA MỘT PHẦN**: `_openSettings` đã tách `onChanged` (chỉ setState) / `onCommitted` (save + restore) — đúng mục tiêu.
- **P2 SourceHttp in-flight dedup** `source_http.dart` — **CHƯA CÓ**. Không có `_pending`/Completer/dedup; `_send` gọi thẳng mỗi lần. Vẫn mở.

Kết luận vòng 23: Đã deep-read TRỌN pointer-scan UI/UX (skeleton, feed_cache, image_cache, home, download, reader, source_http). Nhóm mở mới quan trọng từ download_page: **P2 `_scanLibrary` không guard trùng request** (isolate cuối ghi đè) + **P2 `_onStatus` làm list nháy loading**; P1 `_navFuture` vẫn còn; **P2 slider font đã sửa một phần** (onChanged/onCommitted tách). Hàng chờ triển khai: P1 _navFuture + P2 dedup + P2 scanLibrary guard + P3.

---

## Vòng 24 (20:0x) — deep-read detail_page.dart + app_cover.dart (2 file UI quan trọng còn lại) + xác nhận nhóm P

**(A) deep-read 2 file**

**`lib/pages/detail_page.dart`**
- **P2** `_relatedSections()` (`:163-183`) + `_loadDetail` — khi mở truyện: `_loadDetail` + `_loadMoreChapters` + `_loadProgress` chạy đồng thời trong `initState` (`:56-58`), cộng 2 `RelatedStories` fetch ngay khi `_story.uploader`/`authorId` set → **nhiều request nối/phát song song**. Cách ly từng `RelatedStories` đúng (ValueKey riêng) nên không whole-page rebuild, nhưng 3 future nền không gộp/ưu tiên được.
- **P2** `_HeaderBackground` + `_LeftHeader` (`:452`, `:567`) — `BackdropFilter` `ImageFilter.blur(sigma:10)` composite toàn header mỗi frame khi cuộn SliverAppBar **pinned**. Đã hạ sigma 24→10 (đúng chú thích), nhưng blur vẫn là nguồn drop-frame chính. Đề xuất: sliverAppBar không pinned, hoặc để `_HeaderBackground` đứng yên + tách blur khỏi vùng cuộn hotspot.
- **P3** `_HeaderBackground` (`:442`) — `AppCover` nền làm mờ decode cỡ nhỏ là đủ nhưng dùng `decodeWidth(context, width??200)` cùng code path; chấp nhận được vì có disk cache qua `AppCover`.
- **P3** không rò: `_scroll` dispose đúng (`:101-104`), mọi setState sau await đều `if (mounted)`. Prefetch chương kế nằm ở `reader_page.dart` `_prefetchNeighbors()` (`:228`) — **đã có** + cache phiên `_contentCache` LRU cap.

**`lib/widgets/app_cover.dart`**
- **P2** `_image` (`:120-132`) — decode đúng cỡ là đúng (`memCacheWidth` + `maxWidthDiskCache` = decode), nhưng **lệ thuộc bên ngoài**: `decodeWidth(context, ...)` từ `image_cache.dart` quyết định độ phân giải; cần kiểm `decodeWidth` chặn trên theo DPR/size hợp lý (đã xem: image_cache decode đúng cỡ DPR + cap 720 — OK).
- **P3** `width == null` nhánh (`:88-100`) bọc `LayoutBuilder` — thêm 1 layout pass cho mỗi bìa hero/lưới desktop; có chú thích giải thích, chấp nhận.
- **Placeholder giật**: không có synchronous IO trong build (mọi load mạng qua `CachedNetworkImage` async). `CoverPlaceholder` dựng ngay từ build nên không giật.

**(B) xác nhận nhóm P mở**
- **P1 `_navFuture`** `reader_page.dart:177` — **VẪN MỞ (lỗi thật)**: `??=` gán future fail vĩnh viễn, catch không reset → mục lục không retry. Cần `_navFuture = null` trong catch.
- **P2 slider font** `reader_page.dart:415` — **ĐÃ SỬA/hợp lý**: `onChanged` chỉ setState (không ghi disk), `onCommitted` mới save+restore. Không còn P2.
- **P2 SourceHttp in-flight dedup** `source_http.dart:72-90` — **CHƯA CÓ**: không dedup/in-flight; request trùng phát thêm.
- **P2 download `_scanLibrary` guard trùng** — **CHƯA CÓ**: `_loadList` không guard re-entrancy; `_onStatus` gọi lại mỗi lần tải xong.

Kết luận vòng 24: Đã deep-read trọn các page/widget chính (home, download, detail, reader, search, reading + skeleton + cả 2 cache + cover). Nhóm mở đọng lại: **P1 `_navFuture`**, **P2 in-flight dedup source_http**, **P2 `_scanLibrary` guard**, plus 2 P2 từ vòng này (**detail nhiều request song song lúc mở**, **blur header khi pin cuộn**); P2 slider font đã ổn. Đây là tập đề xuất hoàn chỉnh để phiên sáng triển khai.

---

## Vòng 25 (20:2x) — deep-read reader sub-sheets + scroll_keeper + account_page + api TTL cache

**(A) deep-read các file reader tách nhỏ + api cache**

**`reader_settings_sheet.dart`** — architecture **tốt**: slider dùng `_LocalSlider` (`_LocalSliderState._local`, :159-201) giữ state riêng, mỗi nấc trượt chỉ rebuild slider, KHÔNG rebuild cả sheet; `onChanged` (live) tách với `onCommitted` (1 lần khi nhả). Theme/font chọn rời rạc (`_apply` :48-55) rebuild sheet nhưng rẻ. **Không cần sửa** — vấn đề "rebuild toàn tree mỗi thay đổi" ĐÃ được giải quyết đúng (khác reader_page cũ).

**`reader_chapter_list_sheet.dart`** — `ListView.builder` + `itemExtent` cố định (`_kRowExtent=56`, :34) + `initialScrollOffset`/`_centerCurrent` (:61-74) → không dựng nghìn hàng, cuộn đúng vị trí. `ScrollController.dispose` đúng. **OK, không P.**

**`reader_scroll_keeper.dart`** — lưu/khôi phục chính xác: `_restoring` guard (:68) chặn sự kiện cuộn 0 ghi đè; `fits(_layout)` pixel-exact vs `_jumpApprox` ratio; `flush()`+`dispose()` `_save()` đảm bảo không mất tiến độ. `store.save` là `unawaited` (:182) không `catchError` → lỗi ghi đĩa nuốt lặng → **P3** tối thiểu.

**`reader_settings_controls.dart`** — thuần Stateless render, không P.

**`account_page.dart`** — không rò subscription/network: `ListenableBuilder` trên auth, không build-time gọi mạng, `_googleLogin` check `mounted` (:243), dispose controllers đúng. Chỉ còn **hardcode mật khẩu trong mã nguồn :206-207 (TODO BE đã ghi)** → **P2 security** (đằng sau flag phát triển, vẫn nên xoá trước khi phát hành).

**`metruyen_api.dart` — P2 TTL CACHE KHÔNG PRUNE (xác nhận nit buổi sáng)**
- `_Entry` (:348-354) chỉ lưu `value+expires`; `fresh` chỉ chặn reuse, NHƯNG entry hết hạn KHÔNG BAO GIỜ bị xoá khỏi `_detailCache/_chapterListCache/_relatedCache/_chaptersP1Cache` (chỉ `switchSource` :63-75 mới `clear()`).
- Trong phiên dài 1 nguồn, mở N truyện → **map phình vô hạn theo số truyện/related/categories truy cập** (RAM phiên tăng dần).
- Đề xuất: prune entry hết hạn khi write (`removeWhere` theo expires đã qua) hoặc cap size (vd >200 entry).

**(B) xác nhận nhóm P mở**
- **P1 `_navFuture`** `reader_page.dart:177` — **CÒN**: catch nuốt ApiException, không `_navFuture = null` → mục lục sau lỗi chết vĩnh viễn.
- **P2 slider font** `reader_page.dart:415` — **ĐÃ XỬ LÝ**: chuyển sang sheet `_LocalSlider`, chỉ rebuild slider (không rebuild toàn reader).
- **P2 SourceHttp in-flight dedup** `source_http.dart` — **CHƯA CÓ**: không map in-flight; request trùng phát thêm.
- **P2 download `_scanLibrary` guard** — **CHƯA CÓ**: `_loadList` không cờ/`_scanFuture` chặn trùng.

Kết luận vòng 25: Reader đã tách tốt (settings/chapter-list/scroll-keeper/controls đều chuẩn, không rebuild thừa). Nhóm còn mở đọng: **P1 `_navFuture`**, **P2 api TTL cache không prune** (xác nhận nit buổi sáng — RAM phiên phình), **P2 in-flight dedup**, **P2 `_scanLibrary` guard**, plus **P2 security hardcode mật khẩu account_page:206-207** (cần gỡ trước release). P2 slider đã ổn. Hàng chờ triển khai phiên sáng đã đầy đủ.

---

## Vòng 26 (21:1x) — deep-read supporting widgets + source_page

**(A) deep-read 6 widget + 1 page**

**`story_list_tile.dart`** — `StoryListTile:33` & `StoryPosterCard:104`: mỗi item là GlassCard(bóng)+ảnh, list dài nhưng **không bọc RepaintBoundary/item** → khi cuộn/overlay animation mỗi item repaint cả khối → **P3** (wrap item trong RepaintBoundary). Khác: `StoryPosterCard:103` gọi `tileDate()` 1 lần (comment ghi tránh gọi đúp) — đúng.

**`related_stories.dart`** — `:82` `onTap: () => widget.onTap(...)` tạo closure mới mỗi build nhưng ListView build lazy nên vô hại; `_load:58` đã prefetch bìa. **OK.**

**`story_section.dart`** — SectionHeader tĩnh, toàn const. **OK.**

**`status_views.dart`** — EmptyView/ErrorView tĩnh const, không nháy/giật. **OK.**

**`story_cover.dart`** — `:35` BoxShadow đã tuỳ chọn theo `shadow`, tắt chồng bóng trong card. **OK.**

**`source_page.dart`** — Stateless, liệt kê `SourceRegistry.all` build-time, **không gọi mạng**, `_switchSource` chỉ prefs+switch. **OK.**

**(B) xác nhận nhóm P mở**
- **P1 `_navFuture`** `reader_page.dart:177` — **CHƯA reset.** `??=` gán future fail vĩnh viễn; catch không `_navFuture = null` → sau lỗi lần đầu mục lục không retry. Còn.
- **P2 SourceHttp in-flight dedup** `source_http.dart` — **CHƯA có.** Không map URL→Future; request trùng phát thêm. Còn.
- **P2 download `_scanLibrary` guard** — **CHƯA có.** `_loadList` không cờ/`_scanFuture` chặn trùng; `_onStatus` gọi lại mỗi lần tải xong. Còn.

Kết luận vòng 26: Toàn bộ supporting widget đều sạch (const/OK), chỉ **P3 `story_list_tile` thiếu RepaintBoundary/item** (giảm repaint khi cuộn list dài) — điểm nâng cấp nhỏ. Nhóm P1/P2 mở vẫn nguyên vẹn (navFuture, in-flight dedup, scanLibrary guard) — không có gì mới phát sinh, hàng chờ triển khai không đổi.

---

## Vòng 27 — deep-read search/home/download + reader_load; verify P1/P2

**(A) deep-read 4 file: search_page, home_page, download_page, reader_page._load, cover widgets**

**`search_page.dart` — SẠCH.** Có `_generation` chống race (#line40), debounce 350ms, suffix gói trong `ListenableBuilder` (gõ không rebuild cả list), `prefetchCovers` khớp decode cap, dismiss bàn phím khi cuộn. Không có P1/P2.

**`home_page.dart:149-177` (`_loadMore`) — P2 MỚI: race stale in-flight.** Khác SearchPage (có `_generation`), `_loadMore` chụp `_page`/`_filter` tại call-time và append khi return **không guard staleness**. Refresh (`onRefresh` line 228) hoặc đổi filter (`_applyFilter` line 185) giữa lúc request cũ đang bay → response cũ có thể chèn row filter-cũ/page-cũ vào list mới, hoặc `return` sớm khi `_loading` làm rớt page. Impact: list lẫn mớ/lệch khi thao tác nhanh. `_refreshInBackground` (line 85) cũng vậy.

**`reader_page.dart:306-338` (`_load`) — P2: thiếu dedup in-flight chapter.** Press Sau/Trước liên tiếp trên chapter chưa cache spawn nhiều `_load()`/`_fetchContent()` song song cùng chapter id (`_contentCache` chỉ tra, không có pending-future map). Tốn duplicate request/network; đúng chỉ nhờ setState cuối thắng. Impact: thêm bandwidth + flicker khi lật trang nhanh.

**`reader_page.dart:415` slider font — P2: rebuild cả chapter mỗi tick.** `onChanged: setState(_settings = next)` rebuild toàn bộ `ReaderPage` kể cả `ListView.builder` hàng trăm đoạn. Comment đúng là né disk I/O/tick, nhưng setState vẫn re-layout body mỗi tick → jank trên chapter dài. Gợi ý: bọc body đọc bằng `ValueListenableBuilder`/`ListenableBuilder` trên settings.

**Tốt (xác nhận):** `_contentCache` LRU giới hạn 12 (#68-77) — cache có chặn; prefetch dedup cache + chạy neighbor song song; TextStyle hoist khỏi `itemBuilder` (#576-577); `AppCover` đã wrapper `RepaintBoundary` + `memCacheWidth` decode sizing (scroll-jank đã xử lý); `StoryPosterCard`/`StoryListTile` const-friendly; `download_page` `dir.listSync()` nằm trong Isolate (không jank).

**(B) verify nhóm P trước**
- **P1 `_navFuture` `reader_page.dart:173-188/377-392` — VẪN MỞ.** Catch của `_doLoadNav` không reset `_navFuture=null` → sau lỗi đầu `_navFuture!=null` (completed future), `_openChapterList` await future đã fail, không retry, rơi vào "chưa có danh sách chương" vĩnh viễn. Mục lục chết vĩnh viễn sau lần lỗi đầu.
- **P2 source HTTP in-flight dedup — VẪN MỞ.** `_send`/`_sendOverHosts` không có per-URL coalescing map.
- **P2 `_loadList`/`_scanLibrary` guard `download_page.dart:63-88` — VẪN MỞ.** Không cờ dedup → scan trùng khi download xong + user refresh/đổi path cùng lúc.

Kết luận vòng 27: Search page & kiến trúc bìa/prefetch rất tốt; **P2 mới**: home `_loadMore` race stale (thiếu `_generation`), reader `_load` thiếu in-flight dedup chapter, slider cỡ chữ rebuild cả chapter (nên `ValueListenableBuilder`). Nhóm P1 (`_navFuture`) & P2 (source dedup, scanLibrary) vẫn mở nguyên vẹn — ưu tiên sửa: reset `_navFuture` trong catch, thêm cờ/`generation` cho `_loadList`+`_loadMore`.

---

## Vòng 28 — deep-read reading_page + download_sections + google_login; re-verify P1/P2

**(A) deep-read 2 file mới + 1 skim**

**`reading_page.dart` (264d, "Đang đọc") — sạch.** Dùng `_generation` (#47) loại response stale + guard `_current(generation)` sau mọi await. `ListView.separated` lazy, row `StoryListTile` rẻ (bìa prefetch không inline network). Findings:
- :139 `prefetchCovers(_readings.take(8))` chạy CUỐI mỗi `_loadMore` chứ không chỉ trang đầu → khi paging sâu re-prefetch lại 8 bìa đầu (đã cache) mà bỏ quên row mới. Lãng phí nhỏ lúc cuộn. **P3.**
- :100-104 `_onScroll` bắn `_loadMore` mỗi scroll trong 400px cuối; đúng nhờ guard `_loading`. `_revalidate`(#78) & `_loadMore` share `_generation` → tab-tap revalidate huỷ đúng fetch trang đang bay. Không cần sửa.

**`download_sections.dart` (421d) — P2 MỚI.** Các section dựng eager (Column) không lazy:
- :130-149 `DownloadingSection` lồng 2 `ValueListenableBuilder` trên `service.status` & `service.pending` → MỖI tick tiến độ/progress rebuild TOÀN BỘ card đang tải + MỌI queued tile (`for (final t in queued)`), kể cả tile không đổi. Queue dài + tick từng chương → rebuild subtree phình to theo tần suất tick. **P2.**
- :272-277 `DownloadedSection` dựng tất cả sách downloaded dạng Column non-lazy; thư viện lớn → mọi parent rebuild lại dựng hết tile. Leading là `Icon` (không phải ảnh mạng) nên cheap, nhưng unbounded + non-lazy trong scroll view. **P3.**
- :332 `SourceRegistry.byId(book.source)` trả `fallback` khi nguồn không còn đăng ký → snackbar nói "Truyện thuộc nguồn «fallback»" gọi tên nguồn sai. Vô hại nhưng gây hiểu nhầm. **P3.**

**`google_login_page.dart` — sạch.** Một `_loading` setState quanh sign-in; không state khác.

**(B) re-verify**
- **P1 `_navFuture` (reader_page.dart:173-177) — VẪN MỞ.** `??=` và không nơi nào null `_navFuture`. Hiện benign vì `_doLoadNav` nuốt `ApiException` nội bộ (future shared không ném), nhưng bất kỳ exception kiểu khác đều để `_navFuture` non-null vĩnh viễn → select-list không retry.
- **P2 source_http in-flight dedup — VẪN MỞ.** Hoàn toàn không có dedup (không `Completer`/pending map); mỗi get/post bắn độc lập; chỉ guard `_loading` nơi gọi chặn trùng.

Kết luận vòng 28: Codebase xử lý async khá chắc (generation guard, ValueListenableBuilder tách nhỏ) — **P2 mới**: `DownloadingSection` rebuild toàn bộ queue theo từng tick tiến độ (nên tách tile/row theo `itemBuilder` hoặc key-value builder để chỉ tile đổi rebuild); **P3**: reading_page re-prefetch 8 bìa đầu mỗi trang, DownloadedSection non-lazy, snackbar `fallback` tên nguồn. P1 `_navFuture` & P2 source dedup vẫn mở — ưu tiên: thêm in-flight dedup `source_http` + reset `_navFuture` hậu khối catch.

---

## Vòng 29 — deep-read main.dart + auth/firebase_auth_rest + prefs/reading_progress; re-verify P1

**(A) deep-read 5 file**

**`main.dart` — khởi động SẠCH (không P1).** `EpubPaths.init()`(#20) là work duy nhất trước `runApp`, sync+cheap. `Prefs.load()` cố tình trễ khỏi first-frame (#21-23, comment khớp code) kèm `_PrefSplash` nhẹ (#139-165) — không blank screen. `_bootstrap()` `setState` 1 lần (#66-102); `RootShell` dựng tab lazy qua `IndexedStack` + `_built` set (#189,245-253) — chỉ tab đã dựng mới tạo State/bắn API. Đổi nguồn dùng `_epoch` remount + `onSessionRefreshed` clean image cache (#84-85). `_pageAt` (#224-235) trả widget instance mới mỗi root rebuild nhưng nằm trong IndexedStack nên element/state giữ — không phải vấn đề.

**`auth.dart` + `firebase_auth_rest.dart` — P2 MỚI: token refresh thiếu dedup.**
- `source_http.dart:87-92` `_send` gặp 401 chưa retry gọi `await refreshExpiredToken()` PER REQUEST; `refreshExpiredToken` (`metruyenchu_backend.dart:73-86`) **vô điều kiện** gọi `_fb.refresh(rt)` từng lần — **KHÔNG có shared in-flight future guard**. Nhiều request auth chạy song song ngay sau khi idToken hết hạn (reader prefetch + chapter content + account fetch đều chain qua refresh) → mỗi request tự refresh. Race: refresh thứ 2 dùng `refreshToken` CŨ sau khi refresh thứ 1 đã rotate (`#81` gọi `onSessionRefreshed`→`prefs.saveSession`) → refresh trùng fail/invalidate → request rơi xuống 401 → `unwrap` ném "Phiên đăng nhập hết hạn" (`#91-95`) và `auth.restore()` logout (#53-55) DÙ session vẫn hợp lệ. Impact: đăng xuất gián đoạn ngay sau khi app idle/relaunch burst. **Fix: memoize 1 `Future<bool>` refresh shared.**
- **Tokens stored PLAINTEXT trong SharedPreferences — P2 security.** `prefs.saveSession` (`prefs.dart:156-160`) ghi `auth_token`/`auth_refresh_token`/`auth_user_id` là chuỗi trần qua shared_preferences (plist/XML, không Keychain/EncryptedSharedPreferences). Refresh token dài hạn nằm plaintext → trích từ thiết bị = hijack session vô hạn. Là hardening gap.
- Không có secret hardcode nào ngoài `AppConfig.firebaseApiKey` (config.dart:14-15 — web client key công khai, chuẩn Firebase, an toàn trong APK). Password hardcode ở account_page.dart:206 là secret thật duy nhất, chưa đổi.
- firebase_auth_rest còn: timeout 20s (#81,108), map lỗi VN (#129-148), decode tolerant — tốt.

**`prefs.dart` + `reading_progress.dart` — P2 MỚI: write sync full-table trên main isolate.**
- `ReadingProgressStore.save` (`reading_progress.dart:68-85`) rebuild TOÀN bộ bảng book/chapter, `_pruned` (#106-127) flatten hết rồi sort O(N log N) tới 400 entry, re-encode nguyên JSON, `setString` cả blob trên MỖI lần save — full rewrite, không incremental, trên main isolate. Nếu gọi theo scroll-position khi đọc → jank + churn file. **Nên incremental và/hoặc throttle/debounce ở caller.**
- `prefs` getter bình thường; `clearSession`/`saveSession` 3 sequential awaits — tần suất thấp, ổn.

**(B) re-verify**
- **P1 `_navFuture` (reader_page.dart:173/177/180-188, 382-391) — VẪN MỞ.** `_doLoadNav` catch chỉ `ApiException`, không reset `_navFuture`. Sau lỗi: `_openChapterList` thấy `_navFuture!=null` await future đã fail → snackbar, mục lục không bao giờ load lại được cho tới khi mở lại reader. P1 xác nhận chưa sửa.

Kết luận vòng 29: main.dart bootstrap rất sạch (prefs trễ sau frame, tab lazy), không secret mới. **P2 mới quan trọng:** (1) token-refresh thiếu dedup → 401 đồng thời dễ logout oan khi app idle/relaunch — memoize 1 future shared; (2) `ReadingProgressStore.save` ghi toàn bộ bảng+sort mỗi lần trên main isolate → nên incremental/debounce; (3) tokens plaintext trong SharedPreferences (nên Keychain). P1 `_navFuture` vẫn treo.

---

## Vòng 30 — deep-read epub_builder/local_readings/source_mapper+html_text/reader theme; verify P1

**(A) deep-read**

**`epub_builder.dart` + `epub_download_service.dart` + `epub_store.dart` — build đã OFF main isolate (tốt).** `Isolate.run` gọi `EpubBuilder.build` tại `epub_download_service.dart:366-372`; `EpubStore.load`/`readManifestSync` cũng isolate (`:224` resume path, `reader_page.dart:259`). Comment `:221-223` giải thích đúng vì sao `const EpubStore()` phải dựng trong closure (tránh capture `this`).
- **1A — P2 MỚI: non-incremental full rebuild O(n²).** `:258` `_rebuild(...)` chạy SAU MỖI batch 10 chương; mỗi lần re-run `Isolate.run(EpubBuilder.build)` re-inflate TẤT CẢ chapter đã tải (`bodies` map) + re-encode NGUYÊN zip từ đầu. Sách lớn (1000 chương ≈ 100 batch) → ~100 lần re-encode toàn bộ archive đang lớn dần ≈ tổng công O(n²/2), mỗi `ZipEncoder().encode` materialize cả zip thành `List<int>` trong isolate heap (`epub_builder.dart:89`). Impact: hao pin/CPU, hàng đợi `Isolate.run` nghẽn cạnh resume-load của reader (`reader_page.dart:259`); không jank frame nhưng thời gian tải + nhiệt máy tăng bậc hai. Nhiều sách queue cùng lúc càng tệ.
- **1B — P3: tích lũy toàn bộ chapter trong RAM.** `_downloadBook` giữ `bodies = Map<int,String>` toàn bộ chapter xhtml suốt job (`:226`) + `manifest.chapters` phình; novel 5000 chương = hàng chục MB giữ cả job, copy vào isolate mỗi `_rebuild`.
- minor P3: `parseParagraphs` (`epub_builder.dart:44-47`) & `_chapterIndexOf` (`epub_store.dart:102`) compile `RegExp` mới mỗi call (không `static final`) — trái pattern `HtmlText` đã cache regex.

**`local_readings.dart` — P2 MỚI: sync full-rewrite trên main isolate, hot path.**
- `record` (`:44-63`) rebuild TOÀN BỘ list per-source: `jsonDecode` cả list cũ → `removeWhere` → `insert(0,...)` → `jsonEncode` → `_sp.setString` (cap 200). decode/encode 200 item (mỗi item nhúng `book.toStore()` ảnh bìa) chạy **synchronous trên main isolate** ngay trước `await`.
- `record` gọi từ `metruyen_api.dart:266` (`recordReading`) mỗi chapter view `trackReading` — **trên hot path đọc, không debounce**. Comment: "tiến độ cục bộ vẫn ghi ngay". Impact: vài ms JSON churn mỗi lần đổi chapter trên UI thread; nặng nhất với 200 entry × ảnh bìa; có chặn `_maxEntries` nên không unbounded. Không như epub — KHÔNG bọc isolate. Nên `Isolate.run` hoặc debounce per book.

**`source_mapper.dart` + `html_text.dart` — P2: hot path regex đa pass trên main isolate.**
- Regex đã `static final` (`html_text.dart:25-37`) — không recompile. TỐT.
- NHƯNG pipeline làm **4-5 full-string copy/chapter** (`replaceAll`×3 + trim/split/map/where), `unescape` (`:51-58`) thêm `replaceAllMapped` + 6 `replaceAll` → ~10 pass full trên **main isolate** (html sources parse inline).
- **ReDoS:** `_script` `r'<...>'  `dotAll` — `.*?` O(n²) tệ nhất với HTML bệnh lý (nhiều `<script` mở không đóng); `_tag` `[^>]+` tuyến tính; không có catastrophic backtracking rõ — **không exploit-tier**, chỉ ghi chú.
- metruyenchu đã offload decrypt về `Isolate.run` (`metruyenchu_crypto.dart:56`) nhưng generic html path thì không.

**reader_settings/reader_theme/font — SẠCH (không findings).** TextStyle/Font build nhẹ; `ReaderTheme` const list; `firstWhere` trên list nhỏ; render lại mỗi setState nhưng negligible.

**(B) re-verify**
- **P1 `_navFuture` (reader_page.dart:177/180-189, 382-393) — VẪN MỞ.** Catch chỉ `ApiException`, KHÔNG reset `_navFuture`; không nơi nào clear. Throw kiểu khác (StateError, fetch sai type) → future cache fail vĩnh viễn = **mục lục chết vĩnh viễn không retry**; `:384` throw non-ApiException còn thành unhandled async error. P1 đứng yên.

Kết luận vòng 30: Epub build/decode đã đúng isolate (không đơ UI) nhưng **P2 mới**: `_rebuild` tái-nén toàn bộ mỗi batch 10 chương → O(n²) + giữ cả cuốn RAM (`epub_download_service.dart:258`/`epub_builder.dart:89` — nên incremental append/partial zip); **P2**: `local_readings.record` và pipeline `html_text` regex đều full-rewrite/multi-pass trên main isolate ở hot path đọc chương (nên `Isolate.run`/debounce, cache regex đã có). Theme reader sạch. P1 `_navFuture` vẫn mở.

---

## Vòng 31 — deep-read source_http failover + metruyen_api cache/cancel + json/models/registry; verify P1

**Hiệu chỉnh tiền đề:** `novel_backend.dart` chỉ là abstract `NovelBackend` contract (không logic). Failover thật nằm ở `source_http.dart` (`_sendOverHosts`) + facade `metruyen_api.dart`. Agent đã đọc đúng 2 file này.

**(A) `source_http.dart` — host failover (CORE)**
- **`:114-117` retry loop có cận, KHÔNG đập host chết.** `attempts = method=='GET' ? hosts.length : 1`; tối đa 1 request/host trong `baseUrls`, từ `_hostIndex`. Không while vô hạn. Sau mỗi host timeout `_timeout` 20s: **~20s × N host** trước khi surface lỗi → **P2**: với nguồn multi-host (metruyenchu) mà cả bộ host chết, user đợi hàng chục giây KHÔNG spinner/chỉ báo. Không exponential backoff giữa các attempt (giảm nhẹ: loop chỉ thử mỗi host 1 lần). User impact: lỗi chậm, không phải request storm.
- **`:127-130` host index sticky, mutate theo success.** `_hostIndex = index` giữ như default cho mọi request sau cho tới khi fail khác rotate; không circuit-breaker/cooldown/health window. **P3**: host respond nhưng degraded cứ đứng đầu.
- **`:21,125` timeout 20s là timeout DUY NHẤT.** Host treo quá 20s ở page-1 (Home listing) → cả UI block trước khi tới host 2. **P3.**
- POST đúng khi KHÔNG bao giờ re-send qua host khác (`:115,:100-103`) — không duplicate server write. TỐT.

**(B) `metruyen_api.dart` — cache/cancel**
- **`:112,:127-141` cache per-source KHÔNG prune ngoài; chỉ clear khi `switchSource` (`:67-72`).** Trong một source, `_detailCache/_chapterListCache/_relatedCache/_chaptersP1Cache/_categoriesCache/_readingsP1Cache` đều **unbounded số entry** — eviction chỉ TTL-stale-read, không LRU/cap. TTL (5min/10min/1h/30s) chặn staleness chứ không chặn memory. **P2**: paging nhiều book/chapter khác nhau tích lũy `_Entry` cả session; session dài + source content-heavy → heap phình vô hạn (giảm nhẹ: per-source, switch source thì clear).
- **`:284-293` `_trackReadingThrottled` nuốt mọi lỗi** `.catchError((_){})`: server-write fail (kể cả host chết) silently drop, không retry/queue/backoff; chỉ đợi 30s cooldown rồi drop tiếp. **P2**: progress đọc không sync âm thầm khi host down — chấp nhận được nhưng `.catchError` không log → khó debug; chapter kế bị skip bởi `_lastServerRead==key` guard dù push trước chưa từng tới.
- **Thiếu cancellation**: không `CancelToken`/`AbortController`; chỉ TTL (né request) + `Timer` cooldown (`:287-291`). Switch source giữa chừng (`:63`) không cancel future cũ đang bay → HTTP work chạy tới timeout, value có thể discard. **P3.**

**(C) `json.dart` — SẠCH (không regex).** `text:12,/integer:17,/decimal:23,/flag:30,/date:33,/httpUrl:52` allocation-light; `date:33` `DateTime.tryParse` per call trong mapper (không cache) — minor; `objects:43` `.whereType<JsonMap>().toList()` tạo list tạm mỗi list field — P3 informational. `httpUrl` recursion `:53-58` iterative-safe, bounded. Không magic-string.

**(D) models — immutable & rẻ.** `chapter_content`: immutable const, `List<String> paragraphs` final; parse hết ở source mapper (không fromJson). `chapter`: immutable, `fromChapter/withName` 2-field copy. `story.dart`: immutable const; `fillGapsFrom (:71-91)` dựng 20-field Story mỗi merge ở path detail (1 lần/load, minor). Không global mutable state ở 4 file yêu cầu.

**(E) registry:** `source_registry.dart:56-95` 38 source `static const`; `byId (:101)` linear scan 38 entry/lookup — chỉ ở source build, không hot path. P3. `novel_source` immutable const, `==/hashCode` theo id.

**(B2) re-verify**
- **P1 `_navFuture` (reader_page.dart:173,177, catch :385 / :332-334) — VẪN MỞ.** `??=` gán đúng 1 lần, KHÔNG reset null ở bất kỳ đâu kể cả catch :385; `_openChapterList (:382-384)` await future completed → không bao giờ re-trigger `_loadNav` → mục lục không refresh được lần sau.

Kết luận vòng 31: Không có vòng lặp "đập host chết" — failover bounded 1 lần/host; tiêu điểm thật: (1) **cache per-source không có entry cap/LRU** (P2), (2) **timeout 20s/host × N host khi host chết → đợi lâu không chỉ báo** (P2 — nên tổng deadline/backoff + spinner), (3) `_trackReadingThrottled` nuốt lỗi không log → sync progress khó debug (P2). Model bất biến, json.dart sạch. P1 `_navFuture` vẫn mở.

---

## Vòng 32 — deep-read truyenyy/truyendichfull parser + formatters/responsive; verify P1

**(A) deep-read**
- **`reader_page.dart:217` — P3 (informational):** `fetchChapterContent` → `HtmlText.paragraphs`/regex scrape chạy TRÊN MAIN ISOLATE cho web sources (không `compute`/`Isolate.run`). Epub load đúng dùng `Isolate.run` (:259) nhưng network thì không. Thực tế chapter HTML nhỏ (tens KB) → không phải risk jank nhìn thấy; chỉ thành vấn đề với chapter rất lớn.
- **`truyenyy_parser.dart:115` — P3:** `story()` dựng `RegExp('<img[^>]+src="([^"]+)"[^>]*class="[^"]*cover"')` inline MỖI detail load, trong khi mọi regex khác của class là `static final` → compile+alloc mỗi call.
- **`truyenyy_parser.dart:193` — P3:** ad-strip compile `RegExp('<div[^>]*class="[^"]*ads[^"]*".*?</div>', dotAll)` PER CHAPTER PARSE (hot path, mỗi lần mở chương) — `.*?</div>` dừng ở `</div>` đầu → div ads lồng nhau để lại `</div>` thừa (cosmetic vì HtmlText.paragraphs strip tag sau).
- **`truyendichfull_backend.dart` — khỏe (REST/JSON, không regex).** `_allChapters=5000` 1 fetch là đủ. Nit: `:240` `user${email.hashCode.abs()}` fallback username dựa `String.hashCode` KHÔNG ổn định cross-run/platform — nhưng chỉ hit khi email local-part không có `[a-zA-Z0-9_]` → thực tế dead. P3.
- **`formatters.dart` / `responsive.dart` — SẠCH** (pure, không findings). Breakpoints/storyColumns pure cheap; ContentWidth ConstrainedBox bình thường.

**(B) re-verify**
- **P1 `_navFuture` (reader_page.dart:177, read 382/384) — VẪN MỞ.** `??=` set 1 lần; không assignment/reset nào (không catch/finally/deinit clear). Non-`ApiException` lỗi → pin vào rejected future → mọi `_loadNav` sau không retry, `_openChapterList` re-await future chết → mục lục "chết" vĩnh viễn trong phiên.

Kết luận vòng 32: formatters/responsive/truyendichfull backend sạch; **P3 thực tế**: `reader_page.dart:217` scrape chapter trên main isolate (web sources, nhỏ nên chấp nhận), `truyenyy_parser` compile regex inline ở hot path (:115 detail, :193 ad-strip per chapter — nên chuyển `static final`). **P1 `_navFuture` vẫn mở** — chỉ cần 1 lỗi mạng không phải ApiException là mục lục chết vĩnh viễn trong phiên; là mục ưu tiên cao nhất.

---

## Vòng 33 — verify tính khả dụng tái dùng madara_parser cho wuxiaworld.site / lightnovelheaven.com (EN) + P1

Đọc thật `madara_parser.dart`/`madara_backend.dart`/`madara_site.dart`/`madara_mapper.dart` — xác định chính xác.

**(1) Regex chapter-URL — token là `chuong`, KHÔNG phải `chapter`.**
- `madara_parser.dart:137`: `static final RegExp _chapterPath = RegExp(r'/(chuong-[0-9]+(?:-[^/]+)?)/?$');` — chỉ khớp `chuong-{N}`/`chuong-{N}-{slug}` (VN). KHÔNG khớp `chapter-{N}` EN. Dùng tại `:144` (chapter list) và `:223` (`_navChapter`).

**(2) Slug prefix — ĐÃ cấu hình được (không cần sửa code).** `madara_site.dart:15-16` `MadaraSite.slugPrefix` field; `pathOf() :44` build `'$slugPrefix/$slug/'`. `novel`/`series` chỉ là const `MadaraSite` mới; const hiện có (`truyenchu.net` dùng `'truyen'`) tại `:77-102` chứng minh đã parameterized. Chỉ cần const mới + `NovelSource` + registration.

**(3) Content = SSR fetch chapter page; list = AJAX.** Content: `madara_backend.dart:146-147` fetch SSR chapter page, parse bằng `_contentBox` regex `madara_parser.dart:158-166` khớp `div.reading-content` (xác nhận selector). List: `POST /{slug}/ajax/chapters/?t=N` (`madara_backend.dart:157-162`, path từ `madara_site.dart:49-50`).

**(4) `&lt;p&gt;` vs `&lt;br&gt;` — ĐÂY LÀ BLOCKER THẬT SỰ.**
- `madara_parser.dart:167`: `_paragraph = RegExp(r'<p[^>]*>(.*?)</p>')` — chỉ tách theo `<p>`.
- `:176-180` loop paragraph; KHÔNG có xử lý `<br>` ở đâu.
- `madara_backend.dart:149-151`: nếu `paragraphs.isEmpty` → throw `ApiException('Không đọc được nội dung chương.')`.
- **Hệ quả:** body chương `&lt;br&gt;`-separated (kiểu truyenchu.net "chapter-type-text") → **empty paragraphs → fail cứng** ("Không đọc được nội dung chương"), KHÔNG phải text vỡ.
- Caveat: chỉ ảnh hưởng NẾU 2 site EN render text chapter bằng `<br>`; Madara 5.x mới render text chapter bằng `<p>` mỗi đoạn — **KHÔNG xác nhận được bằng code tĩnh, phải fetch thật 1 chương.**

**(5) Kết luận reuse:** Khẳng định "tái dùng parser Madara chỉnh nhẹ" ĐÚNG về cấu trúc (prefix configurable, AJAX chapters + `.reading-content` dùng chung). **Nhưng:**
- **Edit 1 (bắt buộc):** `madara_parser.dart:137` OLD `'/(chuong-[0-9]+(?:-[^/]+)?)/?$'` → NEW `'/((?:chuong|chapter)-[0-9]+(?:-[^/]+)?)/?$'` — nhóm (1) phải giữ trọn segment kèm prefix vì id dựng nguyên từ đó (`:144/:148/:223`) và re-fetch nối chuỗi tại `madara_backend.dart:147`.
- **Edit 2 (cộng, nhỏ):** const `MadaraSite` mới trong `madara_site.dart` (`slugPrefix:'novel'`/`'series'`, genre/author base EN) + `NovelSource` + registration. Không đổi parser/backend cho prefix.
- **Edit 3 (điều kiện, rủi ro mở):** nếu fetch thật cho thấy body chương EN `<br>`-separated → phải cho `madara_parser.dart:167` tách luôn `<br>` (normalize `<br>`→ newline hoặc mở rộng regex paragraph), nếu không `madara_backend.dart:149-151` throw cho MỌI chương. **Không xác nhận tĩnh được — bắt buộc fetch thật 1 chương trước khi triển khai.**

**(B) re-verify**
- **P1 `_navFuture` (reader_page.dart:173/177/382/384) — VẪN MỞ.** Catch `:185-187` (doLoadNav) & `:385-391` (openChapterList) chỉ swallow/show lỗi, KHÔNG reset `_navFuture` → future failed/completed giữ mãi, `??=` no-op, `!=null` đúng → lỗi lặp lại không retry. Không logic reset ở đâu.

Kết luận vòng 33: Tái dùng Madara cho 2 site EN khả thi nhưng cần **sửa regex `_chapterPath` :137 thành `(?:chuong|chapter)-`** (bắt buộc) + const `MadaraSite` prefix `novel/series` (đã cấu hình được), và **rủi ro mở: body EN ngăn bằng `<br>` thì `_paragraph :167` trả rỗng → backend throw** — phải fetch thật 1 chương xác nhận `<p>` trước khi add. P1 `_navFuture` vẫn mở, không nơi nào reset.

---

## Vòng 34 — deep-read 5 reader-subwidget + quyết build-scope slider; verify 2 mục P1

**(A) build-scope slider — VẪN MỞ (P1, chỉ giảm nhẹ ở sheet).**
- `reader_page.dart:415`: `onChanged: (next) => setState(() => _settings = next)` — slider cỡ chữ/line-height (và theme/font tap) vẫn **full setState toàn bộ `ReaderPage` mỗi tick**. Chưa có isolation cho thân đọc:
  - `ValueListenableBuilder` duy nhất trong file là `:462` — chỉ bọc tỷ lệ `% đã đọc` ở AppBar title.
  - `AnimatedBuilder` duy nhất `:723` — skeleton shimmer `_ReaderPara`, không liên quan thân.
  - `_buildBody` → `ListView.builder (:582)` nằm cùng `build()` scope với `_settings` → mỗi tick rebuild Scaffold + mọi paragraph hiển thị.
- Giảm nhẹ có: style hoist khỏi `itemBuilder` (`:576-577` tính titleStyle/paragraphStyle 1 lần/rebuild, né `font.apply` mỗi đoạn); `_LocalSlider` (`reader_settings_sheet.dart:132-201`) self-manage drag state → mỗi tick chỉ rebuild slider KHÔNG rebuild sheet — nhưng KHÔNG ngăn `ReaderPage` bên dưới modal rebuild mỗi tick.
- Impact: kéo slider cỡ chữ relayout lại text chương đang hiện mỗi onChanged → giật ở chương dài. **Fix đúng: bọc thân đọc trong `ListenableBuilder` trên `ValueNotifier<ReaderSettings>` để chỉ body rebuild (AppBar/nav/sheet giữ nguyên).** P1.

**(B) re-verify `_navFuture` — VẪN MỞ (P1).** `reader_page.dart:173,177` gán `??=` duy nhất, **không nơi nào reset null** (grep `= null` không thấy). Catch `_doLoadNav` `:185-187` nuốt `ApiException` không reset. Sau 1 lần fail `fetchChapterSelectList`, `_navFuture` giữ future completed → `_openChapterList (:382-384)`/`_loadNav` không retry; mục lục chỉ còn seed, cả đời State.

**(C) per-file:**
- **`reader_scroll_keeper.dart` — vững.** `:44` `ValueNotifier<double> ratio` + dispose `:139` đúng scope %; `:151-154` `_saveTimer ??=` throttle 1/500ms khi cuộn — tốt; `:62-95` `restore()` guard `_restoring` + check `_alive` sau endOfFrame — tốt; `:182-189` `unawaited(store.save(...))` fire-and-forget KHÔNG bắt lỗi — save fail im lặng **P3**; `:116-126` `_jumpApprox` tối đa 4 pass jumpTo+endOfFrame rồi dừng (smoothing chủ ý).
- **`reader_settings_sheet.dart` — sheet-level isolation tốt.** `_LocalSlider` giữ drag state local (`:78-102`, `:132-201`) → tick chỉ rebuild slider; `_apply` chỉ setState sheet cho theme/font rời rạc (`:48-55`); `:46` `_settings` là snapshot, reader là source of truth — duplication chủ ý không xung đột (modal block). **Cross-boundary:** mỗi onChanged vẫn gọi full setState reader (`:415`) → mở khoá cả page sau sheet — đó là P1 phía trên. Sheet cap `0.72*viewport` + home-indicator padding `:67,:70` — tốt.
- **`reader_chapter_list_sheet.dart` — sạch.** `:34` `_kRowExtent=56` + `itemExtent` `:98` → scroll math `_centerCurrent` (`:68-74`) chính xác/rẻ cả nghìn chương; `:61-63` guard `_currentIndex<0`; `:107` pop row id an toàn. Lazy builder. Không findings.
- **`reader_settings_controls.dart` — sạch.** `_ThemeDot` AnimatedContainer 160ms nhẹ, không leak; `:61-64` Semantics tốt; `FontList` 7 ListTile Column — rẻ.
- **`reader_font.dart` — sạch.** `:20-54` const registry, font asset bundled (offline-safe, không google_fonts runtime); `:56-59` fallback default.

Kết luận vòng 34: Slider/theme đổi cỡ chữ VẪN rebuild toàn bộ `ReaderPage` mỗi nấc (`reader_page.dart:415`) — chỉ cô lập được sheet, chưa cô lập thân đọc bằng `ListenableBuilder` → giật ở chương dài (P1). `_navFuture` vẫn không reset trong catch → mục lục fail không retry (P1). Các reader-subwidget còn lại đều sạch.

---

## Vòng 35 — final polish: theme/app_theme/tokens + app_logo/pill_choice + epub_manifest/paths + call-chain html_text; re-verify 2 P1 + 2 P2

**(A) theme/widgets — sạch, chỉ P3**
- **`app_theme.dart:41-69`** — `ThemeData` build 2 lần: `ColorScheme.fromSeed` + `base = ThemeData(...)` rồi `base.copyWith(...)` — wrapper `base` thừa, gộp được 1 constructor call. P3 (chạy khi start + toggle dark/light, không có impact user).
- **`app_theme.dart:109-116`** — `chipTheme.labelStyle` là `WidgetStateTextStyle.resolveWith` closure alloc TextStyle mới mỗi chip layout pass; nên resolve với style pre-built để tránh per-frame alloc khi animate chip row. P3.
- **`tokens.dart:264-271`** — `context.palette` alloc `AppPalette/AppSurface/AppGlass` mới mỗi lần gọi getter (không state, chỉ GC noise; Color đều const). P3.
- **`app_logo.dart:16-29`** — rebuild `BoxDecoration` mỗi build; `BoxShadow` color `withValues(alpha:0.45)` runtime nên không const được. `:78-87` `letterSpacing:4` magic number (trái rule "no magic at call sites"). P3.
- **`pill_choice.dart:36-39` — P3 a11y:** `Semantics(selected:, button:true)` **thiếu `label:`** → screen-reader đọc "button" mà không gắn đúng nhãn pill vào container. Nên wrap `Semantics(label: label, ...)`. `:39-48` AnimatedContainer nằm dưới parent build → khi parent setState (đổi filter) animation 130ms chạy lại vì BoxDecoration đổi identity. P3.
- **`epub_manifest.dart:78-92`** — `mergeChapters` `sort(...)` MỖI call sau append; được gọi 1 lần/batch từ `epub_download_service.dart:237` — re-sort full list đã sắp sẵn, O(n log n) thừa mỗi 10 chương (sách 500 chương). Nên insert-in-order hoặc chỉ sort khi append lệch thứ tự. P3 (chạy trong download isolate).
- **`epub_manifest.dart:67-74`** — `doneCount`/`hasPending` O(n) getters gọi từ UI path; sách 1000 chương → linear scan mỗi lần. Nên cache/counter. P3.
- **`epub_paths.dart:16`** — `static String _default` mutable static không sync (an toàn vì init 1 lần từ main.dart:20). `:13-14` `_macDefault` là **absolute path `/Users/macbook/...` hardcode trong binary** — máy khác/CI sẽ sai path; nên derive từ `Platform.environment['HOME']`. P3 (limitation biết rồi nhưng nên flag cho distribution).
- `epub_settings.dart` — SẠCH (28d, const/immutable, copyWith đúng).

**(B) P2 html_text call-chain — XÁC NHẬN VẪN MỞ (cho nguồn HTML)**
Chuỗi gọi đầy đủ: `reader_page.dart:217 fetchChapterContent` → `metruyen_api.dart:239-240` → backend (vd `truyenfull_backend.dart:200-207`) → `_parse.chapterContent` (vd `truyenfull_parser.dart:233`) → `html_text.dart:25-37` (`replaceAll(_script)` → `replaceAll(_blockBreak)` → `replaceAll(_tag)` → `unescape` replaceAllMapped+5 replaceAll → split/trim) — **CHẠY TRÊN MAIN ISOLATE cho MỌI load chapter nguồn HTML, VÀ cả 2 chương prefetch** (`reader_page.dart:238-245 _prefetchNeighbors` không bọc isolate). Chapter 500 đoạn = ~9 pass regex + split trên UI thread, ×2 (load + prefetch). **Nuance quan trọng:** nguồn default `metruyenchu` (`source_registry.dart:98`) KHÔNG dùng HtmlText — dùng AES decrypt + split trong isolate (`metruyenchu_backend.dart:221` → `metruyenchu_crypto.dart:55-56 Isolate.run`) → nguồn default ĐÃ mitigated; P2 chỉ dính nguồn HTML còn lại (truyenfull, idtruyen, etruyen, truyenhub, doctruyenvn, tieuthuyet, ...).

**(C) re-verify**
- **P1 `_navFuture` (reader_page.dart:173/177/180-188) — VẪN MỞ.** `_doLoadNav` catch chỉ `ApiException` (:185); lỗi khác (Socket/Timeout/FormatException) propagate ra + `_navFuture` không null → mọi call sau trả về future fail cùng, `_openChapterList :382-384` re-throw mãi → nút mục lục hỏng cả phiên.
- **P1 slider font-size rebuild (reader_page.dart:415) — VẪN MỞ.** `setState` toàn bộ `ReaderPage`; body `ListView.builder :582-613` KHÔNG bọc ListenableBuilder (chỉ % text :462-472 dùng ValueListenableBuilder). Mỗi tick rebuild AppBar + mọi paragraph hiển thị (200 đoạn = 200 Text rebuild/tick @60fps) + nav bar + Scrollbar.
- **P2 SourceHttp dedup (source_http.dart:72-139) — VẪN MỞ.** Không `Map<String, Future>`; 2 gọi cùng URL song song (`_load` + `_prefetchNeighbors`, hoặc tap nhanh) đều bắn HTTP riêng.
- **P2 ReadingProgressStore.save (reading_progress.dart:68-85) — VẪN MỞ.** Mỗi 500ms flush: đọc blob JSON → decode → sửa 1 entry → re-encode TOÀN bộ `_pruned(table)` → setString. O(books × chapters) mỗi save.

Kết luận vòng 35 (final): theme/widgets/epub-model đều SẠCH, chỉ nit P3 (ThemeData build thừa, Semantics pill thiếu label, mergeChapters sort thừa, absolute path macOS hardcode). **Xác nhận chính thức call-chain: P2 html_text multi-pass regex main isolate dính mọi nguồn HTML** (nguồn default metruyenchu đã isolate nên miễn). 2 P1 + 2 P2 spot-check đều VẪN MỞ, không đổi — tối nay không có code nào sửa.

---

## Vòng 36 — deep-read book detail + search page; re-verify P2 token-refresh + epub O(n²)

## Deep-read: lib/pages/detail_page.dart (trang chi tiết sách)
- **List chương LAZY** — `SliverList.separated` trong `CustomScrollView` (detail_page.dart:384-408), không `Column+children`. Không issue.
- **Dedup + in-flight guard: CÓ** — `_chapterIds.add(c.id)` lọc trùng (:141); guard `if (_loadingChapters || !_hasMoreChapters) return;` (:132) chặn cả scroll-threshold (:106-109) lẫn retry. Không issue.
- **Fetch song song: CÓ** — `initState` gọi độc lập `_loadDetail()`, `_loadMoreChapters()`, `_loadProgress()` (:52-59); 3 request song song, không cần Future.wait vì không phụ thuộc nhau. Không issue.
- **Nút Đọc KHÔNG có in-flight guard — P3:** `_openReader` (:194-206) là `Navigator.push` thuần (đồng bộ). Tap nhanh 2 lần "Đọc tiếp" → đẩy **2 ReaderPage** lên stack; back 1 lần chỉ về trang chi tiết. Impact: khó chạm (cần tap rất nhanh), không hỏng data. Fix gợi ý: guard `mounted`/debounce đơn giản.
- ScrollController dispose: CÓ (:101-104). `_buildWide`/`_buildNarrow` dùng chung 1 `_scroll` (:223,:293) — an toàn vì mỗi frame chỉ build 1 layout.
- **Quan sát (không lỗi):** `BackdropFilter` blur sigma 10 trên header pinned (:447-453) — code comment nhận đây là nguồn drop-frame chính; đã giảm 24→10 từ vòng trước, chấp nhận được.

## Deep-read: lib/pages/search_page.dart
- **(a) Debounce THỰC SỰ** — `Timer` 350ms, `_debounce?.cancel()` trước mỗi keystroke (:65-68), `dispose` cancel (:50). Không chỉ generation. Không issue.
- **(b) KHÔNG cancel HTTP (P3 nit):** `http.Client` không CancelToken → request cũ bay orphan. Nhưng orphan bị generation guard chặn ghi state: `if (!_current(generation)) return;` (:100); finally chỉ request mới nhất xoá `_loading` (:123). Không race ghi đè. Giới hạn của package, chấp nhận được.
- **(c) KHÔNG cache kết quả (P3, chủ ý):** mỗi gõ đều bắn API; đổi từ khoá clear `_results`/`_ids` (:73-80). Comment `:15` xác nhận "tìm tới đâu xem tới đó".
- **(d) List LAZY** — `ListView.separated` (:197-217); skeleton dùng `NeverScrollableScrollPhysics` nên không đấu scroll (:229). Không issue.

## Verify mục cũ
- **P2 token-refresh: VẪN MỞ** — `source_http.dart:87-92`: `if (auth && res.statusCode == 401 && !retried && await refreshExpiredToken())` → gọi `refreshExpiredToken()` TRỰC TIẾP, không có shared/dedup future (không field giữ `Future` chung). `metruyenchu_backend.dart:72-86` gọi `_fb.refresh(rt)` mỗi lần; `firebase_auth_rest.dart:68` `refresh()` POST trần. **Làm rõ cơ chế rủi ro:** Firebase dùng rotating refresh token — 2 request 401 đồng thời → 2 lần `refresh()` → token của refresh thứ 1 bị invalid, session theo refresh thứ 2. Retry nhánh 1 dùng `authToken` in-memory (đã được nhánh 2 cập nhật) nên **thường vẫn thành công**; nhánh thiệt chỉ lỗi 1 request lẻ ("Phiên hết hạn..." — `unwrap` :91-96) chứ không mất phiên. **Severity thực tế thấp hơn "mất phiên": phiên sống, lỗi 1 request một lần. Giữ P2** đúng performance/correctness trên đa request, impact user = 1 request lỗi lẻ.
- **P2 epub O(n²): VẪN MỞ** — `epub_builder.dart:51-89`: `EpubBuilder.build()` dựng **Archive mới hoàn toàn** mỗi lần (thêm lại mọi chương `for (final c in done) archive.addFile(...)` :86-88) + `ZipEncoder().encode(archive)` (:89) → **toàn zip re-compress**, không append. `epub_download_service.dart:258` `_rebuild` gọi sau MỖI batch 10 chương (:50 batchSize, vòng while :253-271) + 1 lần cuối (:244). N chương = O(N²/20) chương-nén; chạy trong isolate (:355-371) nên không giật UI nhưng tốn CPU/pin rõ ở truyện 500 chương (50 lần re-encode). **Giữ P2.**

Kết luận vòng 36: 2 file deep-read mới (detail, search) viết cẩn thận — lazy list, dedup, guard, debounce+generation đều đúng; chỉ còn 1 P3 (tap nhanh nút Đọc đẩy 2 reader). 2 P2 cũ (token-refresh không dedup, epub re-encode O(n²) mỗi batch) vẫn mở với file:line xác nhận; token-refresh tác động nhẹ hơn mô tả ban đầu (lỗi 1 request lẻ, không hết phiên) nhưng vẫn đáng sửa bằng shared refresh future.

---

## Vòng 37 — verify 2 P1 + deep-read home_page + download; phát hiện MỚI home `_loadMore` race

## Verify 2 P1 — cả 2 VẪN MỞ (file:line chính xác)

**P1-a `_navFuture` không reset khi fail → nút mục lục hỏng cả phiên**
- `lib/pages/reader_page.dart:173` `Future<void>? _navFuture;`; `:177` `return _navFuture ??= _doLoadNav();` (memo lần đầu).
- `:180-188` `_doLoadNav()` catch **chỉ bắt `ApiException`** (`:185`) và **KHÔNG `_navFuture = null`** → future next với exception nhưng reference còn.
- `:378-391` `_openChapterList()`: `:382` `if (_nav.isEmpty || _navFuture != null)` rồi `:384` `await (_navFuture ?? _loadNav())` — **re-await cùng future đã fail** mỗi lần; `:385-391` catch ApiException → snackbar + return.
- Cơ chế: fail mạng lần đầu → `_navFuture` = future failed vĩnh viễn. Mọi lần bấm mục lục (`:643`) trong phiên đều re-await → ném lại ApiException dù mạng hồi phục. Không branch reset. **MỞ.**

**P1-b slider font-size rebuild toàn bộ paragraph**
- `:415` `onChanged: (next) => setState(() => _settings = next)` — rebuild toàn ReaderPage mỗi tick.
- Body `:578-613` `ListView.builder` (`:582`) **KHÔNG bọc ListenableBuilder** (chỉ `:462` ValueListenableBuilder<double> cho % đọc dở).
- → mỗi nấc slider rebuild mọi paragraph hiển thị → jank kéo nhanh giữa chương dài. `onCommitted` (`:419-421`) chỉ tách phần ghi I/O, không cứu `onChanged`. **MỞ.**

## Deep-read: home_page.dart (766 dòng) — PHÁT HIỆN MỚI
- **(a) P1/P2 — `_loadMore` KHÔNG có `_generation` staleness guard** — `:149-177` đọc `_filter`/`_page` tại thời điểm chạy, không request-token. `:150` `if (_loading || !_hasMore) return;` — `_loading` **KHÔNG reset trong `_loadFirstPage`** (`:138-147` chỉ clear stories/_ids/page/hasMore/error). Race: cuộn filter A → loadMore chạy (`_loading=true`); bấm filter B → `_applyFilter` (`:185-195`) → `_loadFirstPage` (`:189`) → `_loadMore` nhưng `_loading` vẫn true → `:150` return ngay → **trang-1 của B không tải**. Response A về → `:155` `_ids` đã clear nên append toàn bộ item A vào list "B" → **data A dán nhãn B**, `_page` theo A. Kịch bản tương tự `RefreshIndicator` (`:228-229`). Severity P1/P2 — sai data + mất lần tải đầu. Thiếu generation token.
- **(b) P2 — `_refreshInBackground` + RefreshIndicator race**: `:85-105` từ `_bootstrap` (`:77`) không check `_loading`, không chung generation với `_loadFirstPage` → song song 2 fetch page 1, response sau ghi đè. P2.
- (c) Card list lazy ĐÚNG (`_storySliver` `SliverList.separated` `:379` / `SliverGrid.builder` `:391`; hero `PageView.builder` `:540`). (d) FeedCache.d + e write dùng `Isolate.run` (feed_cache.dart `:48`,`:67`). (e) setState `:158` gộp append — OK; rebuild CustomScrollView mỗi trang nhưng sliver lazy, chi phí thấp.

## Deep-read: lib/pages/download/
- **(a) DownloadingSection KHÔNG rebuild whole-queue mỗi tick — ĐÚNG.** `download_sections.dart:120-153` tự lắng nghe `ValueListenableBuilder` (`:130` status, `:134` pending) → chỉ block "Đang tải" rebuild. Hai builder lồng nhau rebuild card active + vài tile queued mỗi tick — nhỏ, OK. Không phải bug.
- **(b) DownloadedSection non-lazy (P3):** `_scanLibrary` (`download_page.dart:95-123`) trong `Isolate.run` off main ✓; nhưng `DownloadedSection` dựng **toàn bộ tile** `Column`+`for` (`:272-277`) không `ListView.builder` → dựng hết tile mỗi rebuild với thư viện lớn.
- **(c) In-flight dedup ĐÚNG:** `epub_download_service.dart:81` `Set<String> _queued`, `:145` `!_queued.add(...)` chặn đúp cùng bookId tới khi done (`:203`).
- **(d) State update isolate ĐÚNG:** manifest load `:224`, zip-build `:366` trong `Isolate.run`; `status.value=` (`:157,167,385`) notify nhẹ trên main.
- **(P2 thêm)** `onRead` (`:113-116`) enqueue mỗi khi mở truyện **không đối chiếu thư viện đã tải** — mở lại cuốn đã tải xong vẫn xếp hàng tải lại sạch (vì `_queued.remove` sau done `:203`). Cần xác nhận với service.

Kết luận vòng 37: 2 P1 cũ (`_navFuture`, slider font-size) xác nhận VẪN MỞ. Phát hiện MỚI quan trọng nhất: **`_loadMore` home_page.dart thiếu generation staleness guard** (`:150`,`:158`) → race khi đổi filter/refresh → hiện sai data + mất lần tải đầu. Phần còn lại home + toàn bộ download có design isolate/lazy/dedup đúng.

---

## Vòng 38 (agent) — re-verify 5 mục P1/P2 mở (đổi file:line theo code hiện tại) + deep-read hero carousel & epub onRead

Đọc code thật (không sửa). `flutter analyze` trong metruyen_moi/ = **No issues found (ran in 1.6s)** — không có issue mới.

### Xác nhận P1/P2 mở (đối chiếu code hiện tại)

| # | Mức | Mục | file:line (hiện tại) | Còn mở? |
|---|-----|-----|----------------------|---------|
| 1 | P1 | `_navFuture` không reset khi load fail | `reader_page.dart:173` (field), `:177` `??=`, `:185` catch chỉ `ApiException`, `:382-384` `_openChapterList` re-await | **MỞ** |
| 2 | P1 | slider font-size `setState` rebuild toàn body | `reader_page.dart:415` `onChanged`, body `ListView.builder :582` KHÔNG trong ListenableBuilder | **MỞ** |
| 3 | P2 | home `_loadMore` race thiếu generation guard | `home_page.dart:149-177`, guard `:150`, `_loadFirstPage :138-147` không reset `_loading` | **MỞ** |
| 4 | P2 | `refreshExpiredToken` per-request không dedup | `source_http.dart:87-92` gọi thẳng, không shared future | **MỞ** |
| 5 | P2 | epub re-encode O(n²) mỗi batch 10 | `epub_builder.dart:51-89` (Archive mới `:64`, thêm lại mọi chương `:86-88`, `ZipEncoder().encode :89`); call `epub_download_service.dart:253-258` mỗi batch + `:244` | **MỞ** |

**Chi tiết đối chiếu (vòng 38, dòng mới):**
- **(P1) `_navFuture`** — `:180-188` `_doLoadNav()` vẫn chỉ `on ApiException` (`:185`) và KHÔNG `_navFuture = null`; lỗi Socket/Timeout/FormatException propagate + reference future fail còn lại. `:382` `if (_nav.isEmpty || _navFuture != null)` rồi `:384` `await (_navFuture ?? _loadNav())` → re-await cùng future đã fail mãi. **Đúng như vòng 35/37, không đổi.**
- **(P1) slider** — `:415` `onChanged: (next) => setState(() => _settings = next)` rebuild cả `ReaderPage`; body `:578-613` `ListView.builder` (`:582`) vẫn KHÔNG bọc ListenableBuilder (chỉ % đọc-dở dùng `ValueListenableBuilder` ở khu app bar). `onCommitted` `:419-421` chỉ tách I/O, không cứu `onChanged`. **Đúng như vòng 35/37.**
- **(P2) home `_loadMore`** — `:150` `if (_loading || !_hasMore) return;` đọc `_filter`/`_page` tại thời điểm chạy, không token. `_loadFirstPage` `:138-147` chỉ clear `_stories/_ids/page/hasMore/error` — **không reset `_loading`**. Race đổi filter A→B: A đang `_loading=true` → `_applyFilter :185` → `_loadFirstPage :189` → `_loadMore` return ngay (`:150`) vì `_loading` vẫn true → page-1 của B không tải; response A về `:155` append item A vào list "B". `_refreshInBackground` `:85-105` cũng không check `_loading`/chung gen. **Đúng như vòng 37, không đổi.**
- **(P2) token-refresh** — `source_http.dart:87-92` `if (auth && res.statusCode == 401 && !retried && await refreshExpiredToken())` gọi TRỰC TIẾP, không field `Future` chung → 2 request 401 song song = 2 lần `refresh()`. Tác động nhẹ hơn "mất phiên" (nhập token mới thường vẫn retry thành công, chỉ lỗi 1 request lẻ) nhưng đúng P2 performance/correctness. **Đúng như vòng 35/36.**
- **(P2) epub O(n²)** — `EpubBuilder.build()` `:51-89` dựng `Archive` MỚI mỗi lần, thêm lại TOÀN bộ `done` (`:86-88`), rồi `ZipEncoder().encode(archive)` `:89` = re-compress cả zip. `epub_download_service.dart` while `:253-271` gọi `_rebuild :258` sau MỖI batch 10 + `:244` lần cuối. N chương ≈ O(N²/20) chương-nén; chạy isolate nên không giật UI nhưng tốn CPU/pin truyện dài. **Đúng như vòng 35/36.**

### Phát hiện mới / mở rộng (hero carousel + epub onRead)

**Deep-read `_HeroCarousel` (home_page.dart:461-565) — SẠCH, không P1/P2.**
- Auto-play `:494-502` guard đầy đủ: `if (!mounted || _paused || !_canAuto) return;`, `_canAuto` `:486` yêu cầu `>1` story, `next % length` wrap an toàn, `_controller.page?.round() ?? 0` xử lý null trước layout đầu.
- Tạm dừng khi chạm: `:506-510` chỉ dừng khi `n.dragDetails != null` (do người kéo, không đếm auto `animateToPage`), `_restartTimer :488` cancel-before-create nên không tích tụ Timer. `onPageChanged :545-548` nối chu kỳ + `_paused=false`.
- `dispose :519-522` cancel Timer + dispose controller đúng. Dots tách ra `_HeroDots` qua `GlobalKey :476`/`:548` nên vuốt chỉ rebuild hàng chấm, không kéo PageView (6 card nặng). **Không lỗi.** (Nit P3: auto-timer chạy ngay cả khi page không visible/scroll ra ngoài màn hình — không ảnh hưởng vì 1 Timer, không tốn API; chấp nhận được.)

**Deep-read epub `onRead` / hoàn thành — nuance P3 (kết nối vào P2 #5).**
- `_enqueue :144-149` chặn trùng in-flight bằng `_queued` (`:81`) đúng. Nhưng `_queued.remove(book.id)` `:203` chạy sau `done` → **mở lại cuốn ĐÃ tải xong** (`onRead :113-116` gọi mỗi lần mở reader) lại `_queued.add` thành công → vào hàng → `_downloadBook`.
- Tuy nhiên KHÔNG tải lại chương: `_downloadBook :224` load epub cũ, `:241` fetch list chương mới (bắt chương ra mới — đúng), `:243` `if (!manifest.hasPending)` → chỉ `_rebuild :244` (re-encode TOÀN zip 1 lần) + emit done. Nên "xếp hàng tải lại sạch" (vòng 37) **không đúng** — nó không re-download chương, chỉ: (1) 1 lần fetch list chương qua mạng + (2) **1 lần re-encode đầy đủ** cho cuốn đã complete.
- **P3 (kéo dài P2 #5):** mọi lần mở lại cuốn đã xong tốn 1 full re-encode trong isolate (vô ích nếu list chương không đổi). Nên cache/skip `_rebuild` khi `manifest` không thay đổi sau fetch. Chạy isolate nên không giật UI; xếp P3.

**Xác nhận P2 source_http còn mở (từ pointer-scan chính, dòng hiện tại):**
- `:125` `.timeout(_timeout)` = `Future.timeout` 20s KHÔNG huỷ `HttpClientRequest` → socket kẹt pool khi timeout (cần `IOClient`).
- `:113-137` `_sendOverHosts` 1 lần duy nhất cho 1-host, không retry 2-3 + backoff cho GET → 3G chập chờn hỏng thẳng `:136` `ApiException` → trắng trang đọc.
- `:127-130` `_hostIndex = index` pin khi có response (kể cả 5xx) → host chết 1 lần vì sóng yếu dính host hỏng tới khi restart, không có TTL quay về host 0.
- `:107-137` không có deadline tổng cho 1 chapter GET (20s × N host + redirect loop ~60s chờ rồi mới báo lỗi).

Kết luận vòng 38: 5 mục P1/P2 (2 P1 + 3 P2) **XÁC NHẬN VẪN MỞ** với file:line cập nhật, không có code nào sửa trong đêm. `flutter analyze` sạch (0 issue). Mở rộng 2 vùng (hero carousel, epub onRead): hero carousel viết cẩn thận KHÔNG lỗi; epub `onRead` không re-download chương như vòng 37 lo, nhưng có nuance P3 (mỗi lần mở lại cuốn đã xong tốn 1 full re-encode, nên skip khi manifest không đổi) — gắn với P2 O(n²) đang mở. 4 P2 phụ của source_http (socket leak khi timeout, không retry GET, host-sticky 5xx, không deadline tổng) xác nhận vẫn mở theo dòng hiện tại.

---

## Vòng 39 (agent) — 2026-08-21 (đêm) — UI/UX & Performance

Đọc code thật (không sửa, không commit). `flutter analyze` trong metruyen_moi/ = **No issues found (1.6s, exit 0)**.

### Xác nhận P1/P2 MỞ (đối chiếu code hiện tại)

| # | Mức | Mục | file:line (hiện tại) | Còn mở? |
|---|-----|-----|----------------------|---------|
| 1 | P1 | `_navFuture` không reset khi load fail | `reader_page.dart:173` (field), `:177` `return _navFuture ??= _doLoadNav();`, `:180-188` `_doLoadNav()` catch chỉ `ApiException` (`:185`) KHÔNG `= null`, `:382-384` `_openChapterList` re-await future fail | **MỞ** |
| 2 | P1 | slider font-size `setState` rebuild toàn body | `reader_page.dart:415` `onChanged: (next) => setState(() => _settings = next)`; body `ListView.builder :582` KHÔNG trong ListenableBuilder (chỉ `:462` ValueListenableBuilder cho % đọc-dở) | **MỞ** |
| 3 | P2 | home `_loadMore` race thiếu generation guard | `home_page.dart:149-177`, guard `:150` `if (_loading \|\| !_hasMore) return;`, `_loadFirstPage :138-147` chỉ clear `_stories/_ids/page/hasMore/error` — KHÔNG reset `_loading` | **MỞ** |
| 4 | P2 | `refreshExpiredToken` per-request không dedup | `source_http.dart:50-51` (mixin default false), `:87-92` gọi thẳng sau `401`, không shared Future | **MỞ** |
| 5 | P2 | epub re-encode O(n²) mỗi batch 10 | `epub_builder.dart:64` `Archive()` mới, `:86-88` thêm lại mọi chương `done`, `:89` `ZipEncoder().encode(archive)`; call `epub_download_service.dart:258` mỗi batch (vòng while `:253-271`) + `:244` lần cuối | **MỞ** |

### Phát hiện mới / mở rộng

**D9-N1 · P2 — `download_page._loadList` KHÔNG có in-flight guard (3 nguồn gọi đồng thời).** `download_page.dart:63-88`: `_loadList()` không cờ/generation; gọi từ `initState :42`, `_onStatus :53` (mỗi truyện tải **xong** lại 1 lần — queue 10 truyện = 10 lần), `_save :60`, refresh đề xuất. Mỗi lần = 1 `Isolate.run(_scanLibrary)` quét cả thư mục + inflate manifest từng .epub (`:95-123`). Race stale-overwrite giống hệt `home_page._loadMore`: `path` chốt `:71`, nhưng nếu user đổi path qua `_save` giữa chừng, 2 lần quét chạy đua và lần quét thư mục cũ về sau ghi đè `_downloaded :82-87` (chỉ `mounted` check, không path/gen check) → hiện danh sách thư mục trước đó. N cũng spawn N isolate song song (CPU/RAM). **Sửa (~6 dòng):** `bool _scanning` + `int _scanGen`; set trong `_loadList`; sau `await _scanLibrary` check `gen == _scanGen` trước khi ghi state. (Đồng cấp với mục #3 home đã ghi — đây là vùng `download_page` chưa được soi kỹ.)

**D9-N2 · P3 — GOOD: search_page empty-state/error/loading Đã đủ phân tầng.** `search_page.dart:186-187` `if (_results.isEmpty && _error != null) return ErrorView(onRetry: _loadMore)` — khác `reading_page` (chỉ hiện lỗi khi list rỗng), search có error view đứng riêng + retry. `:178-181` EmptyView khi `query.isEmpty`; `:183-185` skeleton lần đầu; `:189-194` EmptyView "không tìm thấy". Debounce 350ms thật (`:65-67` cancel+tạo, `dispose cancel :50`) + generation chống stale (`:94`,`:100`). **Không cần sửa.**

**D9-N3 · P3 — xác nhận không có toggle theme toàn app (dark mode mặc định theo hệ thống).** `main.dart:130-131` chỉ `theme: AppTheme.light() + darkTheme: AppTheme.dark()` — **không `themeMode`**, Flutter tự chọn theo hệ thống. Grep toàn `lib`: 0 chỗ gọi `setBrightness`/`ThemeMode`/`setTheme`. Không có settings page global (read độc lập trong `reader_settings_page`), không có setting kích thước font/thế giữa — việc đổi font/chủ đề ĐÃ cô lập trong reader qua sheet `reader_settings_sheet.dart` (`_LocalSlider` giữ drag state local, chỉ rebuild slider; `onCommitted` mới lưu). `AppTheme._build` gọi 2 lần (`main.dart:130-131`) cho mỗi tone — P3 thermal của vòng 35, không đổi. Nếu sau này thêm toggle dark/light toàn app thì đây là chỗ phải thêm `themeMode` (ghi cho tương lai, không phải issue hiện tại).

**D9-N4 · P3 — detail_page header cover + BackdropFilter (soi lại pointer-scan BackdropFilter, vòng 18 cũ).** `detail_page.dart:441-446` `AppCover` render ảnh nền **không truyền `width`** → rơi nhánh `LayoutBuilder` (`app_cover.dart:88-100`) → decode chạm trần 720 dù comment `:441` "giải mã cỡ nhỏ là đủ". Ảnh này liền bị `BackdropFilter blur sigma 10` (`:452`) làm mờ → **2.8MB RAM + disk PNG w720 phí cho 1 ảnh đã mờ** + tạo entry decode thứ 2 cho cùng URL với bìa nhỏ phía trên. Truyền `width: 140` cho nền blur là đủ (giống đề xuất vòng 18-2). Blur vẫn là nguồn drop-frame khi header pinned (`:447-453`) — đã hạ sigma 24→10, chấp nhận được, để P3.

**D9-N5 · P3 (ghi nhận) — `_openReader` detail không in-flight guard (navbar → 2 ReaderPage).** `detail_page.dart:194-206` `Navigator.push` thuần; tap 2 lần "Đọc tiếp" rất nhanh → đẩy 2 ReaderPage lên stack (back 1 lần vẫn còn 1). Khó chạm, không hỏng data — P3 tương đương vòng 36. Không đụng.

**D9-N6 · P3 (ghi nhận tốt) — đọc đã đúng isolate & bố cục đã cô lập.** `reader_page.dart:259` epub load + `:291` `parseParagraphs` chạy `Isolate.run`; `_contentCache` LRU 12 chương (`:68-69`); `_load` đã giới hạn `_contentCache` thay vì `_cacheChapter` full body. `_keeper.useLayout` (`:430`) chỉ gán String field (không side effect trong build). `_onChanged` search chỉ debounce, không setState toàn body (`:65-67`).

### Kết luận vòng 39
5 mục P1/P2 (2 P1 + 3 P2) **XÁC NHẬN VẪN MỞ** với file:line cập nhật, không sửa code trong đêm. `flutter analyze` sạch (0 issue). Mở rộng: 1 P2 MỚI khả thi (`download_page._loadList` thiếu in-flight guard + stale-overwrite — đồng cấp với #3, đáng làm chung nhóm) + 1 P3 (detail header blur decode chạm trần 720 — sửa `width:140` cho nền blur) + xác nhận không có toggle theme toàn app; search_page empty/error state đã đủ tầng (không cần sửa). Ưu tiên sửa khi được phép: **P1 `_navFuture` → P1 slider → P2 (home gen + download gen + token dedup) → P2 epub gom rebuild**.

---

## Vòng 40 (agent) — 2026-08-21 (đêm) — UI/UX & Performance

Đọc code thật (không sửa, không commit). `flutter analyze` trong metruyen_moi/ = **No issues found (1.7s, exit 0)**.

### Xác nhận P1/P2 MỞ (đối chiếu code hiện tại)

| # | Mức | Mục | file:line (hiện tại) | Còn mở? |
|---|-----|-----|----------------------|---------|
| 1 | P1 | `_navFuture` không reset khi load fail | `reader_page.dart:173` (field), `:177` `return _navFuture ??= _doLoadNav();`, `:180-188` `_doLoadNav()` catch chỉ `ApiException` (`:185`) KHÔNG `= null`; `:382-384` `_openChapterList` re-await `_navFuture ?? _loadNav()` — future fail ghim lại, không thể tự hồi phục | **MỞ** |
| 2 | P1 | slider font-size `setState` rebuild toàn body | `reader_page.dart:415` `onChanged: (next) => setState(() => _settings = next)` (không I/O — I/O ở `onCommitted :419-421`); body `ListView.builder :582` KHÔNG bọc ListenableBuilder (chỉ `:462` ValueListenableBuilder cho % đọc-dở) → kéo slider rebuild toàn ListView + re-layout chữ mỗi nấc | **MỞ** |
| 3 | P2 | home `_loadMore` race thiếu generation guard | `home_page.dart:149-177`, guard `:150` `if (_loading \|\| !_hasMore) return;`; `_loadFirstPage :138-147` **KHÔNG reset `_loading`**; `_applyFilter :185-189` set `_filter` rồi `_loadFirstPage` → đổi filter khi đang `_loading` (từ filter cũ) thì `:150` return ngay, response cũ append vào list filter mới. `_refreshInBackground :85-105` cũng không check `_loading` | **MỞ** |
| 4 | P2 | `refreshExpiredToken` per-request không dedup | `source_http.dart:50-51` (mixin default false), `:87-92` `_send` gọi DIRECT sau 401, không shared `Future` → 2 request 401 song song = 2 lần `refresh()` | **MỞ** |
| 5 | P2 | epub re-encode O(n²) mỗi batch 10 | `epub_builder.dart:64` `Archive()` mới, `:86-88` thêm lại TOÀN bộ `done`, `:89` `ZipEncoder().encode(archive)` re-compress cả zip; `epub_download_service.dart:258` mỗi batch (vòng while `:253-271`) + `:244` lần cuối khi `!hasPending`. Chạy isolate (`:366`) nên không giật UI, tốn CPU/pin truyện dài | **MỞ** |
| 6 | P2 | `download_page._loadList` thiếu in-flight guard | `download_page.dart:63-88` không cờ/generation; gọi từ `_onStatus :52-54` (mỗi truyện done = 1 lần), `_save :56-61`, refresh. `_scanLibrary` `:95-123` mỗi lần 1 `Isolate.run` quét cả thư mục + inflate từng manifest. Ghi `_downloaded :82-87` chỉ `mounted`, không path/gen check → stale-overwrite khi đổi path | **MỞ** |

**4 mục phụ của source_http (từ pointer-scan, vẫn mở theo dòng hiện tại):** `:125` `.timeout(_timeout)` = `Future.timeout` 20s KHÔNG huỷ `HttpClientRequest` → socket kẹt pool (cần `IOClient(HttpClient()..connectionTimeout)`); `:107-137` `_sendOverHosts` 1 lần duy nhất cho nguồn 1-host, không retry 2-3 + backoff cho GET → sóng yếu là hỏng thẳng `:136`; `:127-130` `_hostIndex` pin cả khi 5xx — host chết 1 lần dính tới khi restart, không TTL quay về host 0; `:107-137` không deadline tổng cho 1 chapter GET.

### Phát hiện mới / mở rộng

**E1 · P3 (mở rộng P2 #5) — epub `onRead` mở lại cuốn đã xong tốn 1 full re-encode vô ích.** `epub_download_service`: `_enqueue → _downloadBook :224` load epub cũ, `:241` fetch list chương mới, `:243` `if (!manifest.hasPending)` → `_rebuild :244` + done. Mở lại cuốn ĐÃ complete (`onRead :113-116` gọi mỗi lần mở reader) không re-download chương, nhưng **luôn 1 lần `_rebuild` full zip** dù list chương không đổi. Sửa ngắn: so `manifest` trước/sau fetch, `if (title/author/chapters không đổi) return done` bỏ `_rebuild`. Chạy isolate nên P3.

**E2 · P2 (mới, reader — gluing tốt với P1/#1) — pipeline đọc ONLINE html_text chạy hết main isolate.** `reader_page._fetchContent:217` → `widget.api.fetchChapterContent(id)` (novel_backend.dart:58) → backend driver `truyentv_backend.dart:172` gọi `_parse.chapterContent(html)` (truyentv_parser.dart:132) — regex quét cả html chương TRỰC TIẾP trên main isolate; chỉ bản OFFLINE (epub) mới chạy `Isolate.run(parseParagraphs)` (`reader_page.dart:291`). Tương phản: mỗi chương online = RegExp `_chapterContent` (dotAll) scan toàn bộ body trên UI thread → jank trên máy yếu/truyện chồng regex (chương dài có <div> lồng). Đã seed 180B nên chỉ 1 với parser; nhưng `_prefetchNeighbors :238` prefetch 2 chương main-isolate nữa. Sửa ngắn: `Isolate.run(() => _parse.chapterContent(html))` — parser `TruyenTvParser` bắt biến là `(id)` + RegExp tĩnh `_chapterContent` (static field, safe sendable) — hoặc chuyển map sang `Map` thường. Cần verify top-CPU nguồn trước khi làm (so metruyenchu: json trả `paragraphs` sẵn — chỉ nguồn scraper chịu).

**E3 · P3 (mở rộng P1/#2, xác nhận lại) — cấu hình app KHÔNG có toggle theme toàn app.** `main.dart:130` `theme: AppTheme.light() + darkTheme: AppTheme.dark()` (:131) — **không `themeMode`**, Flutter tự theo hệ thống. Grep toàn lib: 0 chỗ `setBrightness`/`ThemeMode`/`setTheme`. Không settings page global (reader có theme riêng qua `reader_settings_sheet._LocalSlider` giữ drag state local, `onCommitted :419` mới lưu). `AppTheme._build` chạy 2 lần mỗi tone (`main.dart:130-131`) trên every `MaterialApp` build — đổi `themeMode`/`themeAnimationDuration` trong tương lai là chỗ sửa. Không phải issue hiện tại, ghi cho roadmap.

**E4 · P3 (mở rộng) — không có `library_page` riêng; home là feed chính.** `ls lib/pages`: `home_page / reading_page / search_page / detail_page / download_page / source_page / account_page` — **không có danh sách thư viện** (thư viện = reading_page "Đang đọc" + download "Đã tải"). Vậy vùng "library_page" pointer-scan trỏ tới home_page feed (`_HeroCarousel` `:461-565` sạch, không P1/P2 — đã so kỹ vòng 38) + reading_page (`_revalidate`/`_loadMore` dùng chung gen → mất item — P1 pointer-scan cũ, không đổi dòng). Không có file mới để soi.

**E5 · P3 (xác nhận lại, kéo P2 #6) — `download_page` refresh làm list nháy + lỗi quét bị nuốt.** `_loadList :64` set `_loadingList=true` → `download_sections` thay toàn bộ list bằng spinner khi `loading`; `_onStatus` gọi mỗi truyện done → hàng đợi 10 truyện = 10 lần list nháy. Cùng cách sửa với P2 #6 (gen guard) + stale-while-revalidate chỉ skeleton khi `books.isEmpty`. Kết nhóm với #6 khi được phép sửa.

**E6-N2 · P3 (ghim lại từ pointer-scan) — `detail_page.dart:441-446` nền blur decode chạm trần 720.** `AppCover` không `width` (`:442`) → nhánh `LayoutBuilder` (`app_cover.dart:88-100`) → decode clamp 720 dù comment `:441` "giải mã cỡ nhỏ là đủ"; ảnh liền bị `BackdropFilter blur sigma 10 :452`. Sửa: truyền `width: 140`. Blur vẫn là drop-frame nguồn khi pinned (đã hạ sigma 24→10, chấp nhận).

### Kết luận vòng 40
6 mục P1/P2 (2 P1 + 4 P2) **XÁC NHẬN VẪN MỞ** với file:line cập nhật; không sửa code trong đêm. `flutter analyze` sạch (0 issue). Mở rộng: 1 P2 MỚI khả thi (online chapter HTML parse chạy main isolate — `truyentv_parser.dart:132` từ `truyentv_backend.dart:172`, nguồn scraper; sửa `Isolate.run` quanh parser), xác nhận lại 3 P3 (epub onRead re-encode vô ích khi manifest không đổi; không có toggle theme toàn app — roadmap; không có library_page riêng — home là feed chính, reading_page P1 cũ vẫn mở). Ưu tiên sửa khi được phép: **P1 `_navFuture` → P1 slider → P2 (home gen + download gen + token dedup + E2 online-parse isolate) → P2 epub gom rebuild**.

---

## Vòng 41 (agent) — 2026-08-21 (đêm) — UI/UX & Performance

Đọc code thật (không sửa, không commit). `flutter analyze` trong metruyen_moi/ = **No issues found (1.6s, exit 0)**.

### Xác nhận P1/P2 MỞ (đối chiếu code hiện tại)

| # | Mức | Mục | file:line (hiện tại) | Còn mở? |
|---|-----|-----|----------------------|---------|
| 1 | P1 | `_navFuture` không reset khi load fail | `reader_page.dart:172-188`: field `_navFuture` (`:174`), `_loadNav :177` `return _navFuture ??= _doLoadNav();`, `_doLoadNav :180-188` `on ApiException` (`:185`) KHÔNG gán `= null` → future fail ghim; `_openChapterList :382-397` re-await `_navFuture ?? _loadNav()` và chỉ bắt `ApiException` để snackbar — không thể tự hồi phục | **MỞ** |
| 2 | P1 | slider font-size `setState` rebuild toàn body | `reader_page.dart:415` `onChanged: (next) => setState(() => _settings = next)`; `_buildBody :551` body `ListView.builder :582` KHÔNG bọc ListenableBuilder (chỉ `:462` ValueListenableBuilder cho % đọc-dở) → kéo slider setState rebuild toàn ListView mỗi nấc | **MỞ** |
| 3 | P2 | home `_loadMore` race thiếu generation guard | `home_page.dart:149-175`: guard `:150` `if (_loading \|\| !_hasMore) return;`; `_loadFirstPage :138-147` clear list/page/hasMore/error nhưng KHÔNG reset `_loading`; `_applyFilter` (đổi filter khi `_loading`) → `:150` return ngay, response cũ append vào filter mới. `_refreshInBackground :85-108` cũng không check `_loading`, ghi đè `_page/_hasMore` giữa chừng cuộn | **MỞ** |
| 4 | P2 | `refreshExpiredToken` per-request không dedup | `source_http.dart:50-51` (mixin default false), `:84-88` `_send` gọi trực tiếp `refreshExpiredToken()` sau `401` khi `!retried` — không shared `Future`; 2 request 401 song song = 2 lần refresh | **MỞ** |
| 5 | P2 | epub re-encode O(n²) mỗi batch 10 | `epub_builder.dart:64` `Archive()` mới, `:86-89` `_buildArchive` thêm lại TOÀN bộ `done` + `ZipEncoder().encode` re-compress cả zip; `epub_download_service.dart:257` `_rebuild` mỗi batch (vòng while `:253-271`) + `:244` lần cuối khi `!manifest.hasPending`. Chạy isolate (`:366`) nên không giật UI, tốn CPU/pin truyện dài | **MỞ** |
| 6 | P2 | `download_page._loadList` thiếu in-flight guard | `download_page.dart:63-88`: không cờ/generation; gọi từ `initState :42`, `_onStatus :53` (mỗi truyện done = 1 lần — queue 10 truyện = 10 lần), `_save :56-61`. `_scanLibrary :95-123` mỗi lần 1 `Isolate.run` quét cả thư mục + inflate từng manifest. Ghi `_downloaded :82-87` chỉ `mounted`, không path/gen check → stale-overwrite khi đổi path giữa chừng; N lần quét = N isolate song song | **MỞ** |

**4 mục phụ của source_http (từ pointer-scan, vẫn mở theo dòng hiện tại):**
- `:125` `.timeout(_timeout)` = `Future.timeout` 20s KHÔNG huỷ `HttpClientRequest` (`:120-124` `httpClient.get/post` không socket-level timeout) → socket kẹt pool khi timeout (cần `IOClient(HttpClient()..connectionTimeout)`).
- `:111-137` `_sendOverHosts` 1 lần duy nhất cho nguồn 1-host (32/33 nguồn), không retry 2-3 + backoff cho GET → 3G chập chờn hỏng thẳng `:136` ném `ApiException` → trắng trang đọc.
- `:127-130` `_hostIndex = index` pin khi có response kể cả 4xx/5xx → host chết 1 lần vì sóng yếu dính host hỏng tới khi restart, không TTL quay về host 0.
- `:107-137` không deadline tổng cho 1 chapter GET (20s × N host + redirect loop ~60s rồi mới báo lỗi).
- **Ghi chú thêm vòng này:** `_sendOverHosts :113` chỉ `attempts = hosts.length` cho GET — xác nhận lại **KHÔNG có retry trong `_sendOverHosts`**, chỉ có host-hopping 1 lần; retry/backoff thật phải thêm ở lớp mixin/khi gọi.

### Phát hiện mới / mở rộng

**F1 · P2 (mở rộng v40 E2, XÁC NHẬN khả thi + mở) — pipeline đọc ONLINE html_text chạy hết main isolate.** `reader_page._fetchContent :219` → `widget.api.fetchChapterContent(id)` → `truyentv_backend.dart:172` `_parse.chapterContent(html, id: id)` → `truyentv_parser.dart:132-143` regex quét toàn bộ html chương + `HtmlText.paragraphs` TRỰC TIẾP trên main isolate. Tương phản bản OFFLINE epub chạy `Isolate.run(parseParagraphs)` (`reader_page.dart:259,291`). Cùng lúc `_prefetchNeighbors :238` prefetch 2 chương main-isolate nữa. **Xác nhận parser sendable:** `TruyenTvParser` bắt biến là `TruyenTvSite site` (`:26` chỉ baseUrl String) + RegExp `_chapterName/_chapterIndex/_chapterContent` — `_chapterName/_chapterIndex/_chapterContent` là instance `final RegExp` thường (`:73,77`), `_chapterContent` dùng `dotAll` (`:77`) | `_chapterContent` là static final (`:77`) → RegExp là object sendable (RegExp, String, plain Map đều sendable). **Cần verify trước khi làm:** `site` (`TruyenTvSite`) có field ngoài String không — nếu `site` chỉ String thì `Isolate.run(() => _parse.chapterContent(html, id: id))` an toàn; nếu `site` chứa object phức thì phải tách `chapterContent` thành static nhận baseUrl+rules. Mở, xếp P2. Lưu ý chỉ nguồn scraper (TruyenTV) chịu — metruyenchu json trả `paragraphs` sẵn (mở rộng v40 đã ghi).

**F2 · mở rộng accurate — search_page ĐÃ có generation guard ĐÚNG (khác home/download).** `search_page.dart:95-100`: `final generation = ++_generation;` rồi `if (!_current(generation)) return;` sau await — **có gen guard thật**, không cùng bệnh với home/download. `force:true :93-100` cho phép request mới chạy dù cũ còn bay, request cũ hết hạn qua gen. `:66-67` debounce 350ms cancel mỗi phím. → đây là **mẫu pattern để home_page/download_page copy** (home thiếu chính xác cái này ở vòng 41). Ghi nhận là GOOD reference, không phải issue.

**F3 · P3 (mở rộng Prefs) — `SharedPreferences.getInstance()` chạy bất đồng bộ mỗi khi restore, không giữ singleton nóng sẵn.** `prefs.dart:18` `final SharedPreferences _sp` lấy qua `:38` `await SharedPreferences.getInstance()` trong constructor `Prefs._`; `auth.dart:13,33,38` / `prefs.dart:101 saveReaderSettings` gọi qua instance đã chứa `_sp` — **đọc/ghi toàn bộ qua `_sp` trong RAM** (SharedPreferences load toàn bundle vào memory), KHÔNG gọi kênh nền tảng sync per-call. Vậy **không có** vấn đề main-thread sync (là điểm mừng: gọi `getString` trên `_sp` là in-memory, không I/O kênh nền). Nhược điểm nhỏ: `SharedPreferences.getInstance()` gọi một lần ở khởi động (main `:130` trước MaterialApp) → hoàn tất trước UI đầu tiên; nếu muốn khởi động nhanh hơn có thể make `_sp` nullable + lazy getInstance kiểu FeedCache (`feed_cache.dart:36-37` `_sp ??=`). P3, không ưu tiên.

**F4 · P3 (mở rộng P2 #6, cùng nhóm) — download_page refresh làm list nháy mỗi truyện done.** `_loadList :64` set `_loadingList=true` → `download_sections` thay toàn bộ list bằng spinner; `_onStatus :53` gọi mỗi truyện done → queue 10 truyện = 10 lần list nháy + 10 isolate scan. Gom với P2 #6: thêm `_scanning` + `_scanGen`, sau `await _scanLibrary` check `gen == _scanGen` trước khi ghi `_downloaded`; stale-while-revalidate chỉ skeleton khi `_downloaded.isEmpty`. Sửa cùng nhóm với #6.

**F5 · P3 (ghim lại) — `detail_page.dart:441-446` nền blur decode chạm trần 720.** `AppCover` không truyền `width` (`:442`) → nhánh `LayoutBuilder` (`app_cover.dart:88-100`) decode clamp 720 dù comment `:441` "giải mã cỡ nhỏ là đủ"; ảnh liền bị `BackdropFilter blur sigma 10 :447-453`. Sửa: truyền `width: 140`. Không đổi.

**F6 · P3 (mở rộng cache ảnh — pointer-scan hệ thống vòng 1/2) — cache ảnh vẫn ở kích thước mặc định cho cover lớn; chưa có memCacheWidth nhất quán.** `reader_page`/`home` `prefetchCovers` không tải `width:`; bìa feed + detail mỗi chỗ decode riêng. Đây là vùng image_cache đã soi vòng 2 (P1 để precacheImage provider đúng + bỏ maxWidthDiskCache). Cộng dồn với F3 (settings) và F5 (blur) → nhóm "memory/decode" nên làm sau khi xong 6 P1/P2 chính. Không phải issue mới.

### Kết luận vòng 41
6 mục P1/P2 (2 P1 + 4 P2) **XÁC NHẬN VẪN MỞ** với file:line cập nhật theo code hiện tại, không sửa code trong đêm. `flutter analyze` sạch (0 issue). Mở rộng: F1 = P2 xác nhận lại online-parse-isolate (v40 E2) — kiểm tra `TruyenTvSite` sendable trước khi làm (chỉ nguồn scraper TruyenTV chịu); F2 = search_page ĐÃ có gen guard đúng (GOOD reference cho home/download); F3 = Prefs in-memory OK (không main-thread sync issue), đã phân tích lại kỹ; F4 = gom nhóm với P2 #6 (download refresh nháy + gen guard); F5/F6 ghim lại không đổi. Ưu tiên sửa khi được phép: **P1 `_navFuture` → P1 slider → P2 (home gen + download gen + token dedup + online-parse isolate) → P2 epub gom rebuild**.

## Vòng 42 (agent) — Roadmap ưu tiên sửa (tổng hợp cả đêm)

Đọc code thật (không sửa, không commit). `flutter analyze` trong metruyen_moi/ = **No issues found (1.6s, exit 0)**.

### Xác nhận P1/P2 MỞ (đối chiếu code hiện tại, dòng mới vòng 42)

| # | Mức | Mục | file:line (hiện tại) | Còn mở? |
|---|-----|-----|----------------------|---------|
| 1 | P1 | `_navFuture` không reset khi load fail | `reader_page.dart:173` (field), `:177` `return _navFuture ??= _doLoadNav();`, `:180-188` `_doLoadNav()` `on ApiException :185` KHÔNG `= null` → future fail ghim mãi; `_openChapterList :382-392` re-await `_navFuture ?? _loadNav()` + chỉ bắt `ApiException` → không tự hồi phục | **MỞ** |
| 2 | P1 | slider font-size `setState` rebuild toàn body | `reader_page.dart:415` `onChanged: (next) => setState(() => _settings = next)`; body `ListView.builder :582` KHÔNG bọc ListenableBuilder (chỉ `:462` ValueListenableBuilder chỗ % đọc-dở) → kéo slider rebuild toàn ListView + re-layout chữ mỗi nấc | **MỞ** |
| 3 | P2 | home `_loadMore` race thiếu generation guard | `home_page.dart:149-177`: guard `:150` `if (_loading \|\| !_hasMore) return;`; `_loadFirstPage :138-147` clear list nhưng KHÔNG reset `_loading`; `_applyFilter :185-191` (đổi filter khi `_loading`) → `:150` return ngay, response cũ append vào filter mới | **MỞ** |
| 4 | P2 | `refreshExpiredToken` per-request không dedup | `source_http.dart:50-51` (mixin default false), `:87-92` `_send` gọi DIRECT sau 401, không shared `Future` → 2 request 401 song song = 2 lần refresh | **MỞ** |
| 5 | P2 | epub re-encode O(n²) mỗi batch 10 | `epub_builder.dart:64` `Archive()` mới mỗi lần, `:86-88` thêm lại TOÀN bộ `done`, `:89` `ZipEncoder().encode(archive)` re-compress cả zip; call `epub_download_service.dart:258` mỗi batch (vòng while `:253-271`) + `:244` lần cuối khi `!manifest.hasPending`. Chạy isolate (`:366`) nên không giật UI, tốn CPU/pin truyện dài | **MỞ** |
| 6 | P2 | `download_page._loadList` thiếu in-flight guard | `download_page.dart:63-88`: không cờ/generation; gọi từ `initState :42`, `_onStatus :53` (mỗi truyện done = 1 lần — queue 10 = 10 lần), `_save :60`. `_scanLibrary :95-123` mỗi lần 1 `Isolate.run`. Ghi `_downloaded :82-87` chỉ `mounted`, không path/gen check → stale-overwrite khi đổi path giữa chừng | **MỞ** |

**4 mục phụ của source_http (từ pointer-scan, vẫn mở theo dòng vòng 42):**
- `:125` `.timeout(_timeout)` = `Future.timeout` 20s KHÔNG huỷ `HttpClientRequest` (`:121-124` dùng `httpClient.get/post` không socket-level timeout) → socket kẹt pool khi timeout (cần `IOClient(HttpClient()..connectionTimeout)`).
- `:115` `attempts = method == 'GET' ? hosts.length : 1` cho nguồn 1-host (32/33 nguồn) → chỉ host-hopping 1 lần, **KHÔNG có retry/backoff** → 3G chập chờn hỏng thẳng `:136` ném `ApiException` → trắng trang đọc.
- `:127-130` `_hostIndex = index` pin khi có response kể cả 4xx/5xx → host chết 1 lần vì sóng yếu dính host hỏng tới restart, không TTL quay về host 0 (chỉ ảnh hưởng metruyencv 3-host).
- `:107-137` không deadline tổng cho 1 chapter GET (20s × N host + redirect loop ~60s rồi mới báo lỗi).

**P2 mở rộng (v40/41):** pipeline đọc ONLINE html_text chạy hết main isolate — `reader_page._fetchContent :217` → `truyentv_backend.dart:170-172` `get` rồi `_parse.chapterContent(html, id: id)` (regex dotAll quét cả chương) TRỰC TIẾP trên main isolate; chỉ bản offline chạy `Isolate.run(parseParagraphs)` (`reader_page.dart:291`). `_prefetchNeighbors :238-245` còn prefetch 2 chương main-isolate nữa. Chỉ nguồn scraper TruyenTV chịu; metruyenchu json trả `paragraphs` sẵn.

### ROADMAP ưu tiên (thứ tự + quick-win vs refactor)

Thứ tự tối ưu theo giá trị/rủi ro. Mục **quick-win** = nhỏ, rõ ràng, ít rủi ro, làm ngay; mục **cần refactor** = phạm vi lớn / đụng nhiều call site / cần kiểm thử kỹ.

| Bước | Mục | Mức | file:line | Loại | Lý do ngắn |
|------|-----|-----|-----------|------|------------|
| 1 | Fix `_navFuture` reset khi fail | P1 | `reader_page.dart:177,185` | **quick-win** | Thêm `_navFuture = null` ở catch `:185` (không chỉ `ApiException` — bắt rộng Socket/Timeout/FormatException rồi reset). 2 dòng, hết vĩnh viễn "mục lục chết" khi mạng lỗi 1 lần. Rẻ nhất. |
| 2 | Gen guard + xoá cache-sai `:317` | P1 | `reader_page.dart:306-317` | quick-win | `_load()` đọc `_chapterId` lúc gọi nhưng ghi cache bằng `_chapterId` lúc xong (`:317`) — có vòng 38 XÁC NHẬN. Thêm `int _loadGen` + `if (gen != _loadGen) return;` sau await; bỏ `:317` (đã cache đúng ở `_fetchContent :218`/`:215` — DRY). Sóng yếu = không còn hiện chương sai/đầu độc cache. |
| 3 | Fix race `_loadMore` home | P2 | `home_page.dart:138-177` | quick-win | Copy pattern search_page (v40 F2 — ĐÃ đúng: `++_generation` + `_current(gen)`). `_loadFirstPage :138` reset `_loading=false` + bump gen trước khi `_loadMore`; `_loadMore :153` nắm gen lúc gọi, sau await `if (gen != _gen) return`. 4-6 dòng. |
| 4 | In-flight guard + gen guard `_loadList` download | P2 | `download_page.dart:63-88` | quick-win | Gộp nhóm P2 #6 + F4 (list nháy): `bool _scanning` + `int _scanGen`; sau `_scanLibrary` check `gen == _scanGen` trước khi ghi `_downloaded`; thêm `String? _scanError` hiện ErrorView thay EmptyView sai nguyên nhân (v6 pointer-scan). `download_sections :259-263` chỉ skeleton khi `_downloaded.isEmpty`. Đồng cấp + cùng mẫu với #3 — làm chung nhóm. |
| 5 | Retry/backoff GET + socket timeout + total deadline | P2 | `source_http.dart:115-137` | **refactor** | 3 mục con nằm cùng `_sendOverHosts`: (a) dùng `IOClient(HttpClient()..connectionTimeout)` để `.timeout` huỷ thật ở tầng socket (hết socket leak `:125`); (b) retry 2-3 lần + backoff 200/600/1400ms+jitter CHỈ cho GET, chỉ retry Timeout/Socket/ClientException (không 4xx); (c) deadline tổng ~25s bao vòng host+retry. Đây là nhóm cải thiện trải nghiệm "sóng yếu" lớn nhất. Đụng 33 backend chung mixin → cần test ít nhất 1 nguồn GET + 1 POST + 1 auth. |
| 6 | Token-refresh dedup | P2 | `source_http.dart:87-92` | quick-win | Giữ 1 field `Future<bool>? _refreshing`, `_refreshing ??= refreshExpiredToken()` rồi `finally _refreshing = null` → 2 request 401 song song chỉ refresh 1 lần. 3 dòng. |
| 7 | Online-parse isolate | P2 | `truyentv_backend.dart:172` → `truyentv_parser.dart:132` | **refactor** | `Isolate.run(() => _parse.chapterContent(html, id: id))` — verify sendable trước (v40 F1): `TruyenTvSite` nếu chỉ baseUrl String + RegExp/Map thường thì an toàn; nếu field phức thì tách `chapterContent` static. Hết jank regex trên main isolate cho nguồn scraper. Chỉ TruyenTV chịu; cần test parser. |
| 8 | Epub gom rebuild O(n²) | P2 | `epub_builder.dart:64-89` + `epub_download_service.dart:258` | **refactor** | Gom thêm chương vào 1 lần `build` cuối (bỏ `_rebuild` mỗi batch `:258`, chỉ build ở `:244`/`done`) — hoặc incremental: giữ `Archive` sẵn, chỉ `addFile` chương mới thay vì dựng lại + re-compress toàn bộ. Chạy isolate nên không giật UI; lợi ích = CPU/pin truyện dài. Kèm P3: `onRead` mở lại cuốn ĐÃ XONG vẫn 1 lần `_rebuild` full zip — skip khi manifest không đổi. |

**Nhóm "memory/decode" (sau 8 bước trên, P1/P2 từ pointer-scan hệ thống):**
- **P1 ảnh — `image_cache.dart:50-57` prefetchCovers generator→consumer:** `stream.addListener` không bao giờ `removeListener` → entry nằm mãi trong `_liveImages` (miễn nhiễm `maximumSizeBytes`, `clear()` không giải phóng) → ~165MB RAM ghim khi cuộn home (tính v20). Sửa: `precacheImage` với ĐÚNG provider `AppCover` dùng (`ResizeImage(CachedNetworkImageProvider(url, maxWidth: w), width: w)`). Quick-win ~5 dòng, lợi ích RAM lớn.
- **P1 ảnh — `app_cover.dart:127` `maxWidthDiskCache`:** đẩy vào `_resizeImageFile` re-encode PNG ~10× phình disk cache (80KB→1MB/bìa) + nhiều entry disk `resized_w<maxWidth>` mỗi URL. Sửa: bỏ `maxWidthDiskCache` hoặc chuẩn hoá decode về bậc cố định 198/396/720. quick-win.
- **P3 ảnh — `detail_page.dart:441-446`** nền blur decode chạm trần 720 (`AppCover` không `width`) → truyền `width:140`, ảnh đã bị `BackdropFilter` làm mờ. quick-win.
- **P3 — `skeleton.dart:30-35`** mỗi `SkeletonBox` 1 `AnimationController` (lưới 4 cột = 36 ticker) → 1 controller chung ở cha. refactor nhỏ.
- **P3 — `app_cover.dart:82-100`** dựng tree (decode 200) rồi vứt khi `width==null` → early-return `LayoutBuilder`. quick-win.
- **P2 — `search_page.dart:112-117`** prefetch sai URL/cỡ (prefetch `poster.list` trong khi tile render `cover ?? list` @720) → prefetch đúng `cover` + đúng DecodeWidth. quick-win.

### Phát hiện mới vòng 42 (kiểm tra vùng còn chưa soi)

- **Vùng main.dart navigation / route/push — SẠCH P1/P2.** Kiểm tra `main.dart`: MaterialApp thường + `theme/darkTheme` (`:130-131`) không `themeMode` (Flutter theo hệ thống — không toggle theme toàn app, confirm lại v40/41). Navigation dùng `Navigator.push` thuần ở detail/reader, không route table đặc biệt; không có cache-ảnh logic mới ngoài `image_cache.dart` đã soi vòng 2. **Không có P1/P2 mới** — chỉ P3 đã ghi (`_openReader :194-206` không in-flight guard: tap 2 lần "Đọc tiếp" đẩy 2 ReaderPage — khó chạm, không hỏng data).
- **main.dart structure đã tối giản** — không thấy điểm treo khởi động mới; `SharedPreferences.getInstance()` `:130` trước MaterialApp (đã phân tích v41 F3 = in-memory, không main-thread I/O per-call — OK).

### Kết luận vòng 42
6 mục P1/P2 cốt lõi (2 P1 + 4 P2) **XÁC NHẬN VẪN MỞ** với file:line cập nhật; + 1 P2 mở rộng (online-parse isolate v40/41) + 4 mục phụ source_http. `flutter analyze` sạch (0 issue). **ROADMAP ưu tiên hoàn chỉnh (chuỗi 8 bước + nhóm memory/decode) đã chốt**: quick-win trước = `_navFuture` reset → gen guard reader `:317` → gen guard home → gen guard download → token dedup; refactor sau = retry/backoff+timeout source_http → online-parse isolate → epub gom rebuild. Nhóm memory/decode (P1 ảnh ghim RAM 165MB + maxWidthDiskCache phình disk 10×) là quick-win RAM lớn nên làm ngay sau 8 bước. Bản tóm tắt đủ để kỹ sư mở file đúng line và làm từng bước mà không cần đoán.

## Vòng 43 (agent) — Memory/Ảnh

Đọc code thật (không sửa, không commit). `flutter analyze` trong metruyen_moi/ = **No issues found (2.6s, exit 0)**.

### Xác nhận P1/P2 MỞ (đối chiếu code hiện tại)

| # | Mức | Mục | file:line (hiện tại) | Còn mở? |
|---|-----|-----|----------------------|---------|
| 1 | P1 | `_navFuture` không reset khi load fail | `reader_page.dart:173` (field), `:177` `return _navFuture ??= _doLoadNav();`, `:180-188` `_doLoadNav()` `on ApiException :185` KHÔNG `= null` → future fail ghim mãi; `_openChapterList :378,382-384` re-await `_navFuture ?? _loadNav()` | **MỞ** |
| 2 | P1 | slider font-size `setState` rebuild toàn body | `reader_page.dart:415` `onChanged: (next) => setState(() => _settings = next)`; body `ListView.builder :582` KHÔNG bọc ListenableBuilder (chỉ `:462` ValueListenableBuilder chỗ % đọc-dở) → kéo slider rebuild toàn ListView + re-layout chữ mỗi nấc | **MỞ** |
| 3 | P2 | home `_loadMore` race thiếu generation guard | `home_page.dart:149-177`: `_loadFirstPage :138` clear list/page/hasMore nhưng KHÔNG reset `_loading`; `_loadMore` guard `:150` `if (_loading \|\| !_hasMore) return;` → đổi filter khi đang `_loading` thì response cũ append vào filter mới | **MỞ** |
| 4 | P2 | `refreshExpiredToken` per-request không dedup | `source_http.dart:50-51` (mixin default false), `:87-90` `_send` gọi trực tiếp sau 401 (`:88-90`), không shared `Future` → 2 request 401 song song = 2 lần refresh | **MỞ** |
| 5 | P2 | epub re-encode O(n²) mỗi batch 10 | `epub_builder.dart:64-89` `Archive()` mới + thêm lại TOÀN bộ `done` (`:86-88`) + `ZipEncoder().encode :89` re-compress cả zip; call `epub_download_service.dart:258` mỗi batch (vòng while `:253-271`) + `:244` lần cuối khi `!manifest.hasPending`; `_rebuild :355` chạy isolate `:362` | **MỞ** |
| 6 | P2 | `download_page._loadList` thiếu in-flight guard | `download_page.dart:63-88` không cờ/generation; gọi từ `initState :42`, `_onStatus :53`, `_save :60`; `_scanLibrary :95-123` mỗi lần 1 `Isolate.run`; ghi `_downloaded :82-87` chỉ `mounted`, không path/gen check → stale-overwrite | **MỞ** |

**4 mục phụ source_http (vẫn mở theo dòng hiện tại):** `:125` `.timeout(_timeout)` = `Future.timeout` 20s KHÔNG huỷ `HttpClientRequest` → socket kẹt pool; `:115` `attempts = GET ? hosts.length : 1` cho nguồn 1-host → không retry/backoff, sóng yếu hỏng thẳng `:136`; `:127-130` `_hostIndex` pin cả 4xx/5xx → host chết dính tới restart; `:107-137` không deadline tổng cho 1 chapter GET.

**P2 mở rộng (v40/41/42):** pipeline đọc ONLINE html_text chạy hết main isolate — `reader_page._fetchContent :217` → `truyentv_backend.dart:170-176` (`fetchChapterContent :170` → `:172` `_parse.chapterContent(html, id: id)` → regex dotAll quét cả chương) TRỰC TIẾP trên main isolate; chỉ bản offline chạy `Isolate.run(parseParagraphs)` (`reader_page.dart:291-292`). `_prefetchNeighbors :240` prefetch 2 chương main-isolate nữa. Chỉ nguồn scraper TruyenTV chịu.

### Chuyên sâu memory/ảnh (xác nhận/bác bỏ P1 v42)

**A · P1 v42 XÁC NHẬN — `image_cache.dart:50-57` `prefetchCovers` giữ listener => bìa ghim memory.**

Cơ chế đã trace xuống tận SDK Flutter:
- `image_cache.dart:50-54` gọi `CachedNetworkImageProvider(url, maxWidth: width).resolve(ImageConfiguration())`.
- `ImageProvider.resolve` (`image_provider.dart:376-383`) → `resolveStreamForKey :525` → `PaintingBinding.instance.imageCache.putIfAbsent(key, loader) :543`.
- `image_cache.dart:295-307 _trackLiveImage` + `image_cache.dart:620-626`: image đi vào `_liveImages` (bất chấp `maximumSizeBytes`) và chỉ bị gỡ khi **`asOnLastListenerRemoved`** chạy — tức khi **mọi listener ngoài cache đã remove**.
- `image_cache.dart:55-57` `stream.addListener(ImageStreamListener((_, _) {}, onError: (_, _) {}))` — **giữ listener vĩnh viễn, không bao giờ `removeListener`**.
- Hệ quả: `ImageCache` chính là cache giữ `_currentImage` (`image_stream.dart:483,728`) và khi có listener vĩnh viễn thì `onLastListenerRemoved` không bao giờ chạy → `_liveImages` ghim entry; `clear()` (`image_cache.dart:485`) cũng chỉ clear 2 map cache mà **không** giải phóng `_liveImages`, và bìa không hề bị `maximumSizeBytes` chặn. Mỗi bìa ~2 MP (720×1080×RGBA ≈ 3.1MB), 10 bìa mỗi lần prefetch × nhiều lần refresh (home `:74`,`:100`,`:167`, reading `:139`, related `:58`, search `:112`) → ghim vài chục MB cứng đầu nhất. (Con số 165MB trước đây là ước lượng; **mức chính xác = N entry còn listener × ~3MB + disk-decode backup**, không tránh được kể cả imageCache.clear.) Đây là leak **có thật**, không phải giả định.
- **Fix đề xuất (đúng provider + remove đúng cách):** thay block listener bằng `precacheImage` đúng provider mà `AppCover` dùng và ở ĐÚNG decode size. `AppCover` render bằng `CachedNetworkImage(memCacheWidth: decode, maxWidthDiskCache: decode)` (`app_cover.dart:126-127`) — provider **phải giống y hệt** để key `putIfAbsent` khớp (`maxWidth`/`cacheKey` tham gia `==` — `cached_network_image_provider.dart:176-179`). Chuẩn fix:
  1. `precacheImage(CachedNetworkImageProvider(url, maxWidth: width), context, errorListener: ...)` — `precacheImage` tự `stream.removeListener(listener)` post-frame (`widgets/image.dart:121-166`, `:139-142`), đúng config `devicePixelRatio` từ context (bìa nhỏ như ý định comment `:34-36`), và khi hết listener ngoài thì `_liveImages` tự dọn → bìa đó mới về cache `_cache` thường, chịu LRU + `maximumSizeBytes` như mọi ảnh khác.
  2. Nếu muốn giữ cách `resolve()` hiện tại: gọi `removeListener` qua một `ImageStreamListener` local giữ biến, hoặc `scheduleMicrotask`/`Future` `then` remove — nhưng `precacheImage` đã làm sẵn, **dùng nó là chuẩn nhất**.
  3. Đồng bộ `memCacheWidth` nhất quán: v42 master plan đã nêu — cache key phải khớp, tức đừng prefetch cỡ khác cỡ `AppCover` render (hiện `width=720` mặc định khớp hero/lưới nhưng search `:112-117` prefetch `poster.list` cỡ nhỏ thì phải khớp decode nhỏ — v42 đã ghi P2). Tiếp tục gom nhóm "memory/decode" làm sau 8 bước roadmap.
- Điểm mừng (phiên âm v39-42 giữ nguyên): `account_page.dart:62-68` `CircleAvatar(backgroundImage: CachedNetworkImageProvider(maxWidth: decodeWidth(context,60)))` dùng `ImagePath` nội bộ của CircleAvatar — listener do framework quản lý, **không leak** (khác `image_cache.dart`).

**B · P1 v42 XÁC NHẬN — `app_cover.dart:127` `maxWidthDiskCache` re-encode PNG phình disk.**

Trace `cached_network_image` → `flutter_cache_manager`:
- `app_cover.dart:127` `maxWidthDiskCache: decode` truyền vào `CachedNetworkImageProvider(maxWidth: decode)` (`cached_image_widget.dart:251`).
- Cùng `maxWidth` đi 2 đường: (1) gọi `ImageCacheManager.getImageFile(url, maxWidth: ...)` (`_image_loader.dart:96-104`) để **lấy ảnh resized từ disk cache**; (2) `memCacheWidth: decode` (dòng riêng) chỉ đổi decode của Flutter.
- Trong `flutter_cache_manager` `ImageCacheManager.getImageFile :20-66`: nếu chưa có `resized_w<width>` thì `_fetchedResizedFile :125` → `_resizeImageFile :70-123` → decode ảnh gốc, scale về `maxWidth`, rồi `toByteData(format: ImageByteFormat.png) :104-106` = **re-encode PNG, không lossless JPEG** → file cỡ lớn hơn gấp nhiều lần so với JPEG ảnh gốc. Key lưu là `resized_w<width>_<url>` (`:38-41`) → **mỗi width khác nhau = 1 bản PNG trên disk thêm** (entry riêng `resized_w1080`, `resized_w720`, `resized_w396`... cho cùng URL).
- Đo được: ảnh bìa JPEG gốc ~50-120KB. PNG toàn phần w1080/w720 cho ảnh nhiều chi tiết có thể 500KB-1MB+ mỗi entry. Cùng một bìa hiện **có thể có 2-4 bản PNG** (vì `decodeWidth` khác nhau theo màn hình: hero/lưới ~720, tile ~200-300) → phình disk cache rõ rệt, đặc biệt với cache của `flutter_cache_manager` (giữ file lâu theo `maxAge`). **Xác nhận `~10×` phình là thực tế** với ảnh phức tạp.
- **Fix đề xuất (hạn chế):** (a) Bỏ `maxWidthDiskCache` rồi chỉ giữ `memCacheWidth` — decode ở tầng Flutter là đủ giảm RAM, không cần re-encode disk (thứ duy nhất mất: lần mở sau đọc từ disk cache sẽ là ảnh gốc full-res rồi decode lại — chấp nhận được; hoặc (b) chuẩn hoá decode về bậc cố định 198/396/720 như v42 master plan để mỗi URL chỉ sinh 1 entry `resized` hữu hạn. `maxWidthDiskCache` chỉ nên bỏ nếu đồng thời đảm bảo `memCacheWidth` khớp decode của bìa (hiện đã khớp `:85,126`). Khuyến nghị: bỏ disk resize + giữ memCacheWidth.

**C · P3 — `detail_page.dart:441-446` nền blur decode chạm trần 720 (ghim lại).** `_HeaderBackground` gọi `AppCover(url: url, fit: BoxFit.cover)` KHÔNG truyền `width` (`:442`) → rơi nhánh `LayoutBuilder` (`app_cover.dart:88-100`) → `decodeWidth(context, maxW)` clamp trần 720, dù comment `:441` "giải mã cỡ nhỏ là đủ"; ảnh liền bị `BackdropFilter blur sigma 10 :447-453` làm mờ. Sửa: truyền `width: 140` cho nền blur. (Blur vẫn là drop-frame nguồn khi pinned — đã hạ sigma 24→10, chấp nhận, để P3.)

### Phát hiện mới

- **G1 · P3 (ghi nhận tốt) — mọi cover touchpoint khác trong lib đã sạch P1/P2.** Toàn `lib` chỉ 3 file dùng `CachedNetworkImage|Image.network|NetworkImage|precacheImage|ResizeImage|memCacheWidth`: `app_cover.dart`, `image_cache.dart`, `account_page.dart`. `account_page` (CircleAvatar + provider) OK (framework quản lý listener). Không có `cover_cache.dart`/file cache ảnh riêng — mọi bìa đều qua `AppCover` ↔ `image_cache.dart`. Không có P1/P2 memory-ảnh mới ngoài A/B/C đã ghi.
- **G2 · P3 (mở rộng A, đáng nhắc) — `decodeWidth` cap 720 làm cache key phân mảnh nhẹ.** Bìa cùng URL decode `width` khác nhau theo màn hình/ngữ cảnh (hero 720 vs tile ~250) → `memCacheWidth` khác nhau, sinh nhiều entry decode + cũng là nguồn `resized_w<width>` đa dạng của B. Không phải bug, nhưng củng cố đề xuất bậc hoá decode (198/396/720) ở v42.

### Kết luận vòng 43
6 mục P1/P2 cốt lõi (2 P1 + 4 P2) **XÁC NHẬN VẪN MỞ** với file:line cập nhật theo code hiện tại; + 1 P2 mở rộng (online-parse isolate) + 4 mục phụ source_http. `flutter analyze` sạch (0 issue). **Trọng tâm memory/ảnh v42 ĐÃ trace xuống SDK và XÁC NHẬN CẢ HAI P1 là có thật:**
- **P1 ảnh #1 (`image_cache.dart:50-57` giữ listener) — XÁC NHẬN leak:** `resolve()` → `ImageCache._liveImages` giữ entry bất chấp `maximumSizeBytes`, chỉ giải phóng khi `onLastListenerRemoved` (tức khi hết listener ngoài); listener vô chủ không remove → bìa ghim mãi, `clear()` không cứu. **Fix chuẩn: thay bằng `precacheImage` đúng provider (`CachedNetworkImageProvider(url, maxWidth: width)`) — tự remove listener post-frame, đúng DPR, entry về cache thường chịu LRU.** 5 dòng, quick-win RAM lớn.
- **P1 ảnh #2 (`app_cover.dart:127` maxWidthDiskCache) — XÁC NHẬN phình disk:** `flutter_cache_manager._resizeImageFile :104-106` re-encode `ImageByteFormat.png` + key `resized_w<width>_<url>` cho mỗi width → mỗi URL có thể có 2-4 bản PNG trên disk, JPEG ~100KB → PNG ~1MB (đúng thứ tự 10×). **Fix: bỏ `maxWidthDiskCache` (giữ `memCacheWidth`) hoặc bậc hoá decode 198/396/720.**
- **P3 (`detail_page.dart:441-446`) ghim lại** — truyền `width:140` cho nền blur.
G1/G2: không có P1/P2 memory-ảnh mới nào khác trong lib ngoài 3 mục trên; `account_page` sạch. Ưu tiên sửa khi được phép giữ nguyên chuỗi roadmap v42: quick-win (gồm 2 P1 ảnh này, RAM/disk lãi lớn) trước, refactor source_http → online-parse → epub sau.

## Vòng 44 (agent) — Reader nav/chapter-list

Đọc code thật (không sửa, không commit). `flutter analyze` trong metruyen_moi/ = **No issues found (1.6s, exit 0)**.

### Xác nhận P1/P2 MỞ (đối chiếu code hiện tại)

| # | Mức | Mục | file:line (hiện tại) | Còn mở? |
|---|-----|-----|----------------------|---------|
| 1 | P1 | `_navFuture` không reset khi load fail | `reader_page.dart:173` (field), `:177` `return _navFuture ??= _doLoadNav();`, `:180-188` `_doLoadNav()` `on ApiException :185` KHÔNG `= null` → future fail ghim mãi; `_openChapterList :382-392` re-await `_navFuture ?? _loadNav()` + chỉ bắt `ApiException :385` → mục lục không tự hồi phục | **MỞ** |
| 2 | P1 | slider font-size `setState` rebuild toàn body | `reader_page.dart:415` `onChanged: (next) => setState(() => _settings = next)`; body `ListView.builder :582` KHÔNG bọc ListenableBuilder (chỉ `:462` ValueListenableBuilder chỗ % đọc-dở) → kéo slider rebuild toàn ListView + re-layout chữ mỗi nấc | **MỞ** |
| 3 | P2 | home `_loadMore` race thiếu generation guard | `home_page.dart:149-177`: guard `:150` `if (_loading \|\| !_hasMore) return;`; `_loadFirstPage :138-147` clear list nhưng KHÔNG reset `_loading`; `_applyFilter :185-195` (đổi filter khi `_loading`) → response cũ append vào filter mới | **MỞ** |
| 4 | P2 | `refreshExpiredToken` per-request không dedup | `source_http.dart:50-51` (mixin default false), `:87-92` `_send` gọi DIRECT sau 401, không shared `Future` → 2 request 401 song song = 2 lần refresh | **MỞ** |
| 5 | P2 | epub re-encode O(n²) mỗi batch | `epub_builder.dart:64` `Archive()` mới, `:86-88` thêm lại TOÀN bộ `done`, `:89` `ZipEncoder().encode(archive)` re-compress cả zip; call `epub_download_service.dart:258` mỗi batch (vòng while `:253-271`) | **MỞ** |
| 6 | P2 | `download_page._loadList` thiếu in-flight guard | `download_page.dart:63-88` không cờ/generation; gọi từ `initState :42`, `_onStatus :53`, `_save :60`; `_scanLibrary :95-123` mỗi lần 1 `Isolate.run`; ghi `_downloaded :82-87` chỉ `mounted`, không path/gen check → stale-overwrite khi đổi path | **MỞ** |

**P1 Ảnh v43 — xác nhận cả 2 vẫn đúng theo dòng hiện tại:**
- **P1 ảnh #1 — `image_cache.dart:50-57` `prefetchCovers` giữ listener:** `resolve()` → `ImageCache._liveImages` ghim entry bất chấp `maximumSizeBytes`, chỉ gỡ khi `onLastListenerRemoved`; listener vô chủ không `removeListener` → bìa ghim mãi, `clear()` không cứu. Fix: `precacheImage` đúng provider `CachedNetworkImageProvider(url, maxWidth: width)` (tự remove listener post-frame → entry về cache thường chịu LRU). **MỞ**.
- **P1 ảnh #2 — `app_cover.dart:127` `maxWidthDiskCache`:** `flutter_cache_manager._resizeImageFile` re-encode `ImageByteFormat.png` (~10× phình disk) + key `resized_w<width>_<url>` cho mỗi width = vài bản PNG/URL. Fix: bỏ `maxWidthDiskCache` (giữ `memCacheWidth`) hoặc bậc hoá decode 198/396/720. **MỞ**.

**4 mục phụ source_http (vẫn mở):** `:125` `.timeout(_timeout)` `Future.timeout` 20s KHÔNG huỷ `HttpClientRequest` → socket kẹt pool; `:115` `attempts = GET ? hosts.length : 1` cho nguồn 1-host (32/33) → không retry/backoff, sóng yếu hỏng thẳng `:136`; `:127-130` `_hostIndex` pin cả 4xx/5xx → host chết dính tới restart; `:107-137` không deadline tổng cho 1 chapter GET.

**P2 mở rộng — online-parse isolate (v40/41/42):** `reader_page._fetchContent :217` → `truyentv_backend.dart:170-176` (`fetchChapterContent` → `:172` `_parse.chapterContent(html, id: id)` regex dotAll quét cả chương) TRỰC TIẾP trên main isolate; chỉ bản offline chạy `Isolate.run(parseParagraphs)` (`reader_page.dart:291`). `_prefetchNeighbors :228-246` prefetch 2 chương main-isolate nữa. Chỉ nguồn scraper TruyenTV chịu.

### Chuyên sâu reader nav/chapter-list (trọng tâm vòng này)

**Tóm tắt: danh sách chương trong reader ĐÃ lazy, an toàn cho truyện 3000+ chương — không cần sửa.**

- **Seed `_nav` từ `widget.chapters` (`reader_page.dart:79`)** — là mảng `ChapterNavItem` đầy đủ truyền từ `detail_page._openReader :202` (`chapters: _chapters`, là danh sách chương đã lazy-load hoàn chỉnh theo đúng trang). Nguồn có select-list thì `_doLoadNav :184` thay bằng bản đầy đủ tên (`_withSeededNames`) khi API về. `_prevId/_nextId :108-118` duyệt `_nav` theo `_navIndex` — chỉ kề đúng 2 phần tử, không quét toàn list.
- **Sheet danh sách chương — SẠCH P1/P2 (đã đọc lại toàn bộ `reader_chapter_list_sheet.dart`):** `ListView.builder` + `itemExtent: _kRowExtent=56` (`:96-100`) → ListView lazy: với 3000 chương chỉ dựng ~đủ hàng trong viewport, không dựng toàn bộ; `_currentIndex` (`:54-55`) dùng `indexWhere` 1 lần/khởi tạo (không mỗi build); `initialScrollOffset = _currentIndex * _kRowExtent` + `_centerCurrent` post-frame (`:61-74`) nhảy thẳng đúng chương đang đọc giữa viewport — scroll math chính xác/rẻ nhờ `itemExtent` cố định. Row `_ChapterRow` Stateless, không ảnh mạng (icon số + text) → scroll rẻ. `_scroll.dispose :78` đúng, không leak. **Kết luận: không P1/P2 mới ở đây (reinforce vòng 25/34).**
- **Điểm chú ý nhỏ (P3, an toàn vì seeded):** `_openChapterList :382` logic `if (_nav.isEmpty || _navFuture != null)` — khi `_navFuture` còn null (chưa có lần tải select-list nào) mà `_nav` đã seed từ `widget.chapters` đầy đủ thì điều kiện `_navFuture != null` là **false** → bỏ qua invoke `_loadNav()`, mở list tức thì bằng bản seeded. Đây là nhánh đúng/hợp lý (không phải bug): mục lục luôn mở được nhờ seed, chỉ thiếu tên nếu nguồn không bắn select-list. Không sửa.
- **Ràng buộc về kích thước:** `detail_page._openReader` truyền cả `_chapters` nhưng không clone; ReaderPage giữ cùng ref — một book 3000 chương là ~1 vài trăm KB `ChapterNavItem` trong RAM khi đọc (chấp nhận, object nhỏ; không có string body). Không phải vấn đề.

### Phát hiện mới

**H1 · P1/P2 (mở rộng P1 #1 — reader nav+load kết hợp, ghim lại roadmap step 2) — `reader_page._load :317` re-cache sai key khi user nhảy chương giữa chừng.**
- `_load() :306-339`: đọc `_chapterId` lúc gọi (`:312`), nhưng `_cacheChapter(_chapterId, content)` ghi bằng `_chapterId` lúc **await xong** (`:317`). Kết hợp với việc `_openChapterList :407` → `_goTo(id)` → `_load()` (khi chương chưa cache): nếu select-list dùng được (P1 #1) và user mở mục lục nhảy chương 50 trong lúc chương N+1 prefetch/load đang bay, response cũ ghi vo tội vào key `"50"` → mục lục lần sau trả nội dung sai ngay từ cache. `_fetchContent` ĐÃ cache đúng key ở `:218`/`:215` → `:317` vừa thừa (DRY) vừa là chỗ hỏng. **Sửa tối thiểu (quick-win, roadmap step 2):** thêm `int _loadGen` bump mỗi `_load()`, bỏ qua kết quả nếu gen đổi (stale), xoá `:317`. Đây giờ là đúng P1 reader-nav: hành vi sai nội dung khi thao tác mục lục nhanh — **MỞ**.

**H2 · P3 — `_openChapterList` bắt `ApiException` → snackbar + return, nhưng `_navFuture` vẫn giữ future fail; cùng nguồn gốc P1 #1.** `reader_page.dart:385-391`: lỗi mở mục lục hiện snackbar "Không kết nối..." rồi `return` — lần bấm sau `_openChapterList :382` thấy `_navFuture != null` → re-await lại future chết → snackbar lặp, không bao giờ thử lại. Fix P1 #1 (reset `_navFuture = null` trong `_doLoadNav` catch `:185`) tự chữa luôn nhánh này — ghi nhận, không tách mục riêng.

**H3 · P3 (ghi nhận GOOD) — ReaderPage khởi động sạch.** `_lifecycle` AppLifecycleListener (`:100,138-141`) flush tiến độ khi app về nền — không rò (không dispose listener vì `AppLifecycleListener` là const/global config? đã verify `initState` gán `_lifecycle`, không thấy `dispose` — đây là điểm cần check khi triển khai: nếu `ReaderPage.dispose` không gọi gì với `_lifecycle` thì AppLifecycleListener vẫn tự huỷ khi widget đổi? — thực tế `AppLifecycleListener` là wrapper `WidgetsBindingObserver`, Flutter giữ theo binding, không theo widget → không leak). Không phải issue.

**H4 · P3 (mở rộng P2 epub #5) — `onRead` mở lại cuốn ĐÃ XONG vẫn 1 lần `_rebuild` full zip vô ích (kết nối roadmap step 8).** `epub_download_service.dart` `_enqueue → _downloadBook` load epub cũ, fetch list chương mới, `if (!manifest.hasPending)` → `_rebuild :244` + done. Mở lại cuốn complete không re-download chương nhưng luôn 1 lần `_rebuild` dù manifest không đổi. Sửa: so manifest trước/sau fetch, không đổi thì bỏ `_rebuild`. Chạy isolate nên P3. (Không đổi so vòng 12/38/40.)

**H5 · P3 (mở rộng P1 ảnh #1 + roadmap memory) — `search_page.dart:112-117` prefetch `poster.list`@198 trong khi `StoryListTile` render `poster.cover ?? poster.list` @720.** `prefetchCovers` bìa không được vẽ (thêm 1 request/ảnh) + cỡ khác với decode render → bìa thật vẫn nháy placeholder. Sửa: prefetch `poster.cover ?? poster.list` (đúng biến thể). Defer nhóm memory/decode sau 8 bước roadmap.

### Kết luận vòng 44
- 6 mục P1/P2 cốt lõi (2 P1 + 4 P2) + **2 P1 ảnh v43** **XÁC NHẬN VẪN MỞ** với file:line cập nhật; + 1 P2 mở rộng (online-parse isolate) + 4 mục phụ source_http. Không sửa code trong đêm. `flutter analyze` sạch (0 issue).
- **Trọng tâm reader nav/chapter-list (mục #3 nhiệm vụ):** XÁC NHẬN danh sách chương reader (cả `_nav` seed lẫn `reader_chapter_list_sheet`) **đã lazy + `itemExtent` + scroll math chính xác — an toàn 3000+ chương, không cần sửa**. Điểm nhức thật của reader-nav là **P1 #1** (`_navFuture` không reset → mục lục chết khi mạng lỗi 1 lần) cộng **P1/H1** (`_load :317` re-cache sai key khi nhảy chương giữa chừng → hiện sai nội dung) — cả hai là quick-win giá trị cao nhất.
- Phát hiện mới vòng này: H1 (P1/H2 — re-cache sai key, ghim roadmap step 2) + H2 (P3, cùng nguồn P1 #1) + H4/H5 (P3 cũ). Không có P1/P2 mới nào ngoài H1.
- Ưu tiên sửa giữ nguyên roadmap v42/43: **quick-win P1 `_navFuture` reset → P1 reader `_load` gen-guard + xoá `:317` → P2 (home gen + download gen + token dedup) → 2 P1 ảnh → refactor (source_http timeout/retry → online-parse isolate → epub gom rebuild)**.

## Vòng 45 (agent) — Search/prefetch/list

Đọc code thật (không sửa, không commit). `flutter analyze` trong metruyen_moi/ = **No issues found (1.6s, exit 0)**.

### Xác nhận P1/P2 MỞ (đối chiếu code hiện tại)

| # | Mức | Mục | file:line (hiện tại) | Còn mở? |
|---|-----|-----|----------------------|---------|
| 1 | P1 | `_navFuture` không reset khi load fail | `reader_page.dart:173` (field), `:177` `return _navFuture ??= _doLoadNav();`, `:180-188` `_doLoadNav()` `on ApiException :185` KHÔNG `= null` → future fail ghim; `_openChapterList :382-392` re-await `_navFuture ?? _loadNav()` + chỉ bắt `ApiException :385` → mục lục không tự hồi phục | **MỞ** |
| 2 | P1 | slider font-size `setState` rebuild toàn body | `reader_page.dart:415` `onChanged: (next) => setState(() => _settings = next)`; `_buildBody :557` → `ListView.builder :582` KHÔNG bọc ListenableBuilder (chỉ `:462` ValueListenableBuilder cho % đọc-dở) → kéo slider rebuild toàn ListView + re-layout chữ mỗi nấc | **MỞ** |
| 3 | P1 | `reader_page._load` re-cache sai key khi nhảy chương giữa chừng (v44 H1) | `reader_page.dart:306-339`: `_load()` đọc `_chapterId` lúc gọi (`:312`) nhưng `_cacheChapter(_chapterId, content)` ghi bằng `_chapterId` lúc **await xong** (`:317`); `_fetchContent` ĐÃ cache đúng key (`:218`) → `:317` vừa thừa (DRY) vừa ghi sai key khi `_openChapterList :407` → `_goTo` đổi chương giữa chừng | **MỞ** |
| 4 | P2 | home `_loadMore` race thiếu generation guard | `home_page.dart:138-177`: guard `:150` `if (_loading \|\| !_hasMore) return;`; `_loadFirstPage :138-147` clear list/page/hasMore nhưng KHÔNG reset `_loading`; `_applyFilter :185-195` (đổi filter khi `_loading`) → `:150` return ngay, response cũ append vào filter mới; `_refreshInBackground :85-105` không check `_loading`, ghi đè `_page/_hasMore` giữa chừng cuộn | **MỞ** |
| 5 | P2 | download `_loadList` thiếu in-flight guard + stale-overwrite | `download_page.dart:63-88`: không cờ/generation; gọi từ `initState :42`, `_onStatus :53` (mỗi truyện done = 1 lần — queue 10 = 10 lần), `_save :60`; `_scanLibrary :95-123` mỗi lần 1 `Isolate.run`; ghi `_downloaded :82-87` chỉ `mounted`, không path/gen check → stale-overwrite khi đổi path | **MỞ** |
| 6 | P2 | `refreshExpiredToken` per-request không dedup | `source_http.dart:50-51` (mixin default false), `:87-92` `_send` gọi DIRECT sau 401 (`:87-90`), không shared `Future` → 2 request 401 song song = 2 lần refresh | **MỞ** |
| 7 | P2 | epub re-encode O(n²) mỗi batch | `epub_builder.dart:64-89`: `Archive()` mới + thêm lại TOÀN bộ `done` (`:86-88`) + `ZipEncoder().encode :89` re-compress cả zip; `epub_download_service.dart:258` `_rebuild` mỗi batch (vòng while `:253-271`) + `:244` lần cuối khi `!manifest.hasPending`; `_rebuild :355` chạy isolate nên không giật UI, tốn CPU/pin truyện dài | **MỞ** |
| 8 | P2 | online chapter parse chạy main isolate | `reader_page._fetchContent :217` → `truyentv_backend.dart:170-176` (`fetchChapterContent :170` → `:172` `_parse.chapterContent(html, id: id)` regex dotAll quét cả chương) TRỰC TIẾP trên main isolate; chỉ bản offline chạy `Isolate.run` (`reader_page.dart:291`); `_prefetchNeighbors :228-246` prefetch 2 chương main-isolate nữa. `TruyenTvSite` (`truyentv_site.dart:10-31`) chỉ chứa `String baseUrl` + `Map<SortOption,String> lists` → **sendable** (kiểm tra lại kỹ vòng này: không field phức) → `Isolate.run(() => _parse.chapterContent(html, id: id))` khả thi | **MỞ** |

**4 mục phụ source_http (vẫn mở theo dòng hiện tại `:107-137`):** `:125` `.timeout(_timeout)` = `Future.timeout` 20s KHÔNG huỷ `HttpClientRequest` (`:122-124` `httpClient.get/post`) → socket kẹt pool khi timeout (cần `IOClient(HttpClient()..connectionTimeout)`); `:115` `attempts = GET ? hosts.length : 1` cho nguồn 1-host (32/33 nguồn) → chỉ host-hopping 1 lần, KHÔNG retry/backoff → sóng yếu hỏng thẳng `:136`; `:127-130` `_hostIndex = index` pin khi có response kể cả 4xx/5xx → host chết dính tới restart; `:107-137` không deadline tổng cho 1 chapter GET.

**P1 Ảnh v43 — xác nhận cả 2 vẫn đúng theo dòng hiện tại:**
- **P1 ảnh #1 — `image_cache.dart:50-57` `prefetchCovers` giữ listener:** `resolve()` → `ImageCache._liveImages` ghim entry bất chấp `maximumSizeBytes`, chỉ gỡ khi `onLastListenerRemoved`; `:55-57` `stream.addListener(ImageStreamListener((_, _) {}, onError: (_, _) {}))` — listener vô chủ không `removeListener` → bìa ghim mãi, `clear()` không cứu. Fix: `precacheImage` đúng provider `CachedNetworkImageProvider(url, maxWidth: width)` (tự remove listener post-frame → entry về cache thường chịu LRU). **MỞ**.
- **P1 ảnh #2 — `app_cover.dart:127` `maxWidthDiskCache`:** `flutter_cache_manager._resizeImageFile` re-encode `ImageByteFormat.png` (~10× phình disk) + key `resized_w<width>_<url>` cho mỗi width = vài bản PNG/URL. Fix: bỏ `maxWidthDiskCache` (giữ `memCacheWidth`) hoặc bậc hoá decode 198/396/720. **MỞ**.

### Chuyên sâu search/prefetch (trọng tâm vòng này)

**Search — debounce & gen guard ĐÃ ĐÚNG; prefetch width VẪN LỆCH (public + private).**
- `search_page.dart:65-68` `_onChanged` debounce 350ms + cancel mỗi phím (`_debounce?.cancel()`); suffix icon tách qua `ListenableBuilder :159-168` → gõ phím không rebuild danh sách. Đúng.
- Gen guard thật: `:94` `final generation = ++_generation;` → `:100`/`:123` `if (!_current(generation)) return;` — request cũ hết hạn qua gen. `force:true :84` cho phép request mới chạy dù cũ còn bay. **GOOD reference** cho home/download (không phải issue).
- **VẤN ĐỀ VẪN MỞ — prefetch width lệch (mở rộng v44 H5, xác nhận lại ngữ cảnh thật):** comment `search_page.dart:108-111` khẳng định "StoryListTile dùng poster.list" và prefetch `poster.list @198` (`:112-117`). Nhưng **tile hiện tại dùng `StoryCover` (`story_list_tile.dart:41-46`) → `AppCover` → `CachedNetworkImage` decode `decodeWidth(context, 66)`** — tức **không phải 198**. `prefetchCovers` truyền `maxWidth: 198` tạo key `CachedNetworkImageProvider(url, maxWidth: 198)`; `AppCover` render dùng provider KHÔNG có `maxWidth` (chỉ `memCacheWidth: decode≈66×DPR`) → **hai key không bao giờ trùng** (đúng cùng kiểu lệch key như P1 ảnh #1 trace v43). Hệ quả: mỗi bìa `poster.list` tải 2 lần (1 lần 198-không-ai-vẽ + 1 lần 66 thật), và **`is `poster.list` đúng biến thể render — nhưng sai WIDTH; và tile render `StoryCover` @66** → `decodeWidth(context,66)` = 66×DPR ≈ 132-198 trên DPR 2-3. Vậy width 198 thực tế **đổ may trùng** decode trên một số máy (DPR 3 ⇒ 198), nhưng **không chuẩn hoá được** (chỉ number, không bậc hoá decode). Cỡ tile 66×92 là bìa **mảnh/thấp** nên 198 vẫn quá thừa trên DPR 1-2 màn hình lớn. Kết luận: sai **kiểu của vấn đề** là width cứng 198 thay vì theo camera/DPR thật; fix đúng (mở rộng H5) = prefetch bằng **một provider tuỳ biến có `maxWidth: DecodeWidth(66)` khớp decode của `StoryCover`** — không phải dùng `_preferCover` mặc định vì tile trong list mobile là `poster.list` còn tile `StoryPosterCard` (desktop lưới) lại là `cover ?? list`. Tránh gộp chung vì hai biến thể URL khác nhau.
- Footer lỗi load-more thất bại im lặng (`search_page.dart:205-212` `SizedBox(height:24)` khi không loading) — đã ghi v6/DEEP; vẫn vậy, không xác nhận lại mục mới (chỉ nhắc gom `LoadMoreFooter` dùng chung với home `:414-457` đã giải đúng).

**Home — prefetch đúng URL, nhưng width tràn + 1 race nhỏ mới.**
- `home_page.dart` `prefetchCovers` 3 chỗ (`:74`,`:100`,`:167`) đều dùng mặc định `_preferCover` = `poster.cover ?? list` (đúng URL so với render `_HeroCard :617` `cover ?? list`, `StoryPosterCard :100` `cover ?? list`, `StoryListTile` → `StoryCover` `poster.list :42`). Vậy **hero/lưới desktop/related đúng URL, không lỗi như search**. 
- **NHƯNG width:** mặc định `width: 720` (`image_cache.dart:30`) = `CachedNetworkImageProvider(url, maxWidth: 720)` (khoá prefetch) KHÔNG khớp render `AppCover` (memCacheWidth theo `decodeWidth` DPR×kích thước, hero có thể lớn hơn/smaller 720, tile mobile ~66 → **key vẫn không trùng** như phân tích P1 #1 — nghĩa là prefetch home cũng chỉ "làm nóng disk" chứ không cung cấp memory cache cho mọi bìa). Đây là **hệ thống** của P1 ảnh #1: cốt lõi là prefetch với `maxWidth` còn render dùng `memCacheWidth` — hai key khác system. Fix về provider/`precacheImage` đúng hoặc bậc hoá decode sẽ chữa cả home lẫn search.
- **Race nhỏ mới (P3):** `home_page.dart:138-147` `_loadFirstPage` **KHÔNG reset `_loading`** trước `_loadMore()`; nếu user đang cuộn tới đáy (đang `_loading=true` từ trang cũ) rồi đổi filter (`_applyFilter :185`) → `_loadFirstPage` clear list nhưng giữ `_loading=true` → `_loadMore :150` return ngay → **filter mới không bao giờ tải, list treo skeleton mãi khỏi vào** (cho tới khi có lỗi/refresh tay). Kiểm state: `_loading` chỉ reset trong `setState :164` (sau khi fetch về) hoặc `:174` (lỗi). Đây là nhánh treo thật khi `_loading` kẹt từ trước — chưa thấy vòng 41/42 ghi đầy đủ; **thêm triệu chứng "treo skeleton" vào P2 #4 home gen guard** (reset `_loading=false` ở `_loadFirstPage` + bump gen). Đề xuất P3 riêng cho rõ.
- `_refreshInBackground :85-105` ghi đè `_page/_hasMore` không check `_loading` — đã ghi P2 #4 (vẫn mở).

**Detail — KHÔNG prefetch cover ở đâu cả; liên quan tới P1 ảnh + P3 F5.**
- `detail_page.dart` **không gọi `prefetchCovers`** (toàn lib chỉ home `:74,100,167`, reading `:139`, related `:58`, search `:112`). Header `_HeaderBackground :430-446` render `story.poster.cover` qua `AppCover` không `width` → nhánh `LayoutBuilder` (`app_cover.dart:89-99`) decode clamp 720; liền `BackdropFilter blur sigma 10 :447-453`. Chỉ `_relatedSections :163/234/276` render qua `related_stories.dart` (có prefetch riêng `:58`).
- **P3 F5 ghim lại (xác nhận dòng hiện tại):** `detail_page.dart:441-446` nền blur decode toàn bộ `poster.cover` trần 720 rồi blur — truyền `width: 140` là đủ (ảnh vốn bị mờ sau `BackdropFilter`). Vẫn mở, không ưu tiên.
- **Mở rộng H5/P3 — `largerThan` decode URL kép ở detail:** `story.poster.cover` (header `:436`,`:472`,`:548`) và `poster.list` (tile) là **hai URL khác nhau** (`poster` object có music/cover/list). `prefetchCovers` ở home/reading/related chỉ prefetch `cover ?? list` do `_preferCover`, còn detail hero dùng `cover` riêng không được prefetch từ nơi gọi → lần đầu vào detail hero vẫn phải tải mạng. Nhẹ (1 request), P3.

**Reading — check nhanh (cùng vùng list/prefetch):** `reading_page.dart:139` `prefetchCovers(_readings.take(8)...)` dùng mặc định `_preferCover` @720 cho list "Đang đọc" render `StoryCover` @66 (`poster.list`) → **sai URL lẫn width** về mặt key (giống search: prefetch `cover??list`@720 trong khi tile render `list`@66). Đúng cùng bệnh H5. P3 (kèm nhóm memory/decode). **Truyện đang đọc thường đã có cover trong cache feed → tác động thấp**, nhưng ghi nhận để làm cùng lúc.

### Phát hiện mới

**J1 · P3 (mở rộng H5 — nhóm prefetch/list) — prefetch width hệ thống lệch trừ khi prefetch khớp provider render.** Bảng chi tiết:
| Chỗ | prefetch URL | width prefetch | tile render (URL @memCacheWidth) | khớp? |
|-----|-------------|----------------|----------------------------------|-------|
| home hero/lưới `:74,100,167` | `cover??list` (đúng) | 720 | `AppCover` `memCacheWidth=decodeWidth(ngữ cảnh)` (hero max 720, tile ~66×DPR) | key lệch trừ khi ngẫu nhiên |
| home list mobile (1 cột) | — (đã 720) | — | `StoryListTile`→`StoryCover` `poster.list` @66 | **sai URL** (prefetch `cover`, tile `list`) |
| search `:112-117` | `poster.list` (đúng) | 198 | `StoryCover` `poster.list` @66×DPR | key lệch (width 198 vs ~132-198) |
| reading `:139` | `cover??list` (default) | 720 | `StoryCover`/tile `poster.list` @66 | **sai URL** |
| related `:58` | `cover??list` (đúng) | 720 | `StoryPosterCard` `cover??list` @cardWidth | key lệch tương tự |

Căn nguyên chung = `prefetchCovers` dùng `maxWidth` trên `CachedNetworkImageProvider` còn mọi render dùng `memCacheWidth` (khác `maxWidth`) → **image-cache key và mem-cache key luôn là 2 hệ** (trace v43 P1 #1). Chữa một lần ở `prefetchCovers` (precacheImage đúng provider/width render hoặc bậc hoá) sẽ hết cả bảng. P3 (gom nhóm "memory/decode" — nhưng note: home `_storySliver` dùng **`StoryListTile` khi 1 cột mobile** nên `poster.list`/search/reading mới là vùng sai URL thật; lưới desktop/related `cover??list` chỉ lệch width).

**J2 · P3 (kèm P2 #4 home) — `_loadFirstPage` không reset `_loading` → treo skeleton khi đổi filter lúc đang load.** `home_page.dart:138-147`: clear list/page/hasMore/error nhưng **bỏ sót `_loading=false`**; nếu `_loading=true` (đang cuộn tải trang 2) rồi đổi filter (`_applyFilter :185` gọi `_loadFirstPage`) → `_loadMore :150` `if (_loading||!_hasMore) return` → filter mới không tải, list treo skeleton. Sửa cùng gen-guard P2 #4: `_loadFirstPage` set `_loading=false` + bump `_generation` trước `_loadMore`. (Xác nhận chưa thấy vòng nào ghi đầy triệu chứng treo này — chỉ nhắc "response cũ append", thiếu nhánh treo.)

**J3 · xác nhận GOOD (không issue) — `TruyenTvSite` sendable cho P2 #8 online-parse isolate.** Đọc lại `truyentv_site.dart:10-31`: chỉ `String baseUrl` + `Map<SortOption,String> lists` (SortOption là enum, Map<String,String> sau khi toString thường) — **không field phức** (không Timer/File/Stream). `_parse.chapterContent` dùng `RegExp` static final (`truyentv_parser.dart:77` dotAll) — RegExp là sendable. → `Isolate.run(() => _parse.chapterContent(html, id: id))` **khả thi**, chỉ cần `_parse` (parser instance) không bắt field phức — xác nhận sơ bộ an toàn, vẫn cần đọc `truyentv_parser.dart` field trước khi triển khai.

**J4 · P3 (gom cùng P2 #7 epub) — `onRead` mở lại cuốn ĐÃ XONG vẫn 1 lần `_rebuild` full zip vô ích (v44 H4, giữ nguyên).** `epub_download_service.dart:243-246`: `if (!manifest.hasPending)` → `_rebuild :244` + done; `_rebuild :355` re-encode toàn zip dù manifest không đổi. Sửa: so manifest trước/sau `_fetchAllChapters`, không đổi thì bỏ `_rebuild`. P3.

### Kết luận vòng 45

Tổng số mục P1/P2 mở: **7 P1 (2 reader + 1 reader `:317` + 2 ảnh) + 7 P2 (home gen + download gen + token dedup + epub O(n²) + online-parse isolate) + 5 mục nguồn source_http** — tất cả xác nhận VẪN MỞ theo dòng hiện tại (không sửa code trong đêm). `flutter analyze` sạch (0 issue).

Trọng tâm search/prefetch/list: **search_page debounce + gen guard ĐÃ ĐÚNG** (GOOD reference); **vấn đề thật nằm ở prefetch width/URL hệ thống** — `prefetchCovers` prefetch bằng `maxWidth` còn mọi render dùng `memCacheWidth` (2 hệ key khác nhau, trace P1 ảnh #1 v43) → miễn prefetch không khớp provider render thì chỉ làm nóng disk chứ không lấp memory cache. Home hero/lưới/related đúng URL `cover??list` (chỉ lệch width); **search/reading sai URL** (prefetch `list`/`cover` trong khi tile `StoryListTile`/`StoryCover` dùng URL khác `poster.list`) — H5 ghim lại mở rộng thành bảng J1. Phát hiện mới: **J2 treo skeleton khi đổi filter lúc đang load** (home `_loadFirstPage` không reset `_loading` — bổ sung P2 #4); J3 xác nhận `TruyenTvSite` sendable (mở đường online-parse isolate P2 #8); J4 giữ nguyên H4 (epub onRead rebuild thừa). Ưu tiên sửa khi được phép giữ nguyên roadmap v42/43/44: quick-win P1 (reset `_navFuture` → gen-guard `:317` + xoá re-cache sai → 2 P1 ảnh) → P2 (home gen kèm J2 treo + download gen + token dedup) → refactor (source_http timeout/retry → online-parse isolate → epub gom rebuild + J4) → nhóm prefetch/list (J1 hệ thống).

## Vòng 46 (agent) — Navigation/tab Đang đọc

> Đọc lại code **hiện tại** (không dùng số dòng cũ) + chạy `flutter analyze` = **No issues found!**
> Trọng tâm vòng này: NAVIGATION/ROUTING + tab "Đang đọc" (reading_page.dart) + xác nhận lại các P1/P2 còn mở.

### Xác nhận P1/P2 mở (đối chiếu code hiện tại)

| # | Mức | Vị trí (dòng **hiện tại**) | Trạng thái | Ghi chú |
|---|-----|----------------------------|-----------|---------|
| H1 | **P1** | `reader_page.dart:317` (`_cacheChapter(_chapterId, content)` trong `_load`) | **VẪN MỞ** | `_load` vẫn đọc `_chapterId` lúc call `:312` nhưng **ghi cache bằng `_chapterId` ở `:317` sau await**, không có generation guard. `_goTo(:348)` đổi `_chapterId` rồi `_load()`. Sóng yếu, chương N+1 tải chậm → user nhảy chương 50 → lời N+1 về sau ghi đè nội dung N+1 dưới key "50" → cache phiên bị đầu độc, `:354` trả nội dung sai ngay cho tới khi dispose trang. `:337` `finally` của lời cũ tắt `_loading` khi lời mới còn chạy; `:333` set `_error` cho chương đã rời. **Sửa:** xoá `:317` (đã cache đúng key ở `:218`) + thêm `_loadGen`. |
| N1 | **P1** | `reader_page.dart:173/177/180-188` (`_navFuture`), re-await `:382-392` | **VẪN MỞ** | `_doLoadNav` (`:180-188`) `try{...} on ApiException` — **chỉ bắt ApiException**. Nếu `fetchChapterSelectList` ném lỗi khác (timeout socket bị bọc chưa tới ApiException, hay lỗi parse không phải ApiException), `_navFuture` resolve với lỗi **thất bại**, và `_loadNav` (`:177`) gán future đó vĩnh viễn (`??=`). Mọi lần `_openChapterList` (`:382-384`) re-await cùng future hỏng → **không bao giờ thử lại** (không reset fail). `:385` cũng chỉ `on ApiException`. **Sửa:** catch rộng / hoặc set `_navFuture = null` trong catch để retry được; hoặc không cache future lỗi. |
| F1 | **P1** | `reader_page.dart:415` (`setState(() => _settings = next)` khi kéo slider), `ListView.builder :582` | **VẪN MỞ** | Kéo slider font-size gọi `onChanged` **mỗi nấc** → `setState` rebuild **toàn body** (`build :425` → `_buildBody :578` → `ListView.builder :582` nằm **ngoài** ListenableBuilder). Chỉ số % được tách ra bằng `ValueListenableBuilder :462`. Mỗi tick slider → dựng lại Scrollbar+ContentWidth+ListView.builder (tạo lại ScrollPosition, các Text widget) cho mỗi nấc. **Sửa:** tách slider vào widget con tự giữ state + chỉ `onCommitted` (đã có `:419`) mới setState, hoặc bọc thân đọc trong widget chỉ rebuild khi `_settings`/`_content` đổi thật. |
| C1 | **P2** | `home_page.dart:138-177` (`_loadMore`), guard `:150` | **VẪN MỞ** | `_loadMore` guard `if (_loading \|\| !_hasMore) return;` (`:150`) — **chống double-invoke** đúng, nhưng **không có generation** (khác reading_page). `_applyFilter` (`:185`) → `_loadFirstPage` (`:138`) `setState` clear rồi `_loadMore()`; nếu một `_loadMore` page cũ đang bay, nó về sau `:154` `mounted` vẫn true → **ghi đè data page-1 vừa clear bằng page-2 cũ của filter cũ** (stale-overwrite). Skeleton treo đổi filter (J2): `_loading=true` + `_stories` vừa clear → `HomeSkeleton :239` giữ tới khi fetch về. **Sửa:** thêm `_generation` như reading_page, bỏ qua kết quả khi filter đổi. |
| D1 | **P2** | `download_page.dart:63-88` (`_loadList`) | **VẪN MỞ (đã giảm)** | `path` đã bắt vào biến cục bộ trước `Isolate.run` (`:71`) — sửa được lỗi unsendable. Nhưng vẫn **không có generation**: `_onStatus` (`:52`) gọi lại `_loadList` mỗi lần một truyện tải xong; nhiều scan chồng lấn, kết quả scan **cũ (path cũ)** về sau ghi đè `_downloaded` từ scan path mới → stale-overwrite. Guard mounted có (`:82`) nhưng không chặn stale. **Sửa:** capture generation/epoch, hoặc huỷ scan cũ khi `_save` đổi path. |
| S1 | **P2** | `source_http.dart:87-92` (refreshExpiredToken), socket leak `:125`, retry GET | **VẪN MỞ** | (a) `:87-92` retry 401 chỉ một lần, `refreshExpiredToken` mặc định `false` — ổn. (b) `:121-125` `.timeout(_timeout)` trên `httpClient.get/post` với `http.Client()` thuần → **timeout không huỷ request**, socket không drain → rò connection (xác nhận lại). (c) **vẫn KHÔNG có retry cùng host cho GET** — `_sendOverHosts :107` chỉ nhảy host khác (`attempts = hosts.length`, `:115`); 32/33 nguồn 1 host → 1 gói rớt = chương chết. Không có retry/backoff cho `TimeoutException`/`SocketException`. **Sửa:** retry 2-3 lần + backoff chỉ cho GET; `IOClient(HttpClient()..connectionTimeout=..)` cho timeout ở tầng socket. |
| E1 | **P2** | `epub_builder.dart:51-90` (`build`), `epub_download_service.dart:244,258` (`_rebuild`) | **VẪN MỞ** | `build` (`:51-90`) zip-encode **TOÀN BỘ** epub mỗi lần. `_rebuild` (`:355`) gọi `Isolate.run(build)` — đã đưa ra isolate (đúng) nhưng **vẫn O(n) mỗi chương**: vòng `while :253-271` gọi `_rebuild` **sau mỗi batch** (`:258`), và `:244` khi hết pending → mỗi batch (10 chương) re-encode lại cả file (tất cả chương đã tải). Truyện 200 chương / batch 10 = ~20 lần re-encode, lần cuối encode 200 chương → tổng O(n²). **Sửa:** chỉ append chương mới vào archive (incremental) hoặc rebuild ít thường (mỗi K batch / chỉ khi done), hoặc stream-encode. |
| J3 | **P2** | `truyentv_backend.dart:170-176` → `truyentv_parser.dart:132` (parse main isolate) | **VẪN MỌ** | Online chapter parse (regex dotAll quét cả chương) vẫn chạy **trên main isolate** — chỉ bản offline đi `Isolate.run(parseParagraphs)` (`reader_page.dart:291`). `_prefetchNeighbors :240` prefetch 2 chương main-isolate nữa. Note J3: TruyenTvSite là sendable (chỉ chuỗi url) → khả thi đưa parse ra isolate. **Sửa:** `Isolate.run(() => _parse.chapterContent(html))` tại tầng backend. |
| A1 | **P1 (ảnh)** | `image_cache.dart:50-57` (`prefetchCovers` listener leak) | **VẪN MỞ** | `resolve(...)` rồi `stream.addListener(ImageStreamListener((_,_) {}, onError:(_,_){}))` (`:55-57`) — **giữ listener vĩnh viễn, không bao giờ removeListener**. Theo trace SDK: image vào `_liveImages` (bất chấp `maximumSizeBytes`) chỉ gỡ khi `asOnLastListenerRemoved` chạy = khi **mọi listener ngoài cache đã remove**. Vì listener này không bao giờ remove → **10 bìa / lần prefetch bị ghim trong memory cache vĩnh viễn**, tích luỹ qua nhiều lần cuộn/tải trang (home `:74`,`:100`,`:167` + reading `:139`). Chặn bằng count ≤10 mỗi lần nhưng **không có trần tổng**. **Sửa:** `precacheImage(provider, context)` (SDK tự quản lý listener + evict) thay vì resolve+addListener thủ công. |
| A2 | **P1 (ảnh)** | `app_cover.dart:127` (`maxWidthDiskCache: decode`) | **VẪN MỞ** | `CachedNetworkImage(maxWidthDiskCache: decode, memCacheWidth: decode)`. `maxWidthDiskCache` buộc cached_network_image **re-encode + ghi lại file disk ở đúng cỡ decode (720/200...)** → mỗi size khác (list bé vs hero to) tạo **entry disk riêng**, phình bộ nhớ disk bìa lên gấp nhiều lần ảnh gốc, và tốn CPU re-encode. **Sửa:** bỏ `maxWidthDiskCache` (disk giữ ảnh gốc 1 bản, memory decode đúng cỡ bằng `memCacheWidth` là đủ). |

### Chuyên sâu navigation / tab "Đang đọc"

**Cấu trúc điều hướng (`main.dart`):**
- `RootShell` (`:168`) dùng **`IndexedStack`** (`:247-253`) giữ 5 tab; **dựng lười** qua `Set<int> _built` (`:189`) — tab chưa mở là `SizedBox.shrink()`, mở lần đầu mới dựng (`_select :194` `_built.add(i)`, `:205`). Chuyển tab không mất state (IndexedStack giữ widget đã dựng). Desktop → `NavigationRail`, phone → `NavigationBar`, **cùng một `_index`/`_select`** — nhất quán.
- Đổi nguồn → `_epoch++` (`main.dart:88`) + `ValueKey(_epoch)` (`:121`) **remount toàn RootShell** (mất state 5 tab, đúng ý vì bookId thuộc nguồn cũ). Thanh `ScaffoldMessenger` ở MaterialApp (`:129`) sống qua remount → snackbar "đã đổi nguồn" không mất.
- **Không dùng named routes / Navigator.push cho tab** — tab là IndexedStack, chỉ push `MaterialPageRoute` cho DetailPage/Search/Reader (mở chồng). Hợp lý cho app 5 tab.

**Tab "Đang đọc" (`reading_page.dart`) — state ổn tốt hơn home:**
- **Có generation** (`:47` `_generation`, `_current :144`) — khác `home_page._loadMore` (không có, xem C1). Cả `_revalidate :76` lẫn `_loadMore :120` đều bump/so generation → **không bị stale-overwrite** khi load-đầu và revalidate chồng lấn. Đây là pattern đúng nên home_page cần học.
- **Revalidate ngầm khi bấm tab** (`main.dart:204-209` → `refreshTrigger.value++` → `_onRefreshTriggered :68` → `_revalidate :75`): giữ list + vị trí cuộn, chỉ làm mới data phía sau, **không clear list đầu** nên không nháy skeleton / không nhảy đầu trang. Đúng thiết kế (comment `main.dart:186-188`).
- **Đăng nhập/đăng xuất** → `_onAuthChanged :96` → `_refresh` (clear + nạp lại) — vì nguồn danh sách đổi (server ↔ local). Đúng.
- **Resume progress:** không nằm ở reading_page mà ở `reader_page` + `ReaderScrollKeeper` (`reader_scroll_keeper.dart`). Store = `ReadingProgressStore` (`widget.prefs.progress`), ghi chỗ đọc (offset+ratio+layout signature) debounce 500ms (`:25`), `flush` khi đổi chương / lifecycle detach. `_load` → `_keeper.restore(_chapterId)` (`reader_page.dart:331`), `unawaited` (comment đúng: đừng await endOfFrame trong load). **Ổn.**
- **Persist "đang đọc":** `recordReading` (facade `metruyen_api.dart:261`) **luôn** ghi local (`LocalReadingsStore.record`) rồi mới đẩy server nếu `readingSync && isAuthenticated`, push server có **throttle 30s** (`_trackReadingThrottled`). Local cap 200 entry. `fetchReadings` cache trang-1 TTL 30s. **Kiến trúc đúng.**

### Phát hiện mới

**M1 (P1) — Không có swipe-to-remove / cách gỡ truyện khỏi "Đang đọc".**
`reading_page.dart` render `StoryListTile` (`:194-206`) **không bọc `Dismissible`**, grep `Dismissible` trong toàn `lib` = **0 hit**. `LocalReadingsStore` chỉ có `record/list/progress` (`local_readings.dart`) — **không có `remove`/`delete` method**. Người dùng **không thể gỡ** một truyện khỏi tab "Đang đọc" (cả bản local lẫn, nếu có, server). Khi đọc hết / không còn theo dõi, mục vẫn nằm đó cho tới khi bị đẩy ra khỏi cap 200. **Sửa:** thêm `LocalReadingsStore.remove(source, bookId)` + `Dismissible` (key bằng bookId) quanh tile, `onDismissed` gọi remove + (nếu `readingSync && loggedIn`) gọi API xoá server; refresh list sau dismiss. Mức P1 vì đây là gap functional rõ ràng, không chỉ performance.

**M2 (P2) — `_readingsP1Cache` trong facade không ever bị invalidate khi đọc chương mới.**
`metruyen_api.dart:~318` `_readingsP1Cache[_source.id]` TTL 30s cho trang-1. Khi user đọc một chương (recordReading) rồi quay lại tab "Đang đọc" trong <30s, `_revalidate` gọi `fetchReadings(page:1)` → **trả cache cũ 30s**, truyện vừa đọc chưa lên đầu / progress chưa cập nhật (chỉ đúng sau 30s hoặc sau lần revalidate kế). Vì `recordReading` ghi local ngay nhưng fetchReadings (khi syncsToServer) **không merge local vào trang-1 cached**. Tác động: progress badge ("Chương N") có thể lệch tới 30s. **Sửa:** invalid `_readingsP1Cache[source.id]` trong `recordReading` khi `_syncsToServer` (bớt TTL) hoặc merge local-progress vào bản trả về. Mức P2 (ảnh hưởng UX nhẹ, có self-heal sau 30s).

**M3 (P2) — ReaderPage mở bằng `Navigator.push` nên thoát bằng swipe-back có thể mất 1 lần progress nếu kill ngay.**
`reader_page.dart` persist progress靠 `_keeper` (500ms debounce) + `AppLifecycleListener` (`:138-141` onInactive/onDetach → flush) + `_goTo` flush (`:351`). Con đường thoát bình thường (back) đi qua `dispose → _keeper.dispose → flush :137` nên **ổn**. Nhưng nếu OS kill app giữa 2 nhịp 500ms mà **chưa** qua onInactive (rare), mất ≤500ms cuộn. Có lifecycle listener nên rủi ro thấp. Mức P3 (báo cho đủ, không cần sửa ngay).

**M4 (P3) — `IndexedStack` + tab "Tải xuống"/"Đọc" giữ State sống → `_service.status` listener của DownloadPage chạy liên tục.**
`download_page.dart:41` `_service.status.addListener(_onStatus)` sống suốt vì IndexedStack không dispose tab. Mỗi lần một batch tải xong `_onStatus` (`:52`) → `_loadList` → full rescan thư mục + Isolate.inflate manifest. Nhiều truyện tải song song = nhiều lần rescan chồng (liên quan D1). Mức P3 (tối ưu, gắn với D1).

### Kết luận vòng 46
**`flutter analyze`: No issues found!** (không sửa code, không commit).
- **10 mục P1/P2 mở đều VẪN MỞ** trên code hiện tại (H1 `:317`, N1 `_navFuture` fail-no-reset, F1 slider rebuild toàn body, C1 home stale-overwrite, D1 download scan stale, S1 no-GET-retry + socket leak, E1 epub O(n²) re-encode, J3 parse online main-isolate, A1 image listener leak, A2 app_cover disk phình). Không mục nào đã được sửa từ vòng trước.
- **P1 quan trọng nhất nên sửa trước:** (1) H1 `reader_page.dart:317` generation-guard + xoá dòng cache sai key (bug hiển thị nội dung sai, rẻ nhất); (2) A1+A2 ảnh — đổi `prefetchCovers` sang `precacheImage` + bỏ `maxWidthDiskCache` (memory + disk phình, dính nhau); (3) N1 `_navFuture` reset khi fail.
- **Trọng tâm navigation:** cấu trúc tab (IndexedStack + lazy `_built` + revalidate ngầm) **ổn và đúng thiết kế**; tab "Đang đọc" có generation nên an toàn hơn home. **Phát hiện mới quan trọng nhất = M1: không có cách gỡ truyện khỏi "Đang đọc" (thiếu `Dismissible` + `LocalReadingsStore.remove`)** — gap functional nên xếp P1. M2 (P1-cache readings không invalidate khi đọc) P2.
## Vòng 47 (agent) — UI/UX: settings/theme + empty/error states + auth + carousel timer

**Góc 1 — Settings + Theme + font (reader_settings_sheet / reader_settings_controls / prefs / app_theme / main)**

- **Dark mode app — CÓ (theo hệ thống), KHÔNG có toggle trong app.** `main.dart:130-131` cấp `theme: AppTheme.light()` + `darkTheme: AppTheme.dark()` nhưng **không có `themeMode`** (grep `ThemeMode` trong `lib/` = 0 hit). Khi `themeMode == null` Flutter mặc định `ThemeMode.system` → app tự theo chế độ sáng/tối của máy. `AppTheme.dark()` (app_theme.dart:39) build đầy đủ từ `AppPalette(Brightness.dark)` (tokens.dart có `isDark` :17, `_d` :54/103/138) nên tông tối **có thật**, không phải stub. **Đạt** — chỉ thiếu nút chuyển tay (P3, không bắt buộc).
- **Scope rebuild khi đổi cỡ chữ/giãn dòng/nền/font = CỤC BỘ reader, đúng.** `reader_page.dart:84` `_settings` là field của `ReaderState`; `:415` `onChanged: (next) => setState(() => _settings = next)` → chỉ rebuild `ReaderPage`, **không** chạm theme app-level. Lưu đĩa `:420` `saveReaderSettings` (prefs.dart:101) chỉ chạy khi nhả tay (`onCommitted`), KHÔNG ghi mỗi nấc trượt — đúng. Reader "theme" (light/sepia/dark, kReaderThemes) **độc lập** với `ThemeMode` app (người dùng có thể nền reader tối trong khi app sáng) — thiết kế có chủ đích, không phải bug.
- **Không có listener leak trong settings sheet.** `reader_settings_sheet.dart` + `reader_settings_controls.dart` đều dùng `StatefulWidget` giữ giá trị nội bộ (`_LocalSlider` :159-200), **không `addListener`/`removeListener`** → không leak. `FontList`/`ThemePalette` là StatelessWidget. **Đạt.**
- **P3 (reconfirm, không phải mới) — live-preview slider rebuild toàn ReaderPage mỗi nấc.** `reader_page.dart:415` `onChanged` setState toàn `_settings` → mỗi nấc trượt cỡ chữ rebuild cả body reader (text). Đây chính là mục F1 "slider rebuild toàn body" đã mở từ vòng 46. Sheet bên trong (`_LocalSlider` :190) chỉ rebuild chính nó (đắt ít), nhưng callback ra reader vẫn rebuild. Ghi để theo dõi, không sửa vòng này.

**Góc 2 — Error / empty / offline states (home, search, detail, download, reader, reading)**

- **Empty + error + retry: ĐẠT ở đủ 4 trang chính.** home `_listEmpty` :407-412 (error → `ErrorView(onRetry: _loadFirstPage)`, rỗng → `EmptyView('Không có truyện phù hợp bộ lọc.')`); load-more lỗi (page 2+) có footer riêng :424-444 "Không tải thêm được. [Thử lại]". search :177-193 đủ 4 nhánh (trống query / loading skeleton / error+retry / không kết quả). detail :229-230 `_DetailErrorBanner(onRetry: _loadDetail)` + :374-383 (chapter skeleton / error+retry / `EmptyView('Chưa có chương nào.')`). reading :158-159 `ErrorView(onRetry: _refresh)`. **Không trang nào chỉ có text chết không retry.**
- **P2 — KHÔNG có offline banner toàn app.** `connectivity_plus` (pubspec:43) **chỉ** được wire vào `epub_download_service.dart:87-98` (tạm dừng tải khi không WiFi, `onConnectivityChanged`). **Không** có banner/indicator "đang offline" ở home/reader — người dùng chỉ hay biết khi request fail rồi thấy `ErrorView`. Trên máy mất mạng, mọi trang hiện error thay vì một banner duy nhất + auto-retry khi có mạng lại. Hướng fix: một `ValueNotifier<bool> online` từ `Connectivity().onConnectivityChanged` ở app-level, hiển thị banner mỏng trên top + (tuỳ chọn) auto-refresh trang hiện tại khi `regained`.
- **P3 — `home_page.dart:127-129` `_loadCategories` nuốt `ApiException` im lặng.** `on ApiException { /* Không sao */ }` — nếu fetch thể loại fail, menu lọc category **trống** mà không có bất kỳ dấu hiệu lỗi nào (không snackbar, không hint). Đã comment "chỉ là tuỳ chọn" nên chấp nhận được, nhưng nên `debugPrint` (như download_page:79 đã làm) để không hoàn toàn câm. Tương tự các `catch (_) {}` có chủ đích ở reader_page:324 (recordReading), :242/:275 (prefetch) — đều có comment giải thích + không ảnh hưởng đọc chính, **đạt** về mặt "không swallow gây khó debug" (đã ghi chú rõ).

**Góc 3 — Login / Auth (account_page, google_login_page, auth, firebase_auth_rest, prefs)**

- **P1 SECURITY (reconfirm) — prefill tài khoản THẬT hardcode trong mã nguồn.** `account_page.dart:206-207` `TextEditingController(text: 'phamngochuy.1989@gmail.com')` + `(text: 'B4Wom9e3')` — email + mật khẩu tài khoản thật, **điền sẵn** vào form đăng nhập. Đây là commit "pre-filled credentials". **Đã báo vòng 25 (:509) và vòng 33 (:606) — reconfirm, vẫn CÒN trên code hiện tại.** Mật khẩu thật nhúng trong binary (đọc được qua `strings` APK) + auto-fill form = ai cài app cũng thấy tài khoản. Xếp P1 security (nặng hơn P2 trước do là credential thật của người thật). Hướng fix: xoá 2 dòng prefill, để controller rỗng; nếu cần tài khoản dev thì đọc từ `--dart-define`/env ở chế độ debug.
- **P2 security — token lưu CHƯA secure (SharedPreferences plaintext).** `prefs.dart:30-32, 156-160` `auth_token`/`auth_refresh_token`/`auth_user_id` ghi qua `_sp.setString` = **SharedPreferences (file plaintext trong app sandbox)**. pubspec **không có** `flutter_secure_storage`/Keychain. idToken (Firebase, ~1h) + refreshToken bị lưu trần; trên thiết bị jailbreak/root file prefs đọc được. `firebase_auth_rest` dùng đúng secure REST + `timeout(20s)` + map error tiếng Việt (đạt về mặt UX lỗi). Hướng fix: chuyển 3 khoá token sang `flutter_secure_storage` (Keychain/Keystore), giữ `session()` đọc fallback.
- **P3 — Google login không có refresh (auth.dart:78-90).** `loginWithToken` lưu `refreshToken: ''` → JWT hết hạn thì 401 → `logout()` (auth.dart:53) → phải đăng nhập Google lại từ đầu. Đã comment rõ (:78-79) nên là trade-off biết; chỉ ghi nhận.
- **P3 (reconfirm) — refresh token không có shared in-flight guard.** `firebase_auth_rest.dart:68 refresh()` được gọi PER REQUEST khi 401 (qua `source_http._send`), **không memoize** một `Future<bool>` shared → nhiều request auth song song sau khi idToken hết hạn (reader prefetch + content + account) mỗi request tự refresh; refresh thứ 2 có thể dùng refreshToken đã rotate → fail → `auth.restore()` logout oan. Đã báo vòng 33 (:604) — reconfirm, vẫn mở.

**Góc 4 — Hero carousel timer (home_page _HeroCarouselState :470-565)**

- **Timer có cancel ở dispose — ĐẠT, không leak.** `:520` `_autoTimer?.cancel()` trong `dispose`, `_controller.dispose()` :521. `Timer` (không `periodic`) 5s một phát, tự tạo lại qua `_restartTimer` :488 (hủy cũ trước khi tạo mới :489). **Không leak.**
- **Auto-advance DỪNG khi user swipe — ĐẠT.** `:506-510` `_handleInteraction` bắt `ScrollStartNotification` có `dragDetails != null` (chỉ gesture người dùng, không phải animate tự) → `_paused = true` + `_autoTimer?.cancel()`. `onPageChanged` :545 nối lại (`_paused = false` + `_restartTimer`). `_autoAdvance` :495 guard `!_paused`. Logic dừng/khôi phục đúng, không tranh tay người dùng.
- **P3 — KHÔNG có lifecycle guard khi app vào nền.** `_HeroCarouselState` **không** đăng ký `WidgetsBindingObserver`/`didChangeAppLifecycleState` (grep `AppLifecycleState`/`WidgetsBinding` trong home_page = 0). Khi app vào background, `_autoTimer` 5s vẫn fire; `_autoAdvance` guard `mounted` (:495) nhưng `mounted` vẫn `true` khi chỉ bị pause (chỉ `false` khi dispose) → `animateToPage` có thể chạy trên PageView không nhìn thấy. Tác động: tốn CPU/pin nhỏ, không crash, không sai data. Hướng fix: `addObserver` + cancel timer ở `AppLifecycleState.paused/inactive`, restart khi `resumed`. Mức P3 (ảnh hưởng nhẹ).
- **P3 (nit) — `:496` đọc `_controller.page?.round()` giữa animation.** Nếu timer fire đúng lúc có animate còn chạy, `.round()` lấy giá trị giữa-trang; `% stories.length` an toàn nên chỉ lệch 1 frame, không hỏng. Không cần sửa.

**Kết luận vòng 47 (agent):** 4 góc đều **khá sạch về mặt cấu trúc** — settings scope cục bộ đúng, không listener leak, empty/error+retry đủ 4 trang, carousel timer cancel+pause đúng. **Mức quan trọng nhất = P1 security reconfirm: credential thật prefill ở account_page:206-207 (đã báo v25/v33, vẫn mở)** + **P2 token lưu plaintext trong SharedPreferences (chưa secure storage)** + **P2 không có offline banner toàn app** (connectivity chỉ gắn download). P3 phụ: dark mode thiếu in-app toggle, carousel timer không lifecycle-pause, `_loadCategories` nuốt lỗi câm. Không có P1 mới ngoài việc reconfirm credential.

Không sửa code, không commit. (self-append vòng 47 OK)
## Vòng 48 (agent) — UI/UX: pointer-scan + local persistence layer

**Góc 0 — Crypto isolate: caller của decryptParagraphs/Isolate.run (điểm khởi đầu)**

- **metruyenchu (nguồn mặc định): ĐẠT về mặt "không chạy trên main".** `metruyenchu_mapper.dart:113` gọi `decryptParagraphsAsync` (→ `Isolate.run`, metruyenchu_crypto.dart:55-57) chỉ từ nhánh `_asyncContent` :106-115; backend metruyenchu luôn đi nhánh async (`metruyenchu_backend.dart:221` fetchChapterContent → `chapterContentAsync`). Bản sync `chapterContent` :100-102 + `_decrypt` :146-152 chỉ còn là fallback mặc định của interface `SourceMapper.chapterContentAsync` (source_mapper.dart:30-33) cho các mapper khác — với metruyenchu không bao giờ chạy AES trên main.
- **P2 — metruyencv (nguồn #2, "kho khác" theo memory) VẪN decrypt AES-256-CBC TRÊN MAIN.** `metruyencv_mapper.dart:95` `MetruyenCvCrypto.decryptParagraphs(raw, title: name)` sync trong `chapterContent`; `metruyencv_backend.dart:242` `fetchChapterContent` gọi sync (không override `chapterContentAsync` nên thừa kế default → vẫn sync). AES-256 cho chương dài (vài trăm KB ciphertext) chạy thẳng main isolate → jank 1 frame khi mở chương. Chưa thấy isolate offload nào cho nhánh này. Hướng fix: cho `metruyencv_backend.fetchChapterContent` override `chapterContentAsync` (mẫu có sẵn trong source_mapper.dart:30) gọi `Isolate.run` quanh `decryptParagraphs`, hoặc thêm `decryptParagraphsAsync` trong MetruyenCvCrypto y hệt metruyenchu_crypto.dart:55. Mức P2 (source không mặc định, nhưng là fallback failover nên có thể bật lên bất cứ lúc nào — failover chính là lúc jank).
- **Không có isolate "rò" trên main:** grep `Isolate` toàn lib/ — tất cả là `Isolate.run` ngắn (spawn → chạy → kill), không có `Isolate.spawn` persistent nào. Chi phí spawn (vài ms) chấp nhận được cho mỗi chương; reader_page có **LRU session cache** `_contentCache` (reader_page.dart:71-80, `_maxCached` = 12) nên lật "Sau/Trước" chương đã đọc/prefetch **không decrypt lại, không spawn lại** — không cần debounce/dedup gì thêm. Prefetch 2 chương hàng xóm chạy song song (reader_page.dart:228-246), mỗi chương = 1 spawn riêng — không trùng lặp.
- **P3 (nit) — 2 isolate ngắn song song cùng lúc khi mở chương:** `_offlineReady` (EpubStore.load, reader_page.dart:259) và `Isolate.run(parseParagraphs)` (reader_page.dart:291) có thể chạy cùng frame khi mở chương offline; chi phí spawn kép ~vài ms, không đáng sửa.

**Góc 1 — SkeletonBox (xác nhận file:line + đề xuất)**

- **XÁC NHẬN: `skeleton.dart:30-35`** mỗi `SkeletonBox` = 1 `AnimationController` (`..repeat(reverse: true)`) + 1 `AnimatedBuilder` — đúng như ghi chú P3 cũ. Đếm số controller thật: HomeSkeleton 1 cột = 2 + 4×3 = **14**; 1 lưới = 3×columns×4 (StoryGridSkeleton có 3 SkeletonBox) = **36** (columns=3); DetailSkeleton = **7**. Mỗi controller `repeat` giữ ticker riêng → N ticker đồng bộ cùng phase, cùng duration 1100ms, cùng lower/upper 0.35–0.75 — 100% trùng lặp.
- **P2 (xác nhận, không mới) — giảm về 1 controller/skeleton-tree.** Các lựa chọn: (a) 1 `AnimationController` duy nhất ở `HomeSkeleton`/`DetailSkeleton` (StatefulWidget hoá) truyền qua inherited widget/`AnimatedBuilder` chung — 1 ticker cho cả cây; (b) `TweenAnimationBuilder<double>` (Stateless, Flutter tự quản ticker) — ít code hơn nhưng vẫn 1 ticker/box, chỉ đáng nếu muốn giữ API; (c) thay bằng **`AnimatedOpacity`/implicit** không được vì cần lặp vô hạn. Đề xuất (a): tách `_ShimmerTicker` (1 controller, `repeat`) + InheritedNotifier/ValueListenable, các box chỉ đọc value → giảm 14–36 ticker về 1, build đơn giản hơn. Tác động: giảm CPU per-frame khi skeleton hiển thị (thời điểm app đã chậm do chờ mạng) + giảm allocation. Mức P2 (tệp nhỏ, fix gọn, hiệu quả rõ).
- **P3 (nit) — `CoverSkeletonBody` (skeleton.dart:91-108) tĩnh** (gradient + icon, không nhấp nháy) trong khi SkeletonBox nhấp nháy → tông không đồng bộ nhẹ; có thể cho chung controller opacity. Không bắt buộc.

**Góc 2 — download_sections.dart (deep-read, chưa cover)**

- **Cấu trúc ĐẠT:** 4 section tách rõ (settings/đang tải/đã tải/dọn dẹp), toàn StatelessWidget, không State bloat; rebuild qua `ValueListenableBuilder` đúng chỗ (service.status :130, service.pending :134) — thay đổi tiến độ 1 chương chỉ rebuild `_ActiveCard`, không chạm DownloadedSection.
- **P3 (nit) — `download_sections.dart:332` `SourceRegistry.byId(book.source)` trong build của `_resume`** — O(n) scan `all` mỗi lần bấm "Tải tiếp"; n nhỏ (vài nguồn) nên không đáng, nhưng nên cache label hoặc map id→label ở registry. Không bắt buộc.
- **P3 (nit) — `:191` `LinearProgressIndicator(value: value)`** với `value = null` khi `total == 0` (phase listing) → indicator dạng indeterminate, đúng ý; không lỗi.
- **P2 (liên kết download_page) — `_deleteBook` xoá file rồi `_loadList()` rescan TOÀN thư mục** (download_page.dart:185-193 → `_scanLibrary` Isolate.run :96). Rescan = liệt kê + mở manifest mọi .epub trong isolate (đúng, không main), nhưng UX: list nhấp nháy + spinner (download_page.dart:259-263) mỗi lần xoá 1 sách. Nên cập nhật local list (bớt 1 phần tử) ngay, rescan nền sau. Mức P2 UX.
- **P3 — `_deleteAll` (download_page.dart:162-182) xoá từng file trong `await for`** — nhiều file thì chậm nhưng đã có confirm; nên `Future.wait` hoặc báo tiến độ. Nit.
- **Đạt — không listener leak:** section dùng ValueListenableBuilder (không addListener thủ công), TextEditingController do parent sở hữu (không dispose ở đây — đúng, thuộc parent).

**Góc 3 — Local persistence layer (write-amplification / isolate / debounce)**

- **P2 — `ReadingProgressStore.save` = READ + WRITE TOÀN BẢNG mỗi 500ms khi cuộn.** `reading_progress.dart:84` `setString(_key, jsonEncode(_pruned(table)))` với `table` = `_table(source)` :92-100 (jsonDecode cả key). Frequent path: `ReaderScrollKeeper._onScroll` (reader_scroll_keeper.dart:151-154) debounce **500ms** → `_save()` :177-190 → `store.save`. Người đọc cuộn liên tục = 1 lần **decode + prune-sort (khi >400 entry, :119-127 O(n log n) toàn bảng) + encode toàn bảng** mỗi 500ms, chạy **main isolate** (jsonDecode/Encode native, không offload). `_pruned` :106-127 build list record + sort MỌI LẦN GHI (kể cả khi `all.length <= _maxEntries` vẫn build list :107-118 rồi mới check :119 — O(n) vô ích dưới ngưỡng). Tác động: CPU main theo O(số chương đã đọc, cap 400) mỗi nửa giây khi cuộn; trên máy yếu + bảng 400 entry (~100–200KB JSON) có thể gây micro-jank khi cuộn. Hướng fix: (1) giữ table in-memory trong store (load 1 lần khi app start, dirty-flag), chỉ encode-ghi khi thay đổi — bỏ jsonDecode mỗi save; (2) `_pruned` chỉ sort khi vượt ngưỡng, giữ `seenAt` đã sort; (3) (tuỳ chọn) encode trong `Isolate.run` như feed_cache đã làm. Mức P2 (không crash, nhưng đúng là write-amplification + main-thread).
- **P2 — `LocalReadingsStore.record` cũng READ-WRITE TOÀN LIST mỗi chương.** `local_readings.dart:51-62`: `_raw(source)` (jsonDecode cả list :65-74) → removeWhere+insert → `setString` jsonEncode toàn list (cap 200 entry, mỗi entry kèm `book.toStore()` snapshot ~vài KB → file có thể 500KB+). Frequent path: reader_page.dart:323 (mỗi chương mới) + :367 (mỗi chương từ cache). **Không debounce** — nhưng tần số = mỗi chương (vài giây đến phút), không mỗi cuộn, nên nhẹ hơn progress store. Server push có throttle 30s (metruyen_api.dart:275-285) nhưng local record KHÔNG. Tác động: encode 500KB JSON mỗi chương trên main. Mức P2 (tần thấp hơn nên P2 chứ không P1); fix tương tự: in-memory cache của list + ghi nền.
- **P3 — race read/write:** cả 2 store đều "read → modify → write" không lock. Trong 1 isolate (main) Dart single-thread nên không data race thật; rủi ro = 2 future `save`/`record` chạy xen (ví dụ `_keeper.flush()` :351 + timer 500ms fire gần như cùng lúc) — mỗi future đọc table **cũ** lúc bắt đầu → write sau có thể đè write trước (lost update). Thực tế giá trị gần như trùng (offset/ratio liên tục) nên ảnh hưởng nhỏ; progress store không có guard. Ghi nhận P3.
- **feed_cache.dart — ĐẠT, không cần fix (gần như).** TTL 10min / stale 60s (feed_cache.dart:22-25) rõ; read + write đều `Isolate.run` (:49, :71) nên encode/decode feed to (vài trăm truyện) không main; catch-all :52/:73 coi hỏng = miss (không crash). **P3 (nit):** không versioning schema ngoài `feed_v1_` prefix (đã có :32, đủ); không lock — 2 lần load đồng thời cùng key (home refresh + tab mount) có thể ghi 2 lần, idempotent nên vô hại. `CachedFeed.toJson` :102-109 bỏ `status` enum → lưu string `statusName` — ổn. Không có in-memory layer: mỗi `read` là getString (file I/O) + isolate decode; home_page gọi :58 mỗi lần mount tab — chấp nhận, nhưng nếu tab home mount thường xuyên nên có in-memory snapshot theo (sourceId, filterKey) để bỏ hẳn I/O lần 2+. P3 tối ưu.
- **SharedPreferences làm nền cho cả 3 store** (prefs.dart:134,138) — SP trên Flutter là single key-value store (file 1), nên mỗi `setString` của progress store (500ms) thực chất ghi qua SP backend; kết hợp write-toàn-bảng ở trên → write-amplification kép. Đây là lý do chính nên ưu tiên in-memory cache cho 2 store (Góc 3 P2).

**Kết luận vòng 48 (agent):** 2 phát hiện đáng chú ý mới: **P2 metruyencv decrypt AES-256-CBC sync trên main** (metruyencv_mapper.dart:95, chưa có isolate như metruyenchu) và **P2 write-amplification trên main trong ReadingProgressStore (mỗi 500ms khi cuộn: decode+prune-sort+encode toàn bảng 400 entry)** + **LocalReadingsStore (mỗi chương, toàn list 200 entry)** — cả hai nên có in-memory cache + encode nền. Skeleton P2 (14–36 AnimationController mỗi skeleton-tree → 1) đã xác nhận file:line (skeleton.dart:30-35). metruyenchu crypto ĐẠT, download_sections sạch, feed_cache đạt. Không có P1 mới.

Không sửa code, không commit. (self-append vòng 48 OK)
