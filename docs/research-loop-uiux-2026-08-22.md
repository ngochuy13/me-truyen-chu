# Research Loop — UI/UX & Performance
**Ngày:** 2026-08-22 00:26 +07 · **Chế độ:** backup launchd (session đóng)

## Vòng 7 — UI/UX scan (2026-08-22 00:26 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-22 01:13 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/detail_page.dart
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-22 02:00 +07)
      76
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-22 · slot 330988 (2026-08-22 02:29 +07)
> Chủ đề: **Trong metruyen_moi/lib/widgets/ (app_cover, skeleton) + image_cache.dart: decode-width, cache size RAM, skeleton. Cho file:line + P1/P2/P3.**
Đã đọc code thật tại `/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib`. Không sửa file nào.

# Review: `widgets/app_cover.dart`, `widgets/skeleton.dart`, `utils/image_cache.dart`

## P1 — `prefetchCovers` ghim ảnh vĩnh viễn vào RAM (ngoài hạn mức ImageCache)

`utils/image_cache.dart:50-57` — `resolve()` rồi `addListener(...)` mà **không bao giờ `removeListener`** (grep `removeListener` trong toàn `lib/`: chỉ có ở `reader_scroll_keeper`, `download_page`, `reading_page` — không có ở đây).

Hệ quả thật trong Flutter: completer còn listener ⇒ entry nằm mãi trong `ImageCache._liveImages`. `_liveImages` **không bị tính vào `maximumSizeBytes`** và không bị `_checkCacheSize` evict — chỉ `_cache` mới bị. App cũng chưa cấu hình `maximumSizeBytes`/`maximumSize` ở đâu (grep toàn `lib/`: chỉ có `clear()` ở `main.dart:84-85` và `download_page.dart:155`).

Comment `image_cache.dart:47-49` nói *"Số prefetch có chặn (<=10) nên không lo rò rỉ"* — **chặn là per-call, không phải global**, và hàm này được gọi lặp lại:

| Call site | Tần suất |
|---|---|
| `pages/home_page.dart:172` | **mỗi lần load-more** (6 ảnh/trang) |
| `pages/search_page.dart:150` | **mỗi truy vấn** (8 ảnh) |
| `widgets/related_stories.dart:58` | **mỗi lần mở detail** (8 ảnh) |
| `home_page.dart:79`, `:105`, `search_page.dart:76`, `reading_page.dart:139` | mỗi bootstrap/refresh |

Ảnh 720px ratio 3:4 ≈ 720×960×4 ≈ **2.7 MB decoded**. Cuộn 20 trang home = 120 ảnh ghim ≈ **330 MB** không bao giờ được thu hồi. Đây là đường OOM trên Android tầm trung.

**Fix:** giữ `ImageStreamListener` đã tạo và `stream.removeListener(l)` ngay trong chính listener (sau frame đầu ảnh đã nằm trong `_cache` bình thường, vẫn được `maximumSizeBytes` quản lý) — hoặc dùng `precacheImage()` của Flutter, vốn tự gỡ listener.

---

## P1 — Decode-width của prefetch (720) không khớp `AppCover` ⇒ nhân bản cache cả disk lẫn RAM

`utils/image_cache.dart:34-36` khẳng định *"Phải khớp trần decode của AppCover"*. Sai về mặt hành vi: `decodeWidth` (`image_cache.dart:11-14`) trả `min(logicalWidth × dpr, 720)` — **720 chỉ là trần**, không phải giá trị thực tế của đa số call site.

Trong `cached_network_image-3.4.1` / `flutter_cache_manager-3.4.1`:
- `cached_image_widget.dart:251` → `maxWidthDiskCache` map thẳng vào `provider.maxWidth`
- `image_cache_manager.dart:33-36` → khoá disk = `resized_w{maxWidth}_{url}` ⇒ **mỗi maxWidth khác nhau là một file riêng**, phải decode lại + **re-encode PNG** (`image_cache_manager.dart:96-98` — PNG thường phình so với JPEG gốc)
- `cached_network_image_provider.dart:187` → `hashCode = Object.hash(cacheKey ?? url, scale, maxHeight, maxWidth)` ⇒ **RAM entry cũng tách riêng theo maxWidth**

Giá trị thực tế cùng một URL bìa (dpr 3):

