# Review — Reader / Reading / Search (UI-UX + Performance)

> Ngày: 2026-08-19 · Độc lập review 3 file chưa được cover sâu (batch trước chỉ cover home/detail/image_cache/feed_cache). Đã đối chiếu code thật + dependency. CHỈ ý kiến, không sửa.

## Tổng
Cả 3 màn **sạch về state/lifecycle**: dispose controller/listener/timer đủ, generation-guard chống stale result, isolate parsing đúng chỗ. Không có rò rỉ đáng kể. Các điểm dưới là tinh chỉnh UX/perf, không phải bug nặng — trừ **2 lỗi UX lặp lại** (load-more thất bại im lặng) đáng sửa cùng lúc.

## reader_page.dart
- `547-560` — 2 vùng `_TapZone` prev/next **không có `Semantics`** (GestureDetector trần, `HitTestBehavior.translucent`). Screen reader không tìm được "Chương trước/Sau" bằng chạm phần nội dung; chỉ còn cách dùng nút `Trước/Sau` ở bottom bar. → Fix: thêm `Semantics(label:'Chương trước'/'Chương sau', button:true)` quanh mỗi zone, hoặc bỏ zone vô hình vì bottom bar đã có sẵn.
- `647-652` — icon chevron của `_TapZone` vẽ `alpha 0.28` chồng lên cột chữ (trong `_buildBody`) → decorative wallpaper, nhưng **thiếu `ExcludeSemantics`** nên screen reader có thể trỏ vào icon mờ vô nghĩa. → Fix: bọc `ExcludeSemantics`.
- `410` — `onChanged: (next) => setState(() => _settings = next)` rebuild **toàn trang mỗi nấc slider**. Vì `_settings` thay đổi → `_buildBody` (`504-505`) rebuild cả `ListView` đoạn văn (chương dài = hàng trăm `Text` re-layout) mỗi frame kéo. Chấp nhận cho live-preview, nhưng chương dài kéo slider cỡ chữ sẽ giật. → Fix: cô lập vùng text vào widget chỉ rebuild khi `fontSize/lineHeight` đổi thực sự (vd `ValueListenableBuilder` trên style thay vì cả `Scaffold`), hoặc debounce onChanged (timer ngắn đọc lại vùng paragraph).
- `504-505` — `paragraphStyle`/`titleStyle` recompute mỗi lần `_buildBody` rebuild (mỗi cái `font.apply` = `TextStyle.copyWith`). Đã hoist khỏi `itemBuilder` (tốt), nhưng vẫn tạo lại mỗi build trang. → Minor: cache theo `_settings`.
- `661-732` (`_ReaderSkeleton`) — 9 `AnimationController.repeat(reverse:true)` chạy vô hạn lúc loading, **bỏ qua `MediaQuery.disableAnimations`** (reduced-motion) + không có semantics. → Fix: tắt pulse khi `disableAnimations`.

## reading_page.dart
- `138-140` — **prefetch cover sai cỡ/URL**: `prefetchCovers(_readings.take(8))` dùng default (`poster.cover ?? poster.list` @ `maxWidth 720`, `image_cache.dart:62`), nhưng mọi tile trên màn này render `StoryListTile → StoryCover(url: poster.list, width:66)` decode @ `decodeWidth(context,66)` (`app_cover.dart:85`). → prefetch bytes ra 1 key disk-cache khác, **không trúng** key tile dùng. (Tương phản `search_page.dart:112-117` pass đúng `urlOf:(s)=>s.poster.list, width:198`.) → Fix: `urlOf:(s)=>s.poster.list, width:66` hoặc bỏ.
- `131-132` + `154-211` — **load-more thất bại im lặng**: lỗi `ApiException` → set `_error`, nhưng body chỉ hiện `ErrorView` khi `_readings.isEmpty`; list còn phần tử thì lỗi vô hình (không toast), `_hasMore` vẫn `true` → "retry" chỉ là scroll lại. → Fix: `SnackBar` (hoặc footer Retry) khi phân trang lỗi mà list còn phần tử; cũng nên feedback khi `remaining==0`.
- `127` — `_hasMore = list.isNotEmpty` chỉ dừng khi page rỗng; server trả page cuối non-empty thì phí 1 request thừa. → Minor: so với page size.

