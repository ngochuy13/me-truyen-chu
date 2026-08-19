# Review — Batch thay đổi đang làm dở (852 dòng, chưa commit)

> Ngày: 2026-08-19 · Review độc lập (agent + kiểm chứng code thật) trước khi commit. CHỈ ý kiến, không sửa.

## Kết luận tổng
Batch **chất lượng cao, sạch**: TTL-cache, isolate feed, blur 10, bundled font, decode-width, throttle — đều đúng hướng, `flutter analyze` 0 lỗi. **Không có bug null-safety, không rò Timer/ScrollController/listener (đã verify từng cái), không tương tranh isolate thật** (mọi `Isolate.run` chỉ nhận/trả dữ liệu serialisable).

Có **1 bug TB + 1 regression** nên xử trước khi commit. Không chặn commit, nhưng nên sửa.

---

## ⚠️ TB — `_navFuture` không reset → mục lục (select-list) "chết âm thầm" sau 1 lần lỗi/rỗng
**File:** `lib/pages/reader_page.dart` L167-182, L354-360.

`_loadNav()` (L171) = `_navFuture ??= _doLoadNav()` — gán **một lần, giữ vĩnh viễn**. Hệ quả:
- Lần mở reader đầu tiên nguồn trả **rỗng** (`nav.isEmpty`, L177) → `_doLoadNav` return, nhưng `_navFuture` đã được gán. Mọi lần sau `_openChapterList` `await (_navFuture ?? _loadNav())` = chính Future cũ đã xong → **không bao giờ thử tải lại**.
- Lần đầu **lỗi mạng** (`ApiException`, L179) → `_doLoadNav` **throw** → `_navFuture` giữ 1 Future đã fail; lần sau `await _navFuture` lặng lẽ fail (Future SẼ KHÔNG throw lại — kết quả bị cache), `_openChapterList` bắt được và hiện snackbar, nhưng **nút mục lục cứ thế báo lỗi hoài** tới khi rời reader.

**Đây là regression**: code trước commit thử lại mỗi lần mở; giờ "thử 1 lần rồi quên".
**Fix (đề xuất):** reset `_navFuture = null` trong `finally` của `_doLoadNav` (cả nhánh rỗng lẫn nhánh lỗi). Đơn giản, an toàn, không đổi intent (vẫn đợi request đang chạy khi mở mục lục).

---

## ℹ️ Note nhỏ (không phải bug, cân nhắc)
- **`reader_settings_sheet.dart` `_LocalSlider`** (L817-832): giá trị slider "sống" cập nhật runtime, chỉ save khi `onChangeEnd`. Đóng sheet mà không nhả tay → giá trị hiển thị lệch giá trị commit. Là **cố ý theo comment**, chỉ note để mày xác nhận ý.
- **`home_page.dart` hero timer** (L387-392): `_restartTimer` reset ngay trên `onPageChanged` → auto-quay rất chậm (mỗi trang cần thêm 5s sau khi animation xong). Không phải bug, chỉ đáng xem lại pacing.
- **`reading_page.dart` `_revalidate`** (L106-122): set `_loading=false` vô điều kiện có thể đè cờ của 1 `_loadMore` đang chạy — nhẹ, không crash.

## Không phải bug (đã loại trừ, để mày yên tâm)
- `FeedCache.write` feed rỗng → đã có guard `if (feed.isEmpty) return`.
- `download_page._loadList` đọc thư mục/file trong isolate → `.epub.tmp` không đuôi `.epub`, không chạy khi download, an toàn.
- `search_page` `_page` reset → TextField tự clear, no-state chéo.
- `main.dart imageCache.clear()` trên đổi nguồn → API tĩnh, không cần dispose.

---

## Trước khi commit (tự check)
1. Sửa `_navFuture` reset (điểm TB trên).
2. Rồi chạy `flutter analyze` (đang 0 lỗi, giữ vậy) + `git diff` rà 1 lượt.
3. Có thể chạy `detect_changes()` nếu dùng GitNexus để xem scope ảnh hưởng.
