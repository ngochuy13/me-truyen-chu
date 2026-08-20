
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
