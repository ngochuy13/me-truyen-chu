# Research Loop — UI/UX & Performance
**Ngày:** 2026-08-25 00:04 +07 · **Chế độ:** backup launchd (session đóng)

## Vòng 6 — UI/UX scan (2026-08-25 00:04 +07)
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-25 00:51 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-25 01:38 +07)
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-25 02:24 +07)
       0
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 2 — UI/UX scan (2026-08-25 03:09 +07)
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-25 03:55 +07)
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-25 04:40 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 5 — UI/UX scan (2026-08-25 05:26 +07)
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 6 — UI/UX scan (2026-08-25 06:12 +07)
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-25 06:57 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-25 07:43 +07)
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-25 08:28 +07)
       0
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 2 — UI/UX scan (2026-08-25 09:14 +07)
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-25 09:59 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 6 — UI/UX scan (2026-08-25 11:31 +07)
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-25 12:17 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-25 13:02 +07)
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-25 13:48 +07)
       0
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-25 · slot 331044 (2026-08-25 13:54 +07)
> Chủ đề: **Trong metruyen_moi/lib/pages/home_page.dart + services/source: đánh giá prefetch ảnh cover đúng cỡ, RepaintBoundary, Semantics. Cho file:line + còn thiếu gì.**
Đã đọc code thật. Dự án: `/Users/macbook/WorkPlace/Hackathon/me-truyen-chu` (package `metruyen_moi`), Flutter 3.44.4, `cached_network_image` 3.4.1.

# Review: prefetch cover / RepaintBoundary / Semantics — `home_page.dart` + `services/source`

## P1 — `prefetchCovers` giữ listener vĩnh viễn → bitmap decode bị ghim ngoài LRU

`lib/utils/image_cache.dart:56-62`

```dart
final stream = CachedNetworkImageProvider(url, maxWidth: decode, ...).resolve(...);
stream.addListener(ImageStreamListener((_, _) {}, onError: (_, _) {}));   // không bao giờ removeListener
```

Đây là `precacheImage` viết tay nhưng **thiếu đúng cái quan trọng nhất**. So với SDK (`flutter/lib/src/widgets/image.dart:138-142`), `precacheImage` gỡ listener + `image.dispose()` trong post-frame callback, kèm comment trỏ thẳng `ImageCache._liveImages`.

Hệ quả đã xác minh trong SDK:
- `ImageStreamCompleter._maybeDispose()` (`painting/image_stream.dart:679-689`) chỉ dispose khi `_listeners.isEmpty` → `_currentImage` (ui.Image đã decode) **không bao giờ được giải phóng**.
- `ImageCache.evict` docs (`painting/image_cache.dart:238-240`): *"an image with a listener will not actually be evicted from memory"* → nằm ngoài `maximumSizeBytes` 100 MB, `imageCache.clear()` và memory-pressure handler đều không thu hồi được.

Comment ở dòng 53-55 nói *"Số prefetch có chặn (<=10) nên giữ listener là phù hợp"* — chặn đó là **per-call**, không phải global. `home_page.dart:69` (10) + `:90` (10 mỗi lần refresh nền) + `:132` (6 mỗi trang), cộng thêm `search_page.dart:82,128`, `reading_page.dart:102`, `related_stories.dart:58`. Cuộn 20 trang feed ≈ 120+ URL khác nhau bị ghim.

**Tác động:** mỗi entry là bitmap 720×960 RGBA ≈ **2.76 MB** (xem P1 kế). 120 entry ≈ **330 MB** native memory không thể thu hồi → OOM trên Android tầm trung. Đây là lỗi nặng nhất trong phạm vi review.

**Sửa:** dùng thẳng `precacheImage(provider, context)`, hoặc tự `removeListener` + `image?.dispose()` trong callback.

---

## P1 — Cỡ decode lúc prefetch ≠ cỡ decode lúc render → prefetch không trúng cache nó định làm ấm

`lib/utils/image_cache.dart:42` vs `lib/widgets/app_cover.dart:87,96`

- Prefetch: `decodeWidth(context, 720)` = `(720 × dpr).clamp(1,720)` → **luôn đúng 720**, bất kể máy.
- Render: `decodeWidth(context, width ?? 200)` → **phụ thuộc cỡ ô + DPR**.

Đã xác minh cả hai tầng cache đều tách theo `maxWidth`:
- Disk: `flutter_cache_manager-3.4.2/.../image_cache_manager.dart:39` → key `resized_w720_<url>` vs `resized_w198_<url>`.
- Memory: `CachedNetworkImageProvider.operator==` (`cached_network_image-3.4.1/.../cached_network_image_provider.dart:176-184`) so cả `maxWidth` → hai entry `ImageCache` riêng biệt.

Con số thật trên feed 1 cột (mặc định điện thoại, `responsive.dart:30`):

| | URL | decode |
|---|---|---|
| prefetch (`home_page.dart:69,90,132`) | `cover ?? list` | 720 |
| render (`story_list_tile.dart:41-46` → `AppCover(width: 66)`) | `poster.list` | 66×3 = **198** |

