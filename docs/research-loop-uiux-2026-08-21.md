# Research Loop — UI/UX & Performance
**Ngày:** 2026-08-21 00:01 +07 · **Chế độ:** backup launchd (session đóng)

## Vòng 6 — UI/UX scan (2026-08-21 00:01 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/source/source_http.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/truyenchutop/truyenchutop_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/ztruyen/ztruyen_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/firebase_auth_rest.dart
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-21 00:48 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-21 01:35 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/detail_page.dart
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-21 · slot 330972 (2026-08-21 01:39 +07)
> Chủ đề: **Trong metruyen_moi/lib/services/metruyen_api.dart: đánh giá bộ TTL-cache _Entry — có prune entry hết hạn không? Rò RAM phiên? Cho file:line + P1/P2/P3.**
Đã đọc toàn bộ `metruyen_api.dart` (354 dòng) + các call-site liên quan. Có vấn đề thật, không phải giả định.

---

# Review: TTL-cache `_Entry` — `metruyen_moi/lib/services/metruyen_api.dart`

## P1 — Không hề prune entry hết hạn → cache phình đơn điệu suốt phiên

`_Entry` (`metruyen_api.dart:346-354`) chỉ có getter `fresh`, **không có bất kỳ `remove` / `removeWhere` / maxSize / LRU / sweep nào trong cả file**.

Mấu chốt nằm ở đường đọc — cả 6 chỗ đều cùng một mẫu: stale → gọi mạng → **ghi đè cùng key**, chứ không xoá:

| Cache | Khai báo | Đường ghi |
|---|---|---|
| `_detailCache` | `:42` | `:166-174` |
| `_chapterListCache` | `:146` | `:225-236` |
| `_relatedCache` | `:151` | `:208-221` |
| `_chaptersP1Cache` | `:155` | `:191-204` |
| `_categoriesCache` | `:160` | `:176-183` |
| `_readingsP1Cache` | `:306` | `:308-321` |

Hệ quả: key được **mở lại** thì tự thay mới (ổn), nhưng key **không bao giờ mở lại** thì `_Entry` chết nằm lại vĩnh viễn. Số key = số truyện người dùng chạm trong phiên → tăng đơn điệu, không có trần.

**Tác động thật, có định lượng:** `MeTruyenApi` là singleton vòng đời app (`main.dart:72`, chỉ `dispose` lúc app teardown `main.dart:109`). Nặng nhất là `_chapterListCache` vì `fetchChapterSelectList` giữ **trọn** mục lục — `tieuthuyet_backend.dart:142-156` lặp tải *tất cả* trang (15 chương/trang) rồi cache nguyên khối. Một truyện 3000 chương = 3000 `ChapterNavItem` (`models/chapter.dart:25-38`, mỗi item 2 String + int + bool) giữ mãi dù TTL 10 phút đã hết từ lâu. Lướt vài chục truyện dài trong một phiên là vài MB nằm chết.

Điểm xả **duy nhất** là `switchSource` (`:67-72`) — phụ thuộc người dùng có đổi nguồn hay không.

> Ghi chú trung thực: `dispose()` (`:340-344`) không clear cache, nhưng đây **không** phải leak — object chết thì map chết theo. Không tính là finding.

**Hướng sửa (kèm dọn DRY):** hiện có 6 map + 6 khối `(_xCache[_source.id] ??= {})[k] = _Entry(v, DateTime.now().add(_ttl))` lặp gần y hệt. Gom thành một `_TtlCache<T>` với `maxSize` + eviction LRU, prune stale ngay trên đường đọc:

```dart
class _TtlCache<T> {
  _TtlCache(this.ttl, {this.maxSize = 64});
  final Duration ttl;
  final int maxSize;
  final _map = <String, _Entry<T>>{}; // insertion-order = LRU order

  T? get(String key) {
    final hit = _map[key];
    if (hit == null) return null;
    if (!hit.fresh) { _map.remove(key); return null; } // prune tại chỗ
    return hit.value;
  }

  void put(String key, T value) {
    _map..remove(key)..[key] = _Entry(value, DateTime.now().add(ttl));
    _map.removeWhere((_, e) => !e.fresh);              // sweep cơ hội
    while (_map.length > maxSize) _map.remove(_map.keys.first); // trần cứng
  }
}
```

---

## P2 — `_readingsP1Cache` vô hiệu hoá cả revalidate lẫn pull-to-refresh của tab "Đang đọc"

`recordReading` (`:259-277`) ghi local + đẩy server nhưng **không** invalidate `_readingsP1Cache` (`:306`, TTL 30s tại `:303`). Hai đường refresh đều bị nuốt:

1. **Revalidate khi quay lại tab.** `main.dart:199` ghi rõ ý định: *"Mở lại tab 'Đang đọc' -> revalidate ngầm để thấy truyện vừa đọc"* → `main.dart:209` bắn trigger → `reading_page.dart:78` gọi `fetchReadings(page: 1)` → trúng cache 30s → **người dùng vẫn thấy chương cũ**. Cache đang phá đúng cái tính năng mà comment tuyên bố.
2. **Kéo tay.** `RefreshIndicator` (`reading_page.dart:175`) → `_refresh` (`:106`) reset `_page = 1` → `_loadMore` (`:118`) → cũng vào đúng nhánh cache (`metruyen_api.dart:311-320`). Spinner quay xong trả lại y nguyên list cũ — cử chỉ refresh tường minh của người dùng thành no-op tới 30s.

Phạm vi: chỉ nguồn `readingSync` + đã đăng nhập (`_syncsToServer`, `:296`); nguồn cục bộ đọc thẳng store (`:319-321`) nên không dính.

**Sửa:** `_readingsP1Cache.remove(_source.id)` trong `recordReading`, **và** thêm cờ `forceRefresh` cho `fetchReadings` để pull-to-refresh bỏ qua cache.

---

## P3 — `switchSource` clear sạch mọi cache dù cache đã key theo nguồn

`:67-72` xoá cả 6 map, comment `:67` giải thích *"dữ liệu cũ thuộc nguồn khác — bỏ kẻo lẫn"*. Nhưng mọi map **đã** key theo `_source.id` (`:42, 146, 151, 155, 160, 306`) — dữ liệu hai nguồn không thể lẫn. Việc clear vứt luôn cache còn hạn của các nguồn khác: A→B→A phải tải lại từ đầu, triệt tiêu chính lợi ích của thiết kế key-theo-nguồn.

**Lưu ý thứ tự sửa:** đây đang là thứ *duy nhất* chặn RAM phình (P1). Chỉ bỏ clear sau khi đã có prune/LRU.

---

## Tóm tắt

| # | Vấn đề | Vị trí | Mức |
|---|---|---|---|
| 1 | `_Entry` không bao giờ prune, không trần size → phình cả phiên | `:42,146,151,155,160,306` + `:346-354` | **P1** |
| 2 | `_readingsP1Cache` nuốt revalidate + pull-to-refresh, hiện tiến độ cũ | `:259-277`, `:303-321` | **P2** |
| 3 | `switchSource` clear thừa dù đã key theo nguồn | `:67-72` | **P3** |

Trả lời trực tiếp hai câu hỏi: **không**, không có prune entry hết hạn ở bất kỳ đâu; **có**, rò RAM phiên thật — bounded bởi số truyện người dùng chạm chứ không bởi TTL, và nặng nhất ở mục lục đầy đủ trong `_chapterListCache`.

Không sửa file nào theo yêu cầu.

