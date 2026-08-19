# Review — Detail / Account / Download / Widgets (UI-UX + A11y + Performance)

> Ngày: 2026-08-19 · Độc lập review các màn còn lại (detail phần chưa cover, account, download, download_sections, related_stories, story_list_tile, app_cover, home hero/Semantics). Đối chiếu code thật. CHỈ ý kiến, không sửa.

## Tổng
Kết quả chung tốt: GlassCard/InkWell bọc tap target rộng; story_list_tile/related_stories không rò listener; home hero auto-advance không double-race (timer restart + `_paused` đúng); `Semantics` của `_HeroCard` đúng 1 node. Có vài điểm UX/placeholder/a11y đáng sửa (phiên bản cuối + cancel + avatar fallback).

## detail_page.dart
- `405` — chạm **chương bị khóa (locked)** vẫn `_openReader(chapter.id)`. `_ChapterTile` (`849-886`) vẽ icon lock (`880`) nhưng `onTap` không check `chapter.isLocked` → mở Reader chương không tồn tại. → Fix: trong `onTap` tile, nếu `isLocked` thì `SnackBar "Chương đang khóa"` thay vì mở.
- `759` — `_DetailErrorBanner`: chữ `color: onErrorContainer` nằm trên `errorContainer.withValues(alpha:0.5)` (`744`) — nền bán trong suốt khiến foreground bị blend xuống trang nền, giảm tương phản. → Fix: dùng container opaque (hoặc tính màu blended đọc được trên lớp 50%).
- `389-400` — footer `_hasMoreChapters` hiện `CircularProgressIndicator` cho mọi trường hợp còn `_hasMore`, **kể cả sau khi `_chapterError` bị nuốt** (load page sau lỗi mà chương đã có). → spinner quay hoài, không có retry. → Fix: footer hiện retry affordance khi `_chapterError != null`.
- `841` — nút "Xem thêm/Thu gọn" synopsis xuất hiện cả khi text ≤ 4 dòng (không có gì để mở rộng). → Low: ẩn nút khi không cần. Touch target vẫn 48px (MaterialTapTargetSize), OK.

## account_page.dart
- `62-75` — avatar dùng `CachedNetworkImageProvider` + `errorListener: (_) {}` (**nuốt lỗi**) → khi ảnh fail, `CircleAvatar` vẽ **vòng tròn trống màu accent** (không có fallback initials/icon vì `child` null khi `hasAvatar`). → Fix: luôn pass `child: Icon(Icons.person)` (hoặc ColoredBox nền + icon) để có fallback, thay vì vòng trống.
- `338` — trạng thái `_register == true` vẫn hiện nút **Google login** + divider "hoặc" (`353-377`): title "Đăng ký" nhưng vẫn cho Google login (implicit create). → Fix: ẩn Google + divider khi `_register`, hoặc relabel.
- `393` — `_Profile` đọc `auth.user!` (null-forcing). An toàn trong thực tế (parent guard `isLoggedIn`, `33`), nhưng `!` là crash tiềm ẩn nếu `auth` notify với user null giữa-frame. → Low: guard null.

## download_page.dart
- `63-100` — **`_loadList` không có in-flight guard**: gọi từ initState/save/onStatus/deleteAll/deleteBook/refresh. Hai refresh gấp / delete-lúc-refresh → overlapping `Isolate.run` scan race `setState`, kết quả cũ có thể ghi đè mới. → Fix: guard `_loadingList` ở đầu + generation counter bỏ stale.
- `127-128` — `_openFolder` `catch (_) {}` **nuốt mọi lỗi im lặng**: nếu cả `Directory.create` lẫn `Process.run('open')` fail, người dùng bấm "Mở thư mục" mà không có feedback gì. → Fix: `mounted` check + `_snack` khi fail.
- `274-280` — nút refresh có tooltip nhưng không có busy indicator khi scan dài. → Low.

## download/download_sections.dart
- `296-321` — hàng `_DownloadedTile`: tile mở sách, nút xóa riêng (compact). Touch target tròn 48px OK. Nhưng **khoảng trống UX hủy download đơn lẻ**: `_resume` (`324`) chạy download mới **không có nút cancel riêng**, chỉ có `cancelAll` (service) chạy khi tắt auto-download / deleteAll. → Người dùng tải nhầm file lớn chỉ còn cách tắt toàn bộ. → Ghi chú cấp service: thêm cancel per-book.
- `249` — header "Đã tải (n)" chỉ hiện số lượng, **không tổng dung lượng**; Cleanup copy nhắc "giải phóng dung lượng" nhưng không có con số tổng. → UX: cộng `sizeBytes` hiện "X MB" trong header.

## widgets
- `story_list_tile.dart:33-79` — card cả tile tappable qua `InkWell` trong `GlassCard` → target rộng, tốt. Cover `StoryCover(width66)` không semantic label (minor, bỏ).
- `app_cover.dart:121-133` — `CachedNetworkImage` mặc định `fadeInDuration` → **fade lại mỗi lần rebuild khi ảnh đã cache** (tile list scroll rebuild) → jank flicker nhỏ ở list dài. Trùng review cũ, flag nhẹ: có thể set `fadeInDuration: Duration.zero` khi memory-cached. (`_usable` guard placeholder đúng.)
- `related_stories.dart:44-62` — widget keyed bằng `ValueKey('author-…')` nên đổi truyện là recreate state; `mounted` guard đúng; request lỗi "không làm ồn" (cố ý) nhưng `@ApiException` catch im lặng → không prefetch khi lỗi. OK theo thiết kế.
- `related_stories.dart:72` — `_rowHeight = _cardWidth*4/3 + 112` **fixed 112px khối text**: với title dài + system font scale lớn → text (author/meta) bị clip/overflow vì `Expanded`+`Spacer` trong box cố định. → Fix: card height content-driven (hoặc cap title lines) cho a11y large-text.

## home_page.dart (hero/Semantics)
- `583-602` — `_HeroDots` bọc `ExcludeSemantics` (đúng, dots decorative) nhưng **không có nơi nào announce vị trí carousel** ("Trang X/Y"); reader không biết truyện nào đang focus trong PageView ngang. → Fix: `Semantics(label:'Trang X trên Y')` hoặc `liveRegion` announce index khi đổi trang. (`_HeroCard` `614-620` đã là 1 node `Semantics('Mở truyện …')` — tốt.)
- `488`/`531` — auto-advance + NotificationListener: `_paused` guard drag, `_restartTimer` cancel prevent double-advance; không setState trong interaction → không rebuild thừa. OK, không phải bug.

## Ưu tiên đề xuất
| # | Mục | Impact | Cost | File |
|---|-----|--------|------|------|
| D1 | Chặn mở reader khi chương locked (+snackbar) | UX/correctness | Nhỏ | detail_page:405 |
| D2 | `_loadList` in-flight guard + generation | Correctness/tương tranh | Nhỏ | download_page:63 |
| D3 | Avatar fallback (Icon person) khi ảnh fail | UX/placeholder | Rất nhỏ | account_page:62 |
| D4 | Hero announce vị trí carousel (Semantics/liveRegion) | A11y | Nhỏ | home_page:583 |
| D5 | `_openFolder` feedback khi fail (bỏ empty catch) | UX | Rất nhỏ | download_page:127 |
| D6 | Cancel download đơn lẻ (per-book) | UX/control | Trung | download_sections/service |
| D7 | Error banner tương phản + retry footer chapter | UX | Nhỏ | detail_page:744,389 |
| D8 | Fixed 112px text block overflow large-text | A11y/overflow | Trung | related_stories:72 |