**Ngay cả hero cũng trượt trên máy dpr 2**: hero là `AppCover` không width (`hero_carousel.dart:185`) → LayoutBuilder đo `viewport×0.92 − 12`. Máy 360dp/dpr2 → `319×2 = 638 ≠ 720`. 360dp @ dpr2 là nhóm Android phổ biến nhất.

**Tác động (phải nói cho đúng):** prefetch *vẫn* làm ấm file gốc (`getImageFile` chia sẻ `getFileStream(key: url)` — `image_cache_manager.dart:134-139`), nên **không** tải mạng hai lần. Nhưng nó **không** làm được điều docstring dòng 27-29 hứa (*"đụng đúng entry disk/memory cache"*): tile vẫn miss `ImageCache`, vẫn **nháy placeholder**, vẫn phải decode + **re-encode PNG** một file thứ hai xuống đĩa. Và bitmap 720 bị ghim (P1 trên) tốn gấp **~13×** cái tile cần (2.76 MB vs 209 KB).

**Sửa:** bỏ hằng 720 ma thuật — truyền đúng cỡ ô render vào prefetch, hoặc để `AppCover` và `prefetchCovers` dùng chung một hàm tính cỡ theo call-site.

---

## P2 — `home_page` không truyền `width`/`urlOf` theo layout, trong khi `search_page` đã làm đúng

`lib/pages/home_page.dart:69, 90, 132` vs `lib/pages/search_page.dart:128-136`

`search_page` prefetch đúng biến thể của `StoryListTile`:
```dart
prefetchCovers(context, list, count: 8, width: 66, urlOf: (s) => s.poster.list);
```

`home_page` render **cùng widget `StoryListTile` đó** khi `columns == 1` (`home_feed_view.dart:243`) nhưng gọi prefetch trần, không tham số. `reading_page.dart:102` cũng thiếu (render `StoryListTile` ở `:189`). API để làm đúng đã có sẵn, chỉ là home/reading không dùng.

Thêm: `home_page` đã tính `columns` ở `:217` nhưng không dùng nó để chọn cỡ prefetch — 1 cột cần 66, lưới desktop cần bề rộng ô (~282 logic ở 4 cột), hai giá trị này khác hẳn nhau và khác 720.

---

## P2 — `services/source`: metruyencv trả poster **4 cỡ**, mapper vứt hết còn 1

`lib/services/sources/metruyencv/metruyencv_mapper.dart:137-145`

```dart
/// Poster nhiều cỡ `{default, 600, 300, 150}` — ưu tiên cỡ vừa.
static String? _posterUrl(dynamic json) {
  for (final k in ['600', '300', 'default', '150']) { ... return url; }   // luôn ra '600'
}
```

`lib/models/story.dart:142-144`:
```dart
/// Url cho danh sách (nhỏ) và cho trang chi tiết (lớn) — hiện chỉ có 1 cỡ.
String? get list => url;
String? get cover => url;
```

Đây mới là chỗ "ảnh cover đúng cỡ" bị hỏng **tận gốc**: nguồn đã cho sẵn bản `150` (khớp gần hoàn hảo ô 66×92 ≈ 198px) và `300` (khớp lưới desktop), nhưng app tải bản `600` rồi đốt CPU re-encode xuống 198px PNG trên máy. Trừu tượng `Poster.list` / `Poster.cover` được thiết kế đúng cho việc này nhưng không được nối dây.

**Tác động:** với nguồn metruyencv, mỗi bìa feed tải dư ~4× số byte cần thiết + một vòng decode/encode thừa. Đây là fix rẻ nhất và có hiệu quả lớn nhất trong cả review: giữ map cỡ trong `Poster`, cho `list` → 150/300, `cover` → 600.

*(Đã kiểm: metruyencv là nguồn duy nhất có biến thể cỡ; các mapper khác chỉ có 1 URL — `metruyenchu_mapper.dart:33`, `madara_mapper.dart:53`, v.v. Nguồn mặc định là `kMetruyenChuSource`, `source_registry.dart:102`, nên vấn đề này chỉ chạm nhóm user chọn metruyencv.)*

---

## P2 — Semantics: hero làm đúng, thẻ danh sách thì không

`_HeroCard` là mẫu chuẩn (`hero_carousel.dart:165-171`): `button: true` + label gộp + `excludeSemantics: true`. `_HeroDots` cũng đúng (`:134` `ExcludeSemantics`).

Nhưng **`StoryListTile` (`story_list_tile.dart:33`) và `StoryPosterCard` (`:104`) không có Semantics nào** — chỉ `GlassCard` → `InkWell` (`glass_card.dart:55-63`), và `InkWell` chỉ gắn action, không `container: true`, không merge con.

TalkBack sẽ dừng riêng ở từng node: tên → tác giả → `4.5` → `C.123` → `1,2K` → `3 ngày trước` → `Full` = **7 điểm dừng mỗi thẻ**, ×20 thẻ = 140 lần vuốt để qua một trang feed.

