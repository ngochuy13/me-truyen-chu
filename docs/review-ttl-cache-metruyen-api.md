# Review — Bộ TTL-cache trong `metruyen_api.dart` (đang làm dở, chưa commit)

> Ngày: 2026-08-19 · Review độc lập bởi Claude, chỉ đưa ý kiến, KHÔNG sửa code.

## Kết luận chung
Code rất **sạch và đúng intent**: tách 4 cache theo nguồn + key hợp lý, TTL tách riêng mỗi loại, chỉ cache trang-1, bọc `_related` chung, không cache `fetchChapterContent`. `flutter analyze` = 0 lỗi. **Không có bug chặn.** Dưới đây là 2 điểm nên cân nhắc nâng cấp (senior-level), không bắt buộc.

## ✅ Điểm tốt (giữ nguyên)
- Cache key theo `_source.id` → đổi nguồn tự cô lập, `switchSource` clear đúng 4 map (dòng 67-70) — không lẫn dữ liệu nguồn.
- `_related` dùng key bọc tiền tố `author:`/`uploader:` — tránh trùng id giữa 2 loại (đúng thứ dễ quên).
- Chỉ cache khi `list.isNotEmpty` (dòng 180, 198, 213) — không giữ rác rỗng.
- `fetchChapterContent` cố tình không đệm → reader đã có LRU riêng, tránh đúp.
- Throttle `recordReading` gom mạng + đẩy cục bộ **luôn** trước — đúng như comment giải thích về `_syncsToServer` (giỏi, đã sửa lỗi cũ).

## ⚠️ 1. Cache không bao giờ xoá entry hết hạn (bounded-memory)
Mỗi map `Map<String, Map<String, _Entry<T>>>` chỉ clear khi **đổi nguồn**. Trong 1 phiên dài (mở nhiều truyện), các entry hết TTL vẫn nằm nguyên trong map:
- `_chapterListCache` giữ `List<ChapterNavItem>` và `_chaptersP1Cache` giữ `List<Chapter>` — **mỗi truyện vài trăm chương × vài chục truyện = vài MB RAM giữ mãi** trong phiên.
- `_detailCache` giữ `Story` (kèm cover URL) — ít hơn nhưng cũng là retained set.

**Khuyến nghị (chọn 1, rẻ nhất trước):**
- **Lazy prune**: trong vòng lặp hit-miss, nếu `bySource` rỗng/xoá entry miss hết hạn khi `fresh==false` — O(1) mỗi lần, đuổi tàu hết hạn dần.
- **Bounded cap**: nếu `bySource.length > N` (vd 50) thì xoá entry hết hạn / FIFO.
- Hoặc bọc 1 `_PruningCache` nhỏ dùng chung 4 map (DRY, tránh lặp code prune 4 nơi).

Không gấp cho use-case thực (user mở vài truyện/phiên), nhưng đúng chuẩn senior khi cache uống bộ nhớ phiên.

## 📝 2. `_trackReadingThrottled` — chỉ nhớ 1 key cooldown
`_lastServerRead = (bookId, chapterId)` nhớ đúng **1** lần đọc, cooldown 30s. Đọc A→B→A trong 30s:
- A (t=0) đẩy ✓, B (t=10s) đẩy (key khác) ✓, A (t=20s): key = A giống `_lastServerRead`? Không — `_lastServerRead` đang = B → **A đẩy lần 2** trong 30s.
- Intent "1 lần/30s mỗi chương" bị lỗi ở chương đọc lặp khi xen chương khác giữa khoảng.

Tác động thực rất nhỏ (vài cuộc gọi thừa trackReading, không sai dữ liệu — server ghi đè). Nếu muốn đúng intent: giữ 1 `Map<(book,chapter), DateTime>` nhỏ thay vì 1 key, hoặc chấp nhận như hiện tại (throttle mục đích chính là chặn **trùng lặp liên tiếp**, cái này làm đúng).

## 💡 Bonus — thống nhất với P4 feed cache `compute()`
TTL-cache này + `FeedCache` kia đều là cache có TTL. **P4 (feed cache JSON → `compute()`)** nên tái dùng tư duy prune ở đây (không lưu entry chết). Không trùng việc, bổ trợ nhau.

## Kết
- Code đáng commit. Điểm 1 (prune) là nâng cấp đáng làm khi rảnh; điểm 2 là micro-nit, ghi nhận thôi.
- Không có gì phải sửa gấp trước khi commit.