| Nơi render | logical | `maxWidthDiskCache` |
|---|---|---|
| `prefetchCovers` mặc định | — | **720** |
| `StoryCover` (`story_cover.dart:24-25`, w=66) | 66 | **198** |
| `_HotStoryCard` (`search_page.dart:396-398`, SizedBox 118) | 118 | **354** |
| `StoryListTile` grid (`story_list_tile.dart:118`, LayoutBuilder) | ~180 | **540** |
| Hero (`home_page.dart:720`) | full-width | 720 ✅ |

⇒ một bìa có thể tồn tại **4 bản decoded trong RAM + 4 file PNG trên disk**. Ví dụ cụ thể: `search_page.dart:76` prefetch `_hot` ở 720 nhưng `_HotStoryCard` render ở 354 ⇒ **prefetch không được dùng lại lần nào**, tốn 1 download + 1 PNG resize thuần lãng phí.

**Fix:** cho `prefetchCovers` nhận đúng `decodeWidth` mà call site sẽ render (như `search_page.dart:150-155` đã làm đúng cho `poster.list`), hoặc chuẩn hoá `decodeWidth` về vài bậc cố định (198/396/720) rồi dùng chung bậc đó cho cả prefetch lẫn `AppCover`.

---

## P2 — Ảnh nền blur ở detail decode ở trần 720, trái với comment

`pages/detail_page.dart:472-476` và `:588-592` truyền `AppCover(url:..., fit: cover)` **không có `width`**, kèm comment *"Ảnh nền bị làm mờ -> giải mã cỡ nhỏ là đủ"*.

Nhưng `app_cover.dart:88-100`: `width == null` ⇒ `LayoutBuilder` lấy `constraints.maxWidth` = **bề rộng màn hình** (Stack `StackFit.expand`), × dpr ⇒ luôn chạm clamp **720**. Ảnh này ngay sau đó bị `ImageFilter.blur(sigma 10)` phủ lên (`detail_page.dart:477-483`) nên chi tiết bị vứt bỏ hoàn toàn.

⇒ mỗi lần mở detail: +2.7 MB RAM + 1 entry disk `resized_w720_` thừa, cho một ảnh mờ tịt.

**Fix:** `AppCover(..., width: 160)` (hoặc thêm param `decodeCap`) — blur sigma 10 hoàn toàn không phân biệt được với bản 160px phóng lên.

---

## P2 — `SkeletonBox`: mỗi khối một `AnimationController` **và** một compositing layer

`widgets/skeleton.dart:28-59` — mỗi instance tự tạo `AnimationController` + `SingleTickerProviderStateMixin` (`:30-35`) và bọc `Opacity` (`:48`).

`RenderOpacity.alwaysNeedsCompositing` là `true` khi `0 < alpha < 255` — controller chạy `lowerBound: 0.35, upperBound: 0.75` nên **luôn** trong khoảng đó ⇒ **mỗi box đẻ một OpacityLayer riêng mỗi frame**.

Số lượng thực tế:
- Nhánh list (`skeleton.dart:194-214`): 2 box + 4 × `StoryListTileSkeleton` × 3 box = **14** controller/layer
- Nhánh grid (`skeleton.dart:181-192`, `itemCount: columns * 3`): với `columns = 4` (`utils/responsive.dart:26-30` + `ContentWidth(maxWidth: 1200)` ở `home_page.dart:271`) ⇒ 12 item × 3 box = **36** controller + 36 compositing layer, tất cả chạy đồng thời ở `home_page.dart:286`

**Fix (2 phần, cả hai đều đáng làm):**
1. Bỏ `Opacity`, animate `color: base.withValues(alpha: t)` trong `BoxDecoration` — cùng hiệu ứng thị giác, **không sinh layer nào**.
2. Một controller dùng chung qua `InheritedNotifier` đặt ở gốc `HomeSkeleton`/`DetailSkeleton`, `SkeletonBox` trở thành `StatelessWidget`. Bonus: các khối nhấp nháy đồng pha thay vì lệch theo thứ tự mount.

---

## P3 — `AppCover` dựng một subtree rồi vứt đi mỗi lần build

`app_cover.dart:82-87` build đầy đủ `_cover(_image(placeholder, decodeWidth(context, 200)))`, rồi `:88-100` ghi đè vô điều kiện khi `width == null`. Toàn bộ `CachedNetworkImage` + `CachedNetworkImageProvider` + `RepaintBoundary` + `ClipRRect` ở nhánh trên là **rác sinh ra mỗi build** cho mọi cover full-bleed (hero, detail header, grid tile — tức phần lớn call site).

**Fix:** đảo thành early return.
```dart
if (width == null) {
  return LayoutBuilder(builder: (context, c) => _cover(...));
}
return _cover(image: _image(placeholder, decodeWidth(context, width!)));
```