Tệ hơn, các nhãn đó **mất nghĩa khi tách khỏi icon** — `_Meta` (`:315-324`) và `_RatingRow` (`:242-253`) đặt nghĩa vào `Icon` không có `semanticLabel`, nên screen reader chỉ đọc `"C.123"`, `"1,2K"`, `"4.5"` trơ trọi.

**Sửa:** áp đúng pattern của `_HeroCard` — `Semantics(button: true, label: 'Mở truyện <tên>, <tác giả>, <n> chương, đánh giá <x> trên 5', excludeSemantics: true)`.

*(Đã kiểm và **không** phải vấn đề: `CachedNetworkImage` → `Image` với `semanticLabel: null` sinh node `container: false` (`widgets/image.dart:1427-1434`) nên bìa không tạo điểm dừng rác. `PillChoice` có `Semantics(selected:, button:)` đúng — `pill_choice.dart:36-38`. IconButton trên appbar đều có `tooltip` tiếng Việt.)*

---

## P2 — `ActiveFilterChip` không báo đây là nút xoá

`lib/pages/home/active_filter_chip.dart:21-50`

`InkWell` + `Text(label)` + `Icon(Icons.close_rounded)` không `semanticLabel`. Screen reader đọc đúng chữ `"Ngôn tình"` — user không có cách nào biết chạm vào sẽ **gỡ** bộ lọc đó. Cần `Semantics(button: true, label: 'Xoá lọc $label')`.

---

## P3 — Hero vẫn tự lật khi đã thu gọn về opacity 0

`lib/pages/home/collapsing_hero.dart:25-31` + `lib/pages/home/hero_carousel.dart:35-49`

`CollapsingHeroDelegate` fade hero về `opacity: 0` khi cuộn, nhưng `_autoTimer` 5s trong `_HeroCarouselState` không hề biết. `SliverPersistentHeader` không lazy nên child vẫn sống → cứ 5 giây lại chạy `animateToPage` 450ms (ticker 60fps) + `_HeroDots.setState`, cho một widget **không được vẽ**. Chỉ dừng khi push route khác (TickerMode tắt).

Không jank nhưng đốt pin đều đặn suốt lúc user đọc feed. Cần gate timer theo `progress`/visibility.

---

## P3 — `onLoadMore` là tham số chết

`lib/pages/home/home_feed_view.dart:41, 65` — khai báo `required`, `home_page.dart:245` truyền vào, **không nơi nào dùng**. Load-more thật sự do `PaginatedListController._onScroll` lo (`paginated_list_controller.dart:75-79`). Xoá.

---

## P3 — `_preferCover` / `urlOf` hiện là phân biệt vô nghĩa, và comment mô tả sai

`lib/utils/image_cache.dart:43, 66` + `lib/models/story.dart:143-144`

`_preferCover` trả `s.poster.cover ?? s.poster.list`, nhưng cả hai getter đều `=> url` — **luôn bằng nhau**. Comment dòng 44-49 (*"Chỉ prefetch `list` trước đây khiến bìa to (hero/auto-advance) vẫn phải tải lại"*) mô tả một tình huống không thể xảy ra với model hiện tại. Hoặc nối dây thật (xem P2 metruyencv) hoặc xoá nhánh + sửa comment — giữ nguyên thì lần sau đọc sẽ tưởng đã tối ưu rồi.

---

## RepaintBoundary — không có vấn đề mới

Kiểm hết, **đặt đúng**, không cần sửa:
- `AppCover._cover` (`app_cover.dart:107-114`) bọc `RepaintBoundary` từng bìa. Có người sẽ bảo là thừa vì `SliverList`/`SliverGrid`/`PageView` đã tự thêm boundary cho mỗi item (`addRepaintBoundaries: true` mặc định) — nhưng ở đây **có lý do thật**: `fadeInDuration: 200ms` (`app_cover.dart:127`) làm bìa repaint độc lập với phần chữ của thẻ, boundary lồng giữ animation đó không lan ra cả tile.
- `home_feed_view.dart:240,252` dùng `SliverList.separated` / `SliverGrid.builder` → boundary mặc định, đúng.
- `collapsing_hero.dart:29-45` có `Opacity` + `Transform` chạy mỗi frame cuộn, nhưng mỗi `_HeroCard` trong `PageView` đã là repaint boundary sẵn nên `RenderOpacity` chỉ composite lại layer có sẵn — thêm `RepaintBoundary` ở đây không giúp gì.

---

## Thứ tự nên làm

1. **P1 `removeListener`** (`image_cache.dart:56-62`) — 5 dòng, chặn nguy cơ OOM.
2. **P2 `Poster` giữ map cỡ** (`metruyencv_mapper.dart:138` + `story.dart:143-144`) — fix "đúng cỡ" tận gốc, kéo theo P1-decode và P2-home tự hết một nửa.
3. **P1/P2 cỡ decode prefetch theo call-site** — bỏ hằng 720, đồng bộ home/reading với cách `search_page.dart:128` đã làm.
4. **P2 Semantics** cho `StoryListTile` / `StoryPosterCard` / `ActiveFilterChip` — copy pattern `_HeroCard`.

## Vòng 2 — UI/UX scan (2026-08-25 14:34 +07)
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-25 15:19 +07)
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
