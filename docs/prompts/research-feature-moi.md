# RESEARCH — Feature mới nên làm (dán nguyên khối dưới đây)

> Dùng cho: chế độ **Research** / một phiên deep-research. Chỉ đọc + viết doc, **không sửa code**.

---

**CÂU HỎI:** app Mê Truyện Chữ nên có thêm tính năng gì, và cái nào đáng làm trước?

**Repo:** `/Users/macbook/WorkPlace/Hackathon/me-truyen-chu` (code ở `lib/` **ngay tại root**).
**Sản phẩm phải nộp:** một file mới `docs/research-feature-<YYYY-MM-DD>.md`. Không đụng file code nào.

## Bước 1 — Chốt hiện trạng bằng cách ĐỌC CODE (không đoán)

Liệt kê tính năng app **đã có**, mỗi cái kèm file thật. Vùng cần đọc:
- `lib/pages/` — home (hero + lọc + cuộn vô hạn), detail, reader, reading, search, download, account, source, google_login.
- `lib/pages/reader/` — `reader_settings_sheet.dart` (font/cỡ chữ/theme), `reader_scroll_keeper.dart` (giữ chỗ đọc theo layout signature), `reader_chapter_list_sheet.dart`.
- `lib/services/` — `metruyen_api.dart` (facade + TTL-cache), `feed_cache.dart` (stale-while-revalidate), `local_readings.dart`, `reading_progress.dart`, `auth.dart` + `firebase_auth_rest.dart`, `epub/` (tải truyện ra EPUB).
- `lib/services/source/source_registry.dart` (**38 nguồn**) + `source_capabilities.dart` (cờ khả năng: search/ranking/lọc/readingSync).
- `lib/theme/tokens.dart`, `docs/style-guide.md`.

**Một đề xuất trùng thứ app đã có = hỏng cả báo cáo.** Báo cáo 20-08 đã dính lỗi này; mỗi đề xuất phải có dòng "app đã có phần nào chưa?".

## Bước 2 — Nhìn ra ngoài

So với app đọc truyện khác (vBook, các app đọc truyện chữ Việt, Moon+ Reader, WebNovel) — cái gì người đọc quen có mà app này thiếu. Nếu có tool tìm kiếm web thì dùng và **ghi nguồn + ngày** cho mỗi tuyên bố; không có tool thì nói rõ "theo trí nhớ, chưa verify" thay vì trình bày như sự thật.

## Bước 3 — Đề xuất 8–12 tính năng, mỗi cái đủ 6 ô

| Ô | Yêu cầu |
|---|---------|
| Người đọc được gì | 1 câu, tiếng người thường, không jargon |
| App đã có phần nào chưa | dẫn file thật |
| Sẽ sửa ở đâu | file/thư mục cụ thể trong `lib/` |
| Chi phí | S (<1 buổi) / M (1–3 ngày) / L (>3 ngày) |
| Phụ thuộc | package nào trên pub.dev, **có chạy trên iOS/Android/macOS/Windows/Web không** — phải kiểm tra thật, cấm bịa tên package hoặc API |
| Rủi ro | pin/RAM, nguồn chặn, bản quyền, cần backend |

**App không có backend riêng** — mọi thứ cần server (đồng bộ đa thiết bị, đẩy thông báo) phải nói thẳng là cần dựng BE, đừng vẽ như làm được ngay.

Vùng để nghĩ (không giới hạn ở đây, và **không phải cái nào cũng đáng**): đọc bằng giọng nói (TTS), theo dõi truyện + báo có chương mới, thư viện offline / mở lại EPUB đã tải trong app, tìm kiếm gộp nhiều nguồn một lần, người dùng tự bật/tắt & xếp thứ tự nguồn, tự nhảy nguồn khác khi nguồn chết, auto-scroll khi đọc, sao lưu/khôi phục tiến độ, gợi ý truyện theo lịch sử đọc, lọc/ẩn truyện đã đọc xong, chống mất đăng nhập (xem `docs/dieu-tra-mat-dang-nhap.md`).

## Bước 4 — Xếp hạng và chốt

Xếp theo **giá trị / chi phí**, chọn **top 3**, và với mỗi cái viết một *spike*: làm gì trong <1 buổi để biết chắc nó khả thi (ví dụ: gọi thử API/package, đo thời gian, dựng prototype một màn) và **tín hiệu nào coi là thất bại** để bỏ sớm.

## Cấm

- Cấm sửa code, cấm commit.
- Cấm bịa: package không tồn tại, API không tồn tại, con số không đo. Không chắc thì ghi "chưa verify".
- Cấm đề xuất kiểu "thêm Bloc/Riverpod" hay "viết lại kiến trúc" — kiến trúc hiện tại phù hợp quy mô, đó không phải feature.
- Cấm danh sách 30 gạch đầu dòng chung chung. Ít mà chắc, có file thật, có chi phí thật.

**Trả lời bằng tiếng Việt.** Kết thúc bằng đúng 3 dòng: nên làm ngay cái gì, vì sao, và cái gì nên bỏ dù nghe hay.