## P3 — DRY: `CoverSkeletonBody` sao chép nguyên `CoverPlaceholder`

`skeleton.dart:97-107` và `app_cover.dart:24-36` giống nhau từng dòng (cùng gradient `surfaceContainerHighest → surfaceContainerHigh`, cùng `Icons.menu_book_rounded`, cùng `scheme.outline`, cùng size 24). Comment `skeleton.dart:62-63` tự nhận là *"giữ nguyên mã màu placeholder bìa"* — tức đã biết là bản sao. Đổi token màu ở một chỗ sẽ lệch tông chỗ kia.

**Fix:** `CoverSkeletonBody` → `CoverPlaceholder(scheme: Theme.of(context).colorScheme)`.

## P3 — `_HotStoryCard` đi nhánh `LayoutBuilder` dù đã biết kích thước, và clip hai lần

`search_page.dart:394-399`: bọc `ClipRRect(8)` + `SizedBox(118, 157)` rồi truyền `AppCover(url: url, fit: cover)` **không có width/height/radius**. Kết quả:
- `width == null` ⇒ đi nhánh `LayoutBuilder` (`app_cover.dart:88`) — đúng cái layout pass thừa mà comment `app_cover.dart:78-81` bảo là nên tránh khi đã biết width
- `AppCover._cover` (`:107-116`) thêm `ClipRRect(radius: 0)` + `SizedBox(null, null)` ⇒ **hai ClipRRect lồng nhau**, cái trong vô nghĩa

**Fix:** `AppCover(url: url, width: 118, height: 157, radius: 8)` và bỏ `ClipRRect`/`SizedBox` bao ngoài.

---

**Tóm tắt ưu tiên:** 2 vấn đề P1 (listener rò rỉ + mismatch decode-width) nằm cùng trong `utils/image_cache.dart` và nên sửa chung một lượt — chúng cộng hưởng: prefetch vừa ghim ảnh vĩnh viễn, vừa ghim **sai kích thước** nên bản bị ghim còn không được tái dùng.

## Vòng 2 — UI/UX scan (2026-08-22 02:46 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/utils/image_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/account_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/app_cover.dart
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-22 03:31 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/feed_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_crypto.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/epub/epub_download_service.dart
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.