## search_page.dart
- `118-119` + `188-193` — **load-more thất bại im lặng** (giống reading_page): page-2 lỗi set `_error`, nhưng `_results.isNotEmpty` nên không hiện `ErrorView`; user không thấy gì, phải scroll lại. → Fix: `SnackBar`/footer Retry.
- `65-68` + `153` — **debounce vs `onSubmitted` double-fire**: `_onChanged` arm timer 350ms, `onSubmitted: _search` (`153`) gọi `_search` ngay không cancel timer đang chờ → cả 2 path chạy `_search` liền nhau (guarded bởi `q==_query` + `_generation` nên không hỏng, nhưng phí request + nhảy page). → Fix: `_onSubmitted` cancel `_debounce` trước.
- `104` — `_hasMore = fresh.isNotEmpty && list.isNotEmpty`: gán `false` khi `fresh` rỗng (API lặp id đã thấy giữa page) → dừng phân trang sớm dù page sau còn kết quả. → Minor: base trên `list.isNotEmpty`.
- `138-141` (`_clear`) — `_controller.clear()` cháy `onChanged` → lên lịch `_search('')` 350ms, rồi `_clear` cũng gọi `_search('')` đồng bộ. Duplicate empty-search là no-op (`q==_query`), nhưng **timer chưa bao giờ cancel**. → Minor: cancel `_debounce` trong `_clear`.
- `76` + `102-104` — query mới clear `_results` nhưng `ScrollController` giữ offset cũ → list ngắn hơn có thể hiện blank đến khi layout ổn. → Minor: `jumpTo(0)` sau `_results.clear()` trong `_search`.

## Không phải bug (đã loại trừ)
- reader: `ValueListenableBuilder<double>` trên `keeper.ratio` (`457-467`) scoped rebuild chỉ vào chữ `%` — cuộn không rebuild cả trang. `_keeper/_lifecycle/_scroll` dispose đủ (`148-154`); `_pageTurnFeedback` non-blocking; paragraph style hoist khỏi itemBuilder — đúng.
- reading: lifecycle `60-66` đầy đủ; generation guard `144` chống stale page; `RefreshIndicator` giữ scroll (không clear list trước).
- search: `_debounce/_controller/_scroll` dispose (`48-54`); `_generation`/`_current` giữ `finally` của request cũ không clear cờ loading mới; nút clear suffix scoped `ListenableBuilder` (`159-167`) nên gõ phím không rebuild list; `keyboardDismissBehavior: onDrag` đúng.
- Không rò controller/listener/timer; không có work nặng trên UI thread trong build.

## Ưu tiên đề xuất
| # | Mục | Impact | Cost | File |
|---|-----|--------|------|------|
| R1 | Fix load-more im lặng (SnackBar/footer) — làm CHUNG cho reading + search | UX cao, sửa 2 nơi | Nhỏ | reading_page + search_page |
| R2 | Prefetch cover đúng `poster.list @66` (hoặc bỏ) | RAM + cache-hit | Nhỏ | reading_page:140 |
| R3 | Cô lập/loại rebuild toàn trang khi kéo slider cỡ chữ (chương dài) | Mượt reader | Trung | reader_page:410 |
| R4 | Semantics `_TapZone` + `ExcludeSemantics` icon mờ | Accessibility | Nhỏ | reader_page:547,647 |
| R5 | Debounce vs onSubmitted double-fire + cancel timer ở _clear | Ít request thừa | Nhỏ | search_page |
| R6 | `jumpTo(0)` sau clear kết quả | UX nhỏ | Rất nhỏ | search_page:104 |