## Vòng 1 — UI/UX scan (2026-08-21 02:21 +07)
      68
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 2 — UI/UX scan (2026-08-21 03:06 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/utils/image_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/account_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/app_cover.dart
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-21 03:52 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/feed_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_crypto.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/epub/epub_download_service.dart
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-21 04:38 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-21 · slot 330974 (2026-08-21 04:47 +07)
> Chủ đề: **Trong metruyen_moi/lib/pages/home_page.dart + services/source: đánh giá prefetch ảnh cover đúng cỡ, RepaintBoundary, Semantics. Cho file:line + còn thiếu gì.**
## Vòng 5 — UI/UX scan (2026-08-21 05:24 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download/download_sections.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/skeleton.dart
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 6 — UI/UX scan (2026-08-21 06:10 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/source/source_http.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/truyenchutop/truyenchutop_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/ztruyen/ztruyen_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/firebase_auth_rest.dart
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-21 06:55 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-21 07:41 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/detail_page.dart
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-21 08:26 +07)
      68
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 2 — UI/UX scan (2026-08-21 09:12 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/utils/image_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/account_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/app_cover.dart
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
Đã đọc code thật. Có vấn đề thật — dưới đây là kết luận.

# Review: prefetch cover / RepaintBoundary / Semantics — `metruyen_moi`

## P1 — `prefetchCovers` giữ `ImageStreamListener` vĩnh viễn → bitmap bị ghim ngoài giới hạn `ImageCache`

`lib/utils/image_cache.dart:55-57` `addListener(...)` mà **không bao giờ** `removeListener`.

Flutter giữ ảnh trong `_liveImages` chừng nào listener count chưa về 0 (`painting/image_cache.dart:295-306`), và `_checkCacheSize` (`:490-505`) chỉ evict `_cache` — **`_liveImages` không có trần**.

Comment tự biện minh ở `image_cache.dart:46-49` ("số prefetch có chặn <=10") sai với call site thực tế:
- `pages/home_page.dart:167` — 6 ảnh **mỗi trang**, list cuộn vô hạn
- `widgets/related_stories.dart:58` — 8 ảnh mỗi lần mở detail
- `pages/reading_page.dart:139` — 8 ảnh

**Tác động:** cuộn 20 trang home = ~120 entry × 720×960×4B ≈ **300MB ghim, không evict được**. Chỉ giải phóng khi đổi nguồn (`main.dart:85`). Máy RAM thấp → OOM/jank.

**Fix:** làm như `precacheImage` — `removeListener` ngay trong callback. Ảnh rơi về `_cache` (vẫn cache, vẫn nhanh) nhưng LRU evict được.

## P1 — Cỡ prefetch 720 **không khớp** cỡ render thật → decode thừa, không tái dùng

Key của `CachedNetworkImageProvider` gồm cả `maxWidth` (`cached_network_image-3.4.1/.../cached_network_image_provider.dart:178-187`). Nên `(url, 720)` ≠ `(url, 66*dpr)` — **hai entry khác nhau**.

Mobile **luôn 1 cột** (`utils/responsive.dart:25-31`, `medium = 720`) → `StoryListTile` → `StoryCover(width: 66)` (`widgets/story_list_tile.dart:41-46`) → decode `66*dpr ≈ 198` (`widgets/app_cover.dart:85`). Prefetch ở `home_page.dart:74/100/167` dùng mặc định **720** → ảnh prefetch **không phục vụ list, một cái nào cũng không**.

Chỉ 6 hero (`home_page.dart:253`) đi nhánh `width == null` → `decodeWidth(≈346, cap 720)` — và chỉ khớp 720 khi `dpr ≳ 2.1`. Máy 2x (346×2=692) và desktop (dpr 1, 4 cột, ô ~282px) → **mismatch toàn bộ**.

Kèm theo: disk cache tạo key riêng `resized_w720_<url>` (`flutter_cache_manager/.../image_cache_manager.dart:37-41`) và **ghi lại dưới dạng PNG** (`:100-107`) — mỗi cover JPEG sinh thêm một PNG 720px trên đĩa.

**Đính chính comment `image_cache.dart:34-36`:** prefetch cỡ nhỏ **không** khiến hero "phải tải lại ảnh gốc". `_fetchedResizedFile` fetch bản gốc theo `originalKey` (`image_cache_manager.dart:124-138`) — file gốc dùng chung, chỉ khác bước resize local. Tức lý do bump lên 720 dựa trên tiền đề sai, và cái giá là decode + PNG thừa.

**Fix:** prefetch theo cỡ render thật của màn hình gọi (`decodeWidth(context, 66)` cho list, `decodeWidth(context, heroW)` cho hero), hoặc bỏ hẳn `maxWidth` khi prefetch (chỉ warm file gốc).

## P2 — `_HeroCard` Semantics **mất action tap**

`pages/home_page.dart:618-624`: `Semantics(button: true, label: ..., excludeSemantics: true)`.

`excludeSemantics: true` = *"all child semantics nodes are ignored"* (`flutter/.../widgets/basic.dart:4262-4265`) → `SemanticsAction.tap` của `InkWell` (`home_page.dart:632`) bị loại. Node được đọc là "button" nhưng **không mang action tap nào**.

**Tác động:** TalkBack/VoiceOver đọc "Mở truyện X, nút" nhưng double-tap không kích hoạt được → hero carousel không dùng được bằng screen reader.

**Fix:** thêm `onTap: onTap` vào chính `Semantics` (giữ nguyên `excludeSemantics`).

## P2 — `StoryListTile` / `StoryPosterCard` không có Semantics

Grep toàn `lib/`: chỉ có `pill_choice.dart:36`, `home_page.dart:587`, `home_page.dart:618`, `reader/reader_settings_controls.dart:61`.

`widgets/story_list_tile.dart:13-82` (và `:85+`) không bọc gì → screen reader đọc rời rạc từng node: tên → tác giả → điểm → số chương, không có nhãn hành động.

Đây là **99% nội dung home trên mobile**, trong khi 6 hero lại được làm kỹ — lệch ưu tiên.

**Fix:** `MergeSemantics` + `Semantics(button: true, label: ...)` đặt một lần trong `GlassCard(onTap:)` để mọi tile dùng chung (DRY).

## P2 — `Poster` vứt biến thể ảnh nhỏ (tầng sources)

`models/story.dart:137-145`: `Poster.list == Poster.cover == url`. Hệ quả: `urlOf` + `_preferCover` (`image_cache.dart:31, 61-62`) là **code chết** — mọi nhánh trả cùng URL. `search_page.dart:112-117` tưởng đang prefetch "biến thể nhỏ" nhưng thực ra vẫn cùng URL.

`services/sources/metruyencv/metruyencv_mapper.dart:138-145`: API trả object nhiều cỡ `['600','300','default','150']` nhưng mapper **luôn lấy '600'** → tile 66px tải file 600px. Đây là chỗ duy nhất làm "đúng cỡ" được ở tầng nguồn (nguồn khác chỉ có 1 URL, xem `*_mapper.dart` còn lại).

`services/source/` (tầng abstract: `source_mapper.dart`, `novel_source.dart`, `source_http.dart`…) **không đụng gì tới ảnh** — không có vấn đề ở đó.

## P3 — còn thiếu

| # | Chỗ | Vấn đề |
|---|---|---|
| 1 | `home_page.dart:491, 506-510` | Carousel tự lật 5s, `_paused` chỉ set khi drag. Không đọc `MediaQuery.disableAnimations`/`accessibleNavigation`, không có nút pause → WCAG 2.2.2. TalkBack đang focus card `i` thì 5s sau nội dung đổi dưới chân. |
| 2 | `home_page.dart:585-606` (`_HeroDots`) | `AnimatedContainer` 200ms mỗi lần lật, nằm trong `SliverToBoxAdapter` (`:251`) — sliver này **không** tự thêm RepaintBoundary → mỗi lần đổi dot repaint chung layer với `_listControls` (`:257`). Bọc `RepaintBoundary` là win rẻ. |
| 3 | `search_page.dart:115` | `width: 198` hardcode = `66*3`, sai trên mọi dpr ≠ 3. Nên dùng `decodeWidth(context, 66)`. |
| 4 | `app_cover.dart:107` | RepaintBoundary ở đây **lồng bên trong** boundary mà `SliverList.separated`/`SliverGrid.builder`/`PageView.builder` đã tự thêm (`addRepaintBoundaries` mặc định `true`). Vẫn có lợi lúc `fadeIn 200ms` (`:130`) nên **giữ được** — chỉ lưu ý comment `:104-105` mô tả quá công lao. |

**Đánh giá tổng:** RepaintBoundary về cơ bản **ổn** (chỗ nóng nhất — từng bìa — đã có; hai chỗ ở `detail_page.dart:267/327` cũng đúng). Semantics **làm đúng ở hero nhưng hero lại hỏng action tap, còn list chính thì bỏ trống**. Prefetch **là chỗ yếu nhất**: sai cỡ trên mọi cấu hình trừ hero-trên-máy-3x, cộng với rò decoded bitmap không có trần.

## Vòng 3 — UI/UX scan (2026-08-21 09:58 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/feed_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_crypto.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/epub/epub_download_service.dart
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-21 10:43 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-21 · slot 330978 (2026-08-21 10:54 +07)
> Chủ đề: **Trong metruyen_moi/lib/widgets/ (app_cover, skeleton) + image_cache.dart: decode-width, cache size RAM, skeleton. Cho file:line + P1/P2/P3.**
Đã đọc code thật. Dưới đây là kết luận.

# Review: `widgets/app_cover.dart`, `widgets/skeleton.dart`, `utils/image_cache.dart`

## P1 — `prefetchCovers` ghim bitmap trong RAM vĩnh viễn và **AppCover không bao giờ dùng lại**

`utils/image_cache.dart:50-57`

Hai sự thật đã verify trong source package:

**1. Sai cache key → 0% tái dùng memory cache.**
- Đường widget: `CachedNetworkImage(memCacheWidth: decode)` (`app_cover.dart:126`) → octo_image `ResizeImage.resizeIfNeeded` (`octo_image-2.1.0/lib/src/image/image.dart:205`) → key kiểu **`ResizeImageKey`** (`flutter/lib/src/painting/image_provider.dart:796,1254`).
- Đường prefetch: resolve `CachedNetworkImageProvider` trần → key kiểu **`CachedNetworkImageProvider`** (equality tại `cached_network_image_provider.dart:176-187`).

Hai kiểu key khác nhau → **không bao giờ khớp**. Comment `image_cache.dart:47-49` ("ImageInfo decode xong nằm lại trong ImageCache — bìa hiện ngay khi cuộn tới") không đúng: chỉ file download gốc được tái dùng, còn ảnh đã decode thì widget **decode lại lần hai**.

**2. Listener không bao giờ gỡ → ảnh nằm ngoài LRU.**
`_trackLiveImage` (`flutter/lib/src/painting/image_cache.dart:295-306`) giữ keep-alive handle cho tới khi listener cuối bị gỡ. Code `image_cache.dart:55-57` add listener rỗng và **không bao giờ remove** → entry ở lại `_liveImages` mãi. `_checkCacheSize` (`image_cache.dart:498`) chỉ duyệt `_cache`, nên trần 100 MiB **không chạm tới** đống này.

**Tác động định lượng:** 720×~960×4B ≈ **2.76 MB/bìa**. Các call site: `home_page.dart:74` (10) + `:100` (10) + `:167` (+6/trang), `reading_page.dart:139` (8), `search_page.dart:112` (8), `related_stories.dart:58` (8). Một phiên dùng bình thường (mở home, cuộn 3-4 trang, vào 1-2 detail, search) ghim **30–40 bitmap ≈ 80–110 MB không thể evict**, cộng thêm một lượt decode thừa cho mỗi bìa. Comment `image_cache.dart:49` ("<=10 nên không lo rò rỉ") sai vì hàm được gọi lặp với list khác nhau. Chỉ `main.dart:84-85` (đổi nguồn) mới giải phóng.

**Fix:** giữ ref listener và `stream.removeListener(l)` ngay trong `onImage`/`onError`; và prefetch đúng shape widget dùng — `ResizeImage.resizeIfNeeded(width, null, CachedNetworkImageProvider(url, maxWidth: width))` — để rơi vào cùng một key.

---

## P2 — Ảnh nền header bị blur vẫn decode ở trần 720

`widgets/app_cover.dart:88-100` · `pages/detail_page.dart:441-446`, `557-562`

`detail_page` truyền `width: null` → nhánh `LayoutBuilder` → `maxW` = bề rộng màn hình (390×3 = 1170) → `clamp(1, 720)` = **720**. Comment ngay trên đó ("Ảnh nền bị làm mờ -> giải mã cỡ nhỏ là đủ") mô tả ý định, nhưng code đang decode ở cỡ **lớn nhất có thể**: 2.76 MB RAM + một lượt decode full cho một ảnh nằm sau `BackdropFilter(sigma 10)`.

`AppCover` không expose đường nào để hạ cap, dù `decodeWidth` (`image_cache.dart:11`) đã có sẵn tham số `cap`.

**Fix:** thêm `final int decodeCap` vào `AppCover` (default 720), forward vào `decodeWidth(context, ..., cap: decodeCap)`; `detail_page:442`/`:558` truyền `decodeCap: 240`.

---

## P2 — `width: 198` hardcode, lệch key trên máy dpr ≠ 3

`pages/search_page.dart:112`

`198` = `66 × 3` — chỉ đúng khi devicePixelRatio là 3. Kết quả search render `StoryListTile` → `StoryCover(width: 66)` (`story_list_tile.dart:41-46`, `story_cover.dart:24`) → `decodeWidth` = **132** trên dpr 2 (macOS desktop, nhiều máy Android). Disk key là `'resized_w$maxWidth_$key'` (`flutter_cache_manager-3.4.2/.../image_cache_manager.dart:38-41`) → prefetch tạo file `resized_w198_<url>` mà **không ai đọc**, cộng một lượt resize thừa trên I/O thread.

**Fix:** `width: decodeWidth(context, 66)` (cần context ở chỗ gọi), không viết lại literal.

---

## P3 — `AppCover` dựng cây widget rồi vứt

`widgets/app_cover.dart:82-87`

`Widget image = _cover(...)` chạy **vô điều kiện**, rồi bị ghi đè ở dòng 88-100 khi `width == null`. Mỗi lần build hero / poster card / header detail đều allocate thừa `RepaintBoundary` + `ClipRRect` + `SizedBox` + `CachedNetworkImage` và gọi `decodeWidth` cho một cây không bao giờ mount.

**Fix:** early return theo đúng quy ước dự án:
```dart
if (width == null) {
  return LayoutBuilder(builder: (context, c) => ...);
}
return _cover(image: _image(placeholder, decodeWidth(context, width!)));
```

---

## P3 — DRY: placeholder bìa bị copy nguyên khối

`widgets/app_cover.dart:24-35` ≡ `widgets/skeleton.dart:97-107`

`CoverSkeletonBody` giống hệt thân `CoverPlaceholder` từng dòng (cùng gradient `surfaceContainerHighest`→`surfaceContainerHigh`, cùng `Icons.menu_book_rounded`, cùng `scheme.outline`, cùng `size: 24`). Comment `skeleton.dart:62-63` tự thừa nhận là "giữ nguyên mã màu placeholder bìa" — nhưng bằng cách chép lại. Đổi tông ở một nơi là lệch nơi kia.

**Fix:** `CoverSkeletonBody` gọi thẳng `CoverPlaceholder(scheme: Theme.of(context).colorScheme)`.

---

## P3 — Mỗi `SkeletonBox` một `AnimationController` riêng

`widgets/skeleton.dart:28-35`

`HomeSkeleton(columns: 4)` → `itemCount: columns * 3` = 12 × `StoryGridSkeleton` × 3 `SkeletonBox` = **36 Ticker độc lập** + 36 `OpacityLayer` (RenderOpacity luôn push compositing layer) ngay ở frame first-load — đúng lúc máy đang bận parse response. `DetailSkeleton` là 8.

Điểm tốt: `AnimatedBuilder` có truyền `child` nên `Container` không rebuild, chỉ `Opacity` — cái này đã đúng. Chi phí nằm ở số ticker + số layer.

**Fix:** một controller dùng chung ở gốc skeleton (InheritedWidget hoặc `TickerProviderStateMixin` ở `HomeSkeleton`/`DetailSkeleton`), các box dùng `FadeTransition` trên cùng `Animation`.

---

## Không phải vấn đề (đã kiểm tra, loại)

- `StoryListTileSkeleton` (`skeleton.dart:126`, 66×92 dạng Row) **khớp đúng** `StoryListTile` thật (`story_list_tile.dart:41-45`) — không nhảy layout. (`AspectRatio 3/4` ở `story_list_tile.dart:112` là của `StoryPosterCard`, class khác.)
- `account_page.dart:68` tạo `CachedNetworkImageProvider` trong `build()` — equality theo `(url, scale, maxHeight, maxWidth)` nên vẫn dedupe đúng, không tạo entry mới mỗi rebuild.
- Icon trong `CoverPlaceholder`/`CoverSkeletonBody` vẫn được căn giữa (`Icon` tự bọc `Center`) dù `Container` không set `alignment`.
- `GridView`/`ListView` với `NeverScrollableScrollPhysics` trong skeleton đều nằm trong parent có bounded height — không overflow.

**Thứ tự nên làm:** P1 (`image_cache.dart:50-57`) trước — đây là cái duy nhất có thể gây OOM trên máy tầm trung, và nó làm hỏng luôn lợi ích mà chính hàm prefetch định mang lại.

## Vòng 6 — UI/UX scan (2026-08-21 11:29 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/source/source_http.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/truyenchutop/truyenchutop_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/ztruyen/ztruyen_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/firebase_auth_rest.dart
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-21 12:15 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-21 13:00 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/detail_page.dart
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-21 13:46 +07)
      76
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-21 · slot 330980 (2026-08-21 14:02 +07)
> Chủ đề: **Trong metruyen_moi/lib/services/source/source_http.dart: đánh giá dedup in-flight request, retry/backoff cho chapter GET, và thiếu gì để reader không lỗi khi sóng yếu. Cho file:line + P1/P2/P3.**
Đã đọc code thật. Dưới đây là kết luận.

# Review: `source_http.dart` — dedup / retry / chịu sóng yếu

## Tóm tắt
`SourceHttp` hiện **không có dedup in-flight** và **không có retry/backoff** cho GET. Thứ trông giống retry ở `_sendOverHosts` thực ra là *host failover*, mà 32/33 nguồn chỉ khai đúng một host → vòng lặp chạy đúng 1 lượt, không retry lần nào.

---

## P1 — GET chương không hề có retry: một cú nghẽn = màn hình lỗi

`source_http.dart:123`
```dart
final attempts = method == 'GET' ? hosts.length : 1;
```
`attempts` = số host, không phải số lần thử. Kiểm chứng: 33 nguồn khai `baseUrls`, **32 nguồn trả đúng 1 phần tử** (`[site.baseUrl]` / `const [_kBaseUrl]`), chỉ `metruyencv_backend.dart:52` có 3 host. Với 32 nguồn kia `attempts == 1` → `source_http.dart:124-145` chạy một lượt, `catch` một phát là rơi thẳng xuống `source_http.dart:149` ném `ApiException`.

Tác động cụ thể: `truyenfullz_backend.dart:140` gọi `get(...)` một lần cho nội dung chương → `reader_page.dart:264` → `_load()` bắt `ApiException` (`reader_page.dart:379`) → `reader_page.dart:678` dựng `ErrorView`. Nghĩa là **một lần timeout/reset TCP đơn lẻ trên 3G yếu là người đọc mất chương**, phải tự bấm "Thử lại". Không có backoff, không có jitter, không thử lại lần nào.

Đáng nói: repo đã có sẵn mẫu đúng ở `epub_download_service.dart:55` (`_maxChapterTries = 3`), `:63` (`_failBackoff`), `:304-312` (đếm lỗi + `Future.delayed(_failBackoff * _consecFails)`). Lớp HTTP dùng chung lại không có — logic chịu lỗi nằm nhầm tầng.

## P1 — Không có dedup in-flight: cùng một chương bị GET hai lần song song

`source_http.dart:80-102` (`_send`) và `metruyen_api.dart:246-247` (passthrough thuần) đều không giữ map request đang bay. Không có `Completer`/`Map<String, Future>` nào trong `lib/services`.

Race thật, tái hiện được:
1. `reader_page.dart:375` bắn `unawaited(_prefetchNeighbors())` → `reader_page.dart:287` gọi `fetchChapterContent(next)`.
2. Người dùng bấm "Sau" trước khi prefetch xong → `_goTo` (`reader_page.dart:401`) đọc `_contentCache[id]` → **miss** (prefetch chưa ghi cache, nó chỉ ghi ở `:288` sau khi xong) → `_load()` → `_fetchContent` (`:255`) cũng miss → `:264` bắn **GET thứ hai cho đúng chương đó**.

Trên sóng yếu hai request này tranh nhau băng thông, làm chậm chính cái request người dùng đang chờ. Tệ hơn: `_prefetchNeighbors` có **hai** call site (`reader_page.dart:375` và `:419`) và chỉ lọc bằng `_contentCache.containsKey` (`:281-282`) — bấm "Sau" liên tiếp qua các chương đã cache sẽ gọi lại `_prefetchNeighbors` mỗi lần, sinh thêm request trùng cho cùng một id.

Mẫu dedup đúng đã tồn tại ngay trong file này: `reader_page.dart:224` `return _navFuture ??= _doLoadNav();`. Nó chỉ được áp cho select-list, không được tổng quát hoá cho nội dung chương.

## P2 — 5xx/429 bị coi là "host còn sống" nên không bao giờ được thử lại

`source_http.dart:135-136`
```dart
// Có response (kể cả 4xx/5xx) là host còn sống -> nguồn khoẻ.
healthy.value = true;
```
Có response là thoát vòng lặp, trả thẳng cho `unwrap`. `truyenfullz_backend.dart:68-73` biến mọi non-2xx thành `ApiException` cuối cùng. Hệ quả: **502/503/504 từ CDN và 429 rate-limit — đúng những mã transient nhất — là lỗi vĩnh viễn với người đọc**, dù retry sau 1-2s gần như chắc chắn thành công. `Retry-After` không được đọc ở đâu trong `lib` cả.

Kèm theo, `healthy.value = true` khi máy chủ trả 503 là sai sự thật; cờ này nuôi banner cảnh báo ở `home_page.dart:355-364`.

## P2 — Prefetch lỗi âm thầm lại bật cờ "nguồn đang lỗi" toàn cục

`source_http.dart:148` đặt `healthy.value = false` cho **mọi** request thất bại, không phân biệt foreground hay prefetch. Mà `reader_page.dart:289-291` cố ý nuốt lỗi prefetch ("Prefetch không bắt buộc").

Kịch bản: đọc chương bình thường trên sóng yếu → chương hiện ra OK → prefetch chương kế fail (1 lượt thử, không retry) → `healthy=false` → quay về Home thấy icon `cloud_off` + tooltip *"Nguồn này có vẻ đang lỗi"* (`home_page.dart:360-362`), dù mọi thao tác của người dùng đều thành công. Cờ chỉ về `true` khi có request kế tiếp thành công. Một tối ưu best-effort không nên được quyền hạ cờ sức khoẻ nguồn.

## P2 — `.timeout()` không huỷ socket, và không có đường huỷ khi rời trang

`source_http.dart:129-133`
```dart
final res = await (method == 'GET' ? httpClient.get(...) : httpClient.post(...)).timeout(timeout);
```
`Future.timeout` chỉ bỏ rơi future, **không đóng kết nối bên dưới**. Với `_defaultTimeout = 20s` (`source_http.dart:23`), mỗi request quá hạn vẫn tiếp tục chiếm connection trong pool của `IOClient` và tiếp tục kéo băng thông — đúng lúc sóng yếu nhất, và đúng lúc reader đang có tới 3 request cùng lúc (1 foreground + 2 prefetch từ `Future.wait` ở `reader_page.dart:285`).

Cộng thêm: `reader_page.dart:162-168` (`dispose`) không huỷ request nào — `SourceHttp` không hề có cơ chế huỷ. Thoát reader giữa chừng vẫn để request chạy tới hết.

## P2 — Thiếu tự thử lại khi có mạng trở lại

`connectivity_plus` đã là dependency và đã được dùng ở `epub_download_service.dart:87-110` (nghe `onConnectivityChanged`, `regained` → chạy tiếp hàng đợi). Reader thì không: `reader_page.dart:678` chỉ có `ErrorView(onRetry: _load)` — thủ công 100%. Người đọc đi qua vùng lõm sóng phải tự bấm, dù app đã biết chính xác lúc nào mạng về.

## P3 — `catch (e)` bắt tất, quy mọi lỗi về "không kết nối được"

`source_http.dart:142-144` bọc cả `headers(auth:...)` (`:128`) và `json.encode(body)` (`:132`). Lỗi dựng header hay encode body sẽ bị nuốt, thử host tiếp theo vô ích, rồi báo `'Không kết nối được máy chủ. Kiểm tra mạng.'` (`:149`) — sai hướng chẩn đoán và làm `healthy=false` oan. Nên bắt hẹp (`SocketException`, `TimeoutException`, `http.ClientException`) và để lỗi lập trình nổi lên.

## P3 — DRY: `_prefetchNeighbors` chép lại logic của `_fetchContent`

`reader_page.dart:287` gọi thẳng `widget.api.fetchChapterContent(id)` thay vì đi qua `_fetchContent` (`:254`), nên tự lặp lại phần kiểm cache (`:281-282`) và `_cacheChapter` (`:288`). Hai đường vào cùng một tài nguyên, mỗi đường một bộ quy tắc — cũng chính là lý do lỗ hổng dedup ở P1 tồn tại được. Gộp về một cửa duy nhất là điều kiện cần trước khi thêm dedup.

---

## Thiếu gì để reader không lỗi khi sóng yếu

Xếp theo thứ tự nên làm:

1. **Retry + exponential backoff + jitter cho GET** trong `_sendOverHosts`, tách bạch với vòng failover host (`source_http.dart:123-145`). 2-3 lần thử, chỉ cho GET (POST vẫn giữ nguyên lý do idempotency đã ghi ở `:108-111`).
2. **Coi 429/5xx là retryable** thay vì trả thẳng cho `unwrap` (`source_http.dart:135-141`), có đọc `Retry-After`.
3. **Map dedup in-flight** keyed theo `method+uri` trong `SourceHttp._send`, tổng quát hoá đúng idiom `_navFuture ??=` ở `reader_page.dart:224`. Đặt ở tầng HTTP thì cả prefetch, reader và epub downloader cùng hưởng.
4. **Chỉ foreground mới được hạ `healthy`** — thêm cờ `background`/`bestEffort` cho prefetch (`source_http.dart:148`).
5. **Huỷ được request**: dùng `http.Request` + `Client.send` và `close()` stream khi timeout/`dispose`, để bỏ rơi request không còn giữ socket (`source_http.dart:129-133`).
6. **Tự `_load()` lại khi mạng về** ở `ReaderPage`, tái dùng đúng mẫu `_onConnectivity`/`regained` của `epub_download_service.dart:103-110`.
7. **Hạ ưu tiên prefetch khi mạng yếu** — hiện `Future.wait` bắn 2 request song song (`reader_page.dart:285`) tranh băng thông với chương người dùng đang chờ.

Không có mục nào ở trên là suy đoán — mỗi mục đều gắn với dòng code hiện tại đã dẫn.

## Vòng 2 — UI/UX scan (2026-08-21 14:32 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/utils/image_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/account_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/app_cover.dart
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-21 15:17 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/feed_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_crypto.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/epub/epub_download_service.dart
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-21 16:03 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 5 — UI/UX scan (2026-08-21 16:49 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download/download_sections.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/skeleton.dart
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-21 · slot 330982 (2026-08-21 17:08 +07)
> Chủ đề: **Trong metruyen_moi/lib/services/metruyen_api.dart: đánh giá bộ TTL-cache _Entry — có prune entry hết hạn không? Rò RAM phiên? Cho file:line + P1/P2/P3.**
# Review: TTL-cache `_Entry` trong `metruyen_moi/lib/services/metruyen_api.dart`

**Kết luận ngắn:** có vấn đề thật. `_Entry` chỉ *kiểm tra* hạn lúc đọc, **không hề có prune/evict**. 6 map cache sống trong `MeTruyenApi` — vốn là singleton cả vòng đời app (`main.dart:72`, chỉ dispose khi tắt app) — nên bộ nhớ chỉ tăng, không bao giờ giảm.

---

## P1 — Không có prune: cache phình vô hạn theo phiên, entry hết hạn vẫn giữ RAM

`metruyen_api.dart:355-360`

```dart
class _Entry<T> {
  final T value;
  final DateTime expires;
  bool get fresh => DateTime.now().isBefore(expires);   // :360 — chỉ đọc, không xoá
}
```

`fresh == false` chỉ khiến code **bỏ qua** entry rồi gọi mạng, và chỉ ghi đè khi *đúng cùng key đó* được truy cập lại (`:175-178`, `:237-241`). Truyện xem một lần rồi không quay lại thì entry nằm lại vĩnh viễn. Không có `remove`, không có giới hạn số phần tử, không có LRU, không có hook `didHaveMemoryPressure`. Đường xoá duy nhất là `switchSource()` (`:74-79`) — thao tác người dùng hiếm khi làm.

Các map liên quan: `_detailCache:44`, `_chapterListCache:153`, `_relatedCache:158`, `_chaptersP1Cache:162`, `_categoriesCache:167`, `_readingsP1Cache:313`.

**Nặng nhất là `_chapterListCache:153`** — giá trị là **toàn bộ** mục lục, không phải một trang. Xem `tieuthuyet_backend.dart:142-151`: nó lặp *tất cả* trang (15 chương/trang) rồi trả về `List<ChapterNavItem>` đầy đủ. Với truyện convert 3.000 chương, mỗi item là `id + number + isLocked + name` (tên tiếng Việt có dấu → `TwoByteString`, ~2 byte/ký tự) ≈ 150–250 byte → **~0,5–0,7 MB/truyện**.

**Tác động:** mở reader 20 bộ truyện dài trong một phiên ≈ **10–15 MB giữ chết**, cộng `_detailCache` (`synopsis` dài, ~2–5 KB/truyện, tăng theo *mỗi* trang chi tiết mở ra). Trên Android tầm thấp, phần này đua heap trực tiếp với `imageCache` của bìa truyện → tăng nguy cơ OOM/GC giật ở phiên đọc dài. Và số RAM đó **không trả lại** dù TTL đã hết từ lâu.

**Hướng sửa:** prune lazy khi ghi (`if (map.length > _kMaxEntries) map.removeWhere((_, e) => !e.fresh);`) + trần cứng theo LRU cho `_chapterListCache`/`_chaptersP1Cache`. Gom vào một class `_TtlMap<K,V>` dùng chung cho cả 6 map thay vì 6 lần lặp lại pattern `bySource?[id] ?? fresh ?? put`.

## P2 — `_readingsP1Cache` không xoá khi đăng xuất → đổi tài khoản trong 30s thấy lịch sử đọc của người trước

`metruyen_api.dart:313, 318-327` + `auth.dart:118-125`

`logout()` chỉ null token và xoá session trên `prefs`, **không đụng cache nào của api**. Kịch bản:

1. User A đăng nhập → `fetchReadings(page: 1)` ghi `_readingsP1Cache[_source.id]` (TTL 30s, `:310`).
2. Đăng xuất → `_syncsToServer` false → tạm thời rơi về local, chưa lộ.
3. User B đăng nhập **trong vòng 30s** (rất dễ với đường Google OAuth `loginWithToken`, `auth.dart:79-93`) → `_syncsToServer` true → `hit.fresh` vẫn true → **trả nguyên danh sách "Đang đọc" của user A cho user B**.

Đây là rò dữ liệu giữa tài khoản, không chỉ là hiển thị cũ. Sửa: thêm `api.clearUserScopedCaches()` gọi trong `logout()` và sau `_authenticate`/`loginWithToken`.

*(Đã kiểm tra `Story` — `models/story.dart:4-30` không có field theo người dùng, nên `_detailCache` **không** dính lỗi tương tự.)*

## P3 — Ba điểm nhỏ

- **`dispose()` không clear map** — `metruyen_api.dart:347-350` chỉ huỷ timer + `_impl.dispose()`. Bình thường object được GC nên vô hại, *nhưng* `EpubDownloadService.instance.configure(api: _api)` (`main.dart:77`) giữ ref tĩnh tới chính `_api` này → sau `MyApp.dispose()` toàn bộ cache vẫn bị singleton toàn cục neo lại. Thêm `_detailCache.clear(); ...` vào `dispose()` cho sạch.
- **`_lastServerRead` không reset khi logout/switchSource** — `:287, 293`. Đăng xuất rồi đăng nhập tài khoản khác mà mở đúng chương vừa đọc thì `trackReading` bị bỏ qua tới 30s (tiến độ server của user mới mất lượt ghi đầu). Cửa sổ hẹp, ưu tiên thấp.
- **Lớp key theo nguồn là thừa** — cả 6 map đã key theo `_source.id` *và* bị `.clear()` toàn bộ ở `switchSource:74-79`. Giữ hai lớp `Map<String, Map<String, _Entry>>` không sai nhưng làm mọi call-site phải lặp `(_cache[_source.id] ??= {})[key] = ...`. Khi gom về `_TtlMap` ở P1 thì nên bỏ luôn lớp ngoài.

---

**Ngoài phạm vi câu hỏi nhưng cùng chủ đề:** `FeedCache` (`services/feed_cache.dart`) ghi SharedPreferences theo key `source × status × sex × sort × category` (`:29-32`) và cũng **không bao giờ dọn key cũ** — đó là rò *disk*, không phải RAM, nên tách khỏi P1 ở trên.

## Vòng 6 — UI/UX scan (2026-08-21 17:34 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/source/source_http.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/truyenchutop/truyenchutop_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/ztruyen/ztruyen_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/firebase_auth_rest.dart
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-21 18:20 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-21 19:05 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/detail_page.dart
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-21 19:51 +07)
      76
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-21 · slot 330984 (2026-08-21 20:12 +07)
> Chủ đề: **Trong metruyen_moi/lib/pages/home_page.dart + services/source: đánh giá prefetch ảnh cover đúng cỡ, RepaintBoundary, Semantics. Cho file:line + còn thiếu gì.**
# Review: prefetch cover · RepaintBoundary · Semantics

Đọc thật: `metruyen_moi/lib/pages/home_page.dart`, `lib/utils/image_cache.dart`, `lib/widgets/{app_cover,story_cover,story_list_tile}.dart`, `lib/pages/home/collapsing_hero.dart`, `lib/services/source/*`, `lib/services/sources/*`. Đối chiếu với `cached_network_image-3.4.1`, `flutter_cache_manager-3.4.2`, Flutter SDK 3.44.4 trong `~/WorkPlace/Flutter/flutter`.

**Có vấn đề thật.** 3 nhóm dưới đây, không phải nghi vấn.

---

## P1 — Prefetch ghim bitmap đã decode vĩnh viễn (rò RAM)

`lib/utils/image_cache.dart:50-57` — `resolve()` rồi `addListener(...)` mà **không bao giờ `removeListener`**.

Cơ chế (đã đọc SDK):
- `ImageProvider.resolve` → `ImageCache.putIfAbsent` → `_trackLiveImage` (`painting/image_cache.dart:295-307`) tạo `_LiveImage`, giữ `completer.keepAlive()` (`:593`).
- `_LiveImage` chỉ được gỡ qua `addOnLastListenerRemovedCallback`. Listener không gỡ → entry sống mãi.
- `_checkCacheSize` (`:490-507`) **chỉ trim `_cache`, không đụng `_liveImages`** → `maximumSizeBytes` không cứu được.

Tác động: mỗi bìa ~720×960×4 ≈ **2.7 MB** native, không bao giờ evict. `home_page.dart:172` gọi lại **mỗi trang** (`count: 6`), cộng `:79` + `:105` (10 mỗi lần). Cuộn 10 trang home ≈ 64 entry ≈ **~170 MB ghim**. Chỗ duy nhất giải phóng là `main.dart:84-85` (`clearLiveImages()`) — chỉ chạy khi **đổi nguồn**.

Comment `image_cache.dart:47-49` ("Số prefetch có chặn (<=10) nên giữ listener là phù hợp, không lo rò rỉ") sai ở chỗ: chặn 10 là **mỗi lần gọi**, không phải mỗi phiên.

Fix: dùng `precacheImage(provider, context)` — Flutter gỡ listener trong post-frame (`widgets/image.dart:139-142`, comment của chính Flutter trỏ thẳng vào `ImageCache._liveImages`). Ảnh vẫn nằm `_cache` (evict được), không ghim.

---

## P1 — Prefetch sai cỡ so với thứ home thật sự render trên điện thoại

| | URL | width |
|---|---|---|
| Prefetch `home_page.dart:79`, `:105`, `:172` | `cover ?? list` | **720** (mặc định) |
| Render mobile `home_page.dart:445-456` → `story_list_tile.dart:41-46` → `app_cover.dart:85` | `poster.list` | `decodeWidth(context, 66)` = 66×dpr ≈ **198** |

Mobile là nhánh chính (`responsive.dart:30`: `columns == 1` khi width < 720dp).

Hệ quả đã kiểm chứng:
- **Memory cache trượt hoàn toàn**: key provider có `maxWidth` (`cached_network_image_provider.dart:181,187`) → `maxWidth:720` ≠ `maxWidth:198` → widget không bao giờ chạm entry vừa prefetch. Cái 2.7 MB ở P1 là RAM cho bitmap **không widget nào dùng**.
- **Disk cache tách entry**: `resized_w720_<url>` vs `resized_w198_<url>` (`flutter_cache_manager/image_cache_manager.dart:38-41`) → tile phải decode full-res + resize + ghi PNG **lần hai**. Chỉ file gốc (`originalKey`) dùng chung (`:134-146`), nên lời hơn duy nhất là tiết kiệm request mạng.

`search_page.dart:150-155` đã làm **đúng** (`width: 198, urlOf: poster.list`) — pattern có sẵn, home không dùng. `reading_page.dart:139` cũng sai y hệt (render `StoryListTile` ở `:194` nhưng prefetch mặc định 720).

---

## P2 — `720` là hằng số so với `logicalWidth × devicePixelRatio` → khớp do may

`decodeWidth` (`image_cache.dart:11-14`) phụ thuộc dpr runtime; `prefetchCovers` nhận `int width` cứng. Nên ngay cả hero cũng không chắc khớp:

- Hero card: `viewportFraction 0.92` (`home_page.dart:553`) − padding 6×2 → ~347 logical, `width == null` → `app_cover.dart:88-99` LayoutBuilder → `decodeWidth(347)`.
  - dpr 3 → 1041 → clamp `cap: 720` → **720 ✓**
  - dpr 2 → **694 ✗**; desktop dpr 1 → **347 ✗**
- Lưới desktop 4 cột @1200: ô ≈ 282 logical → 282×dpr, **không bao giờ 720 ✗**
- `related_stories.dart:58`: `_cardWidth = 124` → 124×dpr, prefetch 720 **✗**

→ Comment `image_cache.dart:34-36` và `:40-43` khẳng định "khớp AppCover / hero / lưới desktop / related" là **không đúng** với chính code hiện tại, và sẽ dẫn sai người sửa sau.

Fix gốc: cho `prefetchCovers` nhận width tính từ `decodeWidth(context, ...)` tại call-site (hero `take(6)` một cỡ, phần list một cỡ) thay vì hằng số.

---

## P2 — `CollapsingHeroDelegate` thiếu RepaintBoundary

`lib/pages/home/collapsing_hero.dart:25-33`: `Opacity(opacity: fade)` + `Transform.translate` đổi giá trị **mỗi frame cuộn** trong vùng collapse.

`RenderOpacity` không phải repaint boundary; boundary gần nhất là viewport → **toàn subtree hero được re-record picture mỗi frame**, cộng một offscreen composite của `OpacityLayer`. `RepaintBoundary` trong `app_cover.dart:107` chỉ cứu phần ảnh, còn `Material`/`InkWell`/gradient/2 `Text` của `_HeroCard` (`home_page.dart:707-786`) vẫn vẽ lại.

Fix: `RepaintBoundary(child: child)` ngay trong `build` của delegate — cũng bao luôn `_HeroDots` `AnimatedContainer` (`home_page.dart:675`, animate width 200ms mỗi lần lật trang).

**Còn lại RepaintBoundary thì ổn, không có vấn đề mới**: `SliverList.separated`/`SliverGrid.builder` (`home_page.dart:448,460`) và `PageView.builder` (`:622`) đều `addRepaintBoundaries: true` mặc định → item đã được cô lập đúng.

---

## P2 — Semantics: hero được chăm, list thì không

`_HeroCard` làm đúng chuẩn (`home_page.dart:700-706`): `Semantics(button, label: 'Mở truyện …', hint, excludeSemantics: true)`. `_HeroDots` `ExcludeSemantics` (`:669`) cũng đúng.

Nhưng `StoryListTile` (`story_list_tile.dart:33-81`) — **nội dung chính của home trên mobile** — không có gì. `InkWell` chỉ thêm `Semantics(onTap:)`, **không** `container`/merge (`material/ink_well.dart:1401-1405`). TalkBack đọc ~7 mảnh rời mỗi dòng:

> "Tên truyện" · "Tác giả" · **"4.5"** · "C.1234" · **"12,3K"** · "3 giờ trước" · "Full"

`_RatingRow` (`:242-262`) vẽ 5 `Icon` không `semanticLabel` → không phát ra gì, nên "4.5" trần trụi không rõ là điểm đánh giá; "12,3K" không có đơn vị (lượt xem).

Fix: bê nguyên pattern của `_HeroCard` sang.

## P2 — Hero tự lật 5s, bỏ qua preference trợ năng

`home_page.dart:570-584`. `_paused` chỉ tắt khi người dùng **kéo** (`:588-592`) và bật lại ngay ở `onPageChanged` (`:627-631`) — không có cách dừng hẳn. Vi phạm WCAG 2.2.2 (Pause/Stop/Hide); bật TalkBack thì `_HeroCard` đang focus trôi đi mỗi 5s.

Fix: bỏ qua `_restartTimer()` khi `MediaQuery.accessibleNavigationOf(context)` hoặc `disableAnimationsOf(context)`.

---

## P3 — Vụn

- **Screen-reader nói tiếng Anh trong UI thuần Việt.** `main.dart:126-134` không có `localizationsDelegates`/`supportedLocales`, pubspec không có `flutter_localizations` → `DefaultMaterialLocalizations`. `_FilterMenu` (`home_page.dart:813`) không truyền `tooltip` → `PopupMenuButton` fallback `showMenuTooltip` = **"Show menu"** (`material/popup_menu.dart:1751-1753`). `RefreshIndicator` (`:268`) → **"Refresh"**.
- **`selected:` dùng sai nghĩa.** `home_page.dart:812` `active = !isDefault(current)` đẩy vào `PillChoice` → `Semantics(selected: …)` (`pill_choice.dart:36-38`). Dropdown bị đọc là "selected" chỉ vì giá trị khác mặc định.

---

## Về `services/source` (mục bạn hỏi riêng)

- `lib/services/source/` (`novel_source`, `source_mapper`, `source_http`, `source_capabilities`, `source_registry`, `html_text`): **không có một dòng nào liên quan cover/poster/ảnh**. Không có gì để review về prefetch ở tầng này.
- Chỗ có thật là `lib/services/sources/` (số nhiều) — **P2**: `metruyencv_mapper.dart:138-145` nhận map biến thể `{'150','300','600','default'}` từ nguồn nhưng **luôn lấy `'600'`** rồi ép về một URL. `Poster.list` / `Poster.cover` (`models/story.dart:137-145`) chính là seam sinh ra cho việc này nhưng cả hai đang `=> url` ("hiện chỉ có 1 cỡ"). Kết quả: tile 66dp tải file 600px. Đây là nguồn **duy nhất** có biến thể — ~35 mapper còn lại chỉ có một field `cover`, không sửa được gì ở đó.

---

## Thứ tự nên sửa

1. `precacheImage` thay `resolve+addListener` (P1 rò RAM) — 1 hàm, `image_cache.dart:50-57`.
2. Truyền width theo `decodeWidth(context, …)` cho home/reading; tách hero (`take(6)`) khỏi list (P1 + P2 sai cỡ).
3. `RepaintBoundary` trong `CollapsingHeroDelegate` (P2, 1 dòng).
4. `Semantics` cho `StoryListTile` + tắt auto-advance khi `accessibleNavigation` (P2).
5. Sửa lại 3 comment sai ở `image_cache.dart:34-36`, `:40-43`, `:47-49` — đang khẳng định điều code không làm.

## Vòng 2 — UI/UX scan (2026-08-21 20:37 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/utils/image_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/account_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/app_cover.dart
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-21 21:23 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/feed_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_crypto.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/epub/epub_download_service.dart
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-21 22:08 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 5 — UI/UX scan (2026-08-21 22:54 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download/download_sections.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/skeleton.dart
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-21 · slot 330986 (2026-08-21 23:23 +07)
> Chủ đề: **Trong metruyen_moi/lib/pages/reading_page.dart + search_page.dart + download_page.dart: load-more im lặng & thiếu in-flight guard — đề xuất skeleton/guard tại file:line.**
Đã đọc code thật tại `/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi`.

# Review: load-more & in-flight guard — 3 trang

**Đính chính premise:** `reading_page` và `search_page` **có** in-flight guard (`reading_page.dart:119`, `search_page.dart:124`) và **có** skeleton first-load (`_ReadingSkeletonList:215`, `_SearchSkeletonList:415`). Phần đó không có vấn đề mới. Vấn đề thật nằm ở **error path** của load-more và ở **`download_page` — trang duy nhất không có guard nào**.

---

## P1

### 1. `reading_page.dart:89-91` — `_loading` kẹt `true` vĩnh viễn, load-more chết hẳn
`_revalidate()` bump `_generation` (`:76`), làm `finally` của `_loadMore` đang bay bị vô hiệu (`:134` check `_current(generation)` → false, **không** reset `_loading`). Nhánh success có gỡ hộ (`:87`), nhưng nhánh `ApiException` (`:90`) chỉ set `_error`.

**Kịch bản:** user cuộn đáy → `_loadMore` chạy (`_loading = true`) → user bấm tab "Đang đọc" → `_revalidate` → mạng lỗi → `_loading` mãi `true`. Hậu quả: spinner đáy (`:185-189`) quay vô tận + `:119` return sớm mọi lần → **phân trang chết cho tới khi pull-to-refresh** (`:113` là chỗ duy nhất gỡ).

```dart
// :89 — thêm _loading vào nhánh lỗi
} on ApiException catch (e) {
  if (_current(generation)) setState(() { _error = e.message; _loading = false; });
}
```
Thêm `catch (_)` bao ngoài: `_onRefreshTriggered` (`:68`) không await → non-`ApiException` thành unhandled async error + vẫn kẹt cờ.

### 2. `download_page.dart:63-64` — không hề có in-flight guard, quét thư viện chồng nhau
`_loadList()` không có cờ loading-guard lẫn generation counter (khác hẳn 2 trang kia). Ba nguồn gọi đồng thời: `_onStatus:53` (mỗi truyện tải xong), `_save:60` (**không await**), nút "Làm mới" `:301`.

**Kịch bản:** đổi path → `_save` bắn `_loadList(path cũ đang đọc dở)`; user bấm Làm mới → scan path mới. `Isolate.run` (`:95`) chạy song song, thời gian tuỳ số/kích thước `.epub` → **scan path cũ về sau sẽ ghi đè** danh sách path mới. Bấm "Làm mới" N lần = N isolate cùng inflate toàn bộ thư viện.

```dart
bool _scanning = false;
Future<void> _loadList() async {
  if (_scanning) return;            // guard
  final generation = ++_listGen;    // + chống stale-overwrite
  _scanning = true;
  ...
  if (mounted && generation == _listGen) setState(...);
}
```

---

## P2

### 3. `reading_page.dart:131-132` / `search_page.dart:156-157` — lỗi load-more im lặng, và tự spam lại
`_error` được set nhưng `_buildBody` chỉ render `ErrorView` khi list **rỗng** (`reading_page.dart:158`, `search_page.dart:230`). Lỗi trang 2+ ⇒ spinner tắt, footer về `SizedBox(height: 24)` (`:191` / `:256`), **không một chữ nào**. Tệ hơn: `_hasMore` không đổi ⇒ `_onScroll` (`:101` / `:91`) bắn lại mỗi lần cuộn 1px → storm request vào endpoint đang lỗi.

`home_page.dart:496-538` **đã làm đúng** (`_footer()` có dòng "Không tải thêm được." + nút Thử lại + `— Đã hết —`, kèm comment "thay vì câm lặng"). Hai trang này chỉ cần tách `_footer()` đó ra widget dùng chung — hiện là 4 bản copy của cùng một state machine (home/reading/search/detail).

### 4. `download_page.dart:64` + `download/download_sections.dart:259` — list sập thành spinner mỗi lần có truyện tải xong
`_loadList` set `_loadingList = true` **vô điều kiện**, kể cả revalidate nền. `DownloadedSection` (`:259-263`) thấy `loading` là thay cả list bằng `CircularProgressIndicator` ⇒ mỗi `EpubPhase.done` trong hàng đợi làm khối "Đã tải" nháy + nhảy layout.

Đây mới là chỗ **thiếu skeleton thật**: dùng lại pattern `_revalidate` của `reading_page` (giữ list cũ, không bật cờ khi `_downloaded.isNotEmpty`) và thay spinner bằng `StoryListTileSkeleton` (`widgets/skeleton.dart:111`) cho đồng bộ với các trang còn lại.

### 5. `reading_page.dart:80-88` — `_revalidate` cắt cụt list nhưng comment hứa giữ vị trí cuộn
`_readings..clear()..addAll(list)` với `list` chỉ là page 1, `_page = 2`. User đã nạp 5 trang → còn 1 trang. Doc comment `:72-74` nói "không nhảy lên đầu trang", nhưng offset vượt `maxScrollExtent` mới sẽ bị clamp → giật, rồi `_onScroll` bắn `_loadMore` ngay. Nên merge theo id/giữ `_page`, hoặc chỉ patch phần tử trùng thay vì clear.

### 6. `search_page.dart:139` — một trang trùng hoàn toàn là tắt phân trang vĩnh viễn
`_hasMore = fresh.isNotEmpty && list.isNotEmpty` — `fresh` đã lọc qua `_ids` (`:135`). API trả page 2 trùng hết page 1 (sort không ổn định, chuyện thường) ⇒ `fresh` rỗng ⇒ `_hasMore = false`, page 3 có kết quả mới cũng không bao giờ tới. Nên tách: dừng theo `list.isEmpty`, còn `fresh.isEmpty` thì `_page++` rồi thử tiếp (giới hạn 1-2 lần).

### 7. `download_page.dart:75-81` — quét thất bại báo cho `debugPrint`, không báo cho user
Lỗi quyền thư mục / path rác ⇒ user thấy đúng câu "Chưa có truyện nào được tải về." (`download_sections.dart:265-270`) — **sai và gây hiểu nhầm**. Cần state `_listError` + `ErrorView`/`_snack`.

---

## P3

- `reading_page.dart:138-140` — `prefetchCovers(_readings.take(8))` chạy lại sau **mỗi** trang nhưng luôn lấy 8 phần tử đầu ⇒ page 2+ là no-op. Nên prefetch phần vừa `addAll` (như `search_page.dart:150` làm đúng với `fresh`).
- DRY: `_page/_loading/_hasMore/_error/_generation/_onScroll` lặp gần nguyên văn ở `home_page.dart:49-178`, `reading_page.dart:40-141`, `search_page.dart:36-163`, `detail_page.dart:132-149`. Tách `PaginatedListController` (hoặc mixin) + `PaginationFooter` widget → sửa P1/P2 một lần cho cả 4 trang.

## Vòng 6 — UI/UX scan (2026-08-21 23:40 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/source/source_http.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/truyenchutop/truyenchutop_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/ztruyen/ztruyen_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/firebase_auth_rest.dart
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