## 🔬 DEEP UI/UX — ngày 2026-08-22 · slot 330990 (2026-08-22 04:10 +07)
> Chủ đề: **Trong metruyen_moi/lib/services/source/source_http.dart: đánh giá dedup in-flight request, retry/backoff cho chapter GET, và thiếu gì để reader không lỗi khi sóng yếu. Cho file:line + P1/P2/P3.**
## Vòng 4 — UI/UX scan (2026-08-22 04:17 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 5 — UI/UX scan (2026-08-22 05:02 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download/download_sections.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/skeleton.dart
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 6 — UI/UX scan (2026-08-22 05:48 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/source/source_http.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/truyenchutop/truyenchutop_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/ztruyen/ztruyen_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/firebase_auth_rest.dart
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-22 06:34 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-22 07:19 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/detail_page.dart
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-22 08:05 +07)
      76
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 2 — UI/UX scan (2026-08-22 08:50 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/utils/image_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/account_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/app_cover.dart
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-22 09:36 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/feed_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_crypto.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/epub/epub_download_service.dart
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-22 10:22 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 5 — UI/UX scan (2026-08-22 11:07 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download/download_sections.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/skeleton.dart
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 6 — UI/UX scan (2026-08-22 11:53 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/source/source_http.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/truyenchutop/truyenchutop_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/ztruyen/ztruyen_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/firebase_auth_rest.dart
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-22 12:39 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-22 13:24 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/detail_page.dart
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-22 14:10 +07)
      76
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 2 — UI/UX scan (2026-08-22 14:55 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/utils/image_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/account_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/app_cover.dart
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-22 15:41 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/feed_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_crypto.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/epub/epub_download_service.dart
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-22 16:26 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 5 — UI/UX scan (2026-08-22 17:12 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download/download_sections.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/skeleton.dart
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 6 — UI/UX scan (2026-08-22 17:58 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/source/source_http.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/truyenchutop/truyenchutop_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/ztruyen/ztruyen_backend.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/firebase_auth_rest.dart
- Topic vòng này: **Cache LRU/TTL**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 7 — UI/UX scan (2026-08-22 18:43 +07)
- Topic vòng này: **slider/interaction state**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 0 — UI/UX scan (2026-08-22 19:29 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/detail_page.dart
- Topic vòng này: **BackdropFilter blur**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 1 — UI/UX scan (2026-08-22 20:14 +07)
      76
- Topic vòng này: **setState liên tục / rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 2 — UI/UX scan (2026-08-22 21:00 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/utils/image_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/account_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/app_cover.dart
- Topic vòng này: **Image decode / cache size**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 3 — UI/UX scan (2026-08-22 21:46 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/feed_cache.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_crypto.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/services/epub/epub_download_service.dart
- Topic vòng này: **compute/Isolate CPU nặng**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 4 — UI/UX scan (2026-08-22 22:32 +07)
- Topic vòng này: **TextStyle/layout reader**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
## Vòng 5 — UI/UX scan (2026-08-22 23:17 +07)
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/reader_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/download/download_sections.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/pages/home_page.dart
/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/metruyen_moi/lib/widgets/skeleton.dart
- Topic vòng này: **FutureBuilder/builder rebuild**
- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan.
# Review: `source_http.dart` — dedup / retry / weak-signal

Đọc: `source_http.dart` (171 dòng), `metruyen_api.dart`, `reader_page.dart`, 33 backend, `test/source_host_failover_test.dart`.

**Tóm tắt:** `source_http.dart` **không có** dedup in-flight và **không có** retry/backoff nào — thứ duy nhất tồn tại là host-failover, mà 32/33 backend chỉ khai 1 host nên nó rút về "0 lần thử lại". Đây là vấn đề thật, không phải thiếu sót cosmetic.

---

## P1 — GET chương không có retry: 1 gói tin rớt = lỗi cứng

`source_http.dart:123`
```dart
final attempts = method == 'GET' ? hosts.length : 1;
```
`attempts` = **số host**, không phải số lần thử. Đếm thực tế: 33 backend khai `baseUrls`, chỉ `metruyencv_backend.dart:52` có 3 host — **32 backend còn lại `attempts == 1`**.

**Kịch bản hỏng:** 4G 1 vạch, `httpClient.get(...).timeout(20s)` (`:133`) ném `TimeoutException` → `catch` ở `:142` nuốt → hết vòng lặp → `:149` ném `ApiException('Không kết nối được máy chủ. Kiểm tra mạng.')`. Người đọc mất chương sau **đúng 1 lần thử**, phải tự bấm "Thử lại" ở `reader_page.dart:691`. Trong khi đó `epub_download_service.dart:63,311-312` đã có backoff tăng dần — reader path lại không.

**Thiếu:** 2–3 lần thử với backoff + jitter cho lỗi transient (`SocketException`, `TimeoutException`, `ClientException`), và vòng lặp `:124-145` hiện chuyển host **không nghỉ một mili-giây nào** — metruyencv đập 3 host liên tiếp trong tích tắc.

## P1 — Không có request-generation guard → cache chương bị nhiễm độc

`reader_page.dart:369` vs `:374`
```dart
final content = await _fetchContent(_chapterId);   // 369: chụp id lúc gọi
...
_cacheChapter(_chapterId, content);                // 374: đọc _chapterId HIỆN TẠI
```
`_load()` không có token/generation nào. `_goTo` (`:405-432`) đổi `_chapterId` rồi gọi `_load()` mà không huỷ lần trước.

**Kịch bản hỏng (sóng yếu, rất dễ gặp):** đang ở ch5 → tap Sau → `_load()` fetch ch6 (chậm 15s) → sốt ruột tap Sau lần nữa → `_chapterId = 'ch7'`, `_load()` thứ hai chạy. ch6 về trước:
- `:371` `_content = <nội dung ch6>` trong khi `_chapterId == 'ch7'`
- `:374` ghi **`_contentCache['ch7'] = <nội dung ch6>`** → cả phiên đọc, mở ch7 ra là ch6, vĩnh viễn
- `:380` `recordReading(book, 'ch7', content.index /* của ch6 */)` → tiến độ sai đẩy lên server
- `:388` `_keeper.restore('ch7')` khôi phục scroll sai chương
- `:394` `finally` set `_loading = false` → không có khung xương, người dùng không biết gì

Ngoài ra `:374` là **ghi cache trùng** — `_fetchContent` đã `_cacheChapter(id, content)` ở `:275` với id đúng. Dòng `:374` chỉ có hại: đúng thì thừa, sai thì hỏng dữ liệu.

## P2 — Không dedup in-flight: sóng yếu lại tự nhân đôi request

`metruyen_api.dart:257-265` chỉ ghi cache **sau khi** future hoàn tất:
```dart
final hit = _chapterContentCache[_source.id]?[id];
if (hit != null && hit.fresh) return Future.value(hit.value);
return _impl.fetchChapterContent(id).then((content) { ...ghi cache... });
```
`reader_page.dart:291-292` cũng chỉ kiểm `_contentCache.containsKey` — cache chỉ đầy khi request xong.

**Kịch bản hỏng:** `_load()` xong ch5 → `_prefetchNeighbors()` (`:295-297`) bắn GET ch6. 2 giây sau người dùng tap Sau → `_goTo('ch6')` → chưa có cache → `_load()` → `_fetchContent('ch6')` → cả hai cache đều miss → **GET ch6 thứ hai song song với cái đầu**. Tap lướt 3–4 chương thì 6–8 GET cùng bay trên đúng cái link đang yếu, tranh băng thông với chính chương người dùng đang chờ.

**Thiếu:** `Map<String, Future<dynamic>>` khoá theo `method|uri` trong `SourceHttp` (hoặc theo `sourceId|chapterId` ở `MeTruyenApi`), `.whenComplete(() => _inflight.remove(key))`.

## P2 — 5xx/429 không retry, và `healthy` báo xanh sai

`source_http.dart:135-136`
```dart
// Có response (kể cả 4xx/5xx) là host còn sống -> nguồn khoẻ.
healthy.value = true;
```
Cloudflare/nginx trả 502/503/429 khi mạng chập chờn hoặc bị rate-limit → coi là "khoẻ", trả thẳng cho `unwrap` → `truyenfull_backend.dart:113-118` ném `ApiException('Máy chủ trả về lỗi 503.')` ngay lần đầu. Không retry, không đọc `Retry-After`, không nhảy host — và `sourceHealthy` (`metruyen_api.dart:60`) vẫn hiện nguồn bình thường trong khi **mọi chương đều fail**.

## P2 — `.timeout()` không huỷ socket, request bỏ rơi vẫn ăn băng thông

`source_http.dart:133` — `Future.timeout` chỉ bỏ chờ future, **không đóng kết nối** của `http.Client`. Prefetch timeout ở giây 20 nhưng socket vẫn tải tiếp dưới nền, cạnh tranh với chương đang mở. Trên sóng yếu đây chính là thứ làm chương kế tiếp cũng timeout theo (hiệu ứng domino).

**Thiếu:** cơ chế huỷ thật (`http.Request` + `client.send` rồi `response.stream` có thể abort, hoặc chuyển sang `dio` với `CancelToken`), và huỷ prefetch khi `_goTo` rời chương.

## P3 — Có `connectivity_plus` nhưng đường reader không dùng

`pubspec.yaml` khai `connectivity_plus: ^7.3.1`, nhưng `grep` toàn `lib/` chỉ ra **một** chỗ dùng: `epub_download_service.dart:87,96-98`. Mất sóng hẳn → reader vẫn chờ đủ 20s rồi mới báo lỗi, và không tự tải lại khi có sóng lại. Nên fail-fast khi offline + auto-retry trên `onConnectivityChanged`.

## P3 — Thông điệp lỗi gộp chung + `_hostIndex` không guard

- `:149` một câu duy nhất cho timeout / DNS fail / mất sóng / TLS lỗi. `:142-144` nuốt `e` chỉ để log debug (`:162` `if (!kDebugMode) return;`) — production mất sạch nguyên nhân.
- `:42` `_hostIndex` bị ghi ở `:138` từ nhiều request song song không thứ tự. Vô hại về mặt dữ liệu (chỉ là host ưa thích) nhưng đáng ghi chú.
- `test/source_host_failover_test.dart` phủ failover tốt, **không có test nào** cho retry, dedup, hay 429/503 — vì các hành vi đó chưa tồn tại.

---

## Thứ tự nên làm

1. **P1** `reader_page.dart:374` → dùng id đã chụp ở `:369`, thêm generation counter, bỏ ghi cache trùng (`_fetchContent:275` đã làm).
2. **P1** retry + backoff/jitter cho GET transient trong `_sendOverHosts`.
3. **P2** map dedup in-flight (một chỗ, `SourceHttp` là đúng tầng nhất).
4. **P2** retry 429/503 theo `Retry-After`; chỉ set `healthy.value = true` khi `statusCode < 500`.
5. **P2/P3** huỷ prefetch khi rời chương; nối `connectivity_plus` vào reader.

