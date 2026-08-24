# GOAL — Tối ưu code + UI + UX (dán nguyên khối dưới đây)

> Dùng cho: chế độ **Goal** (chạy nhiều phiên tới khi đạt gate). Sửa `<>` nếu đổi máy.

---

**MỤC TIÊU:** đưa app Mê Truyện Chữ về chuẩn "senior" đo được — code sạch, màn hình mượt, UX không im lặng — mà không đổi hành vi của bất kỳ nguồn truyện nào.

**Repo:** `/Users/macbook/WorkPlace/Hackathon/me-truyen-chu`
**Flutter:** `/Users/macbook/WorkPlace/Flutter/flutter/bin/flutter`
**Quy mô hiện tại:** 196 file `.dart` trong `lib/` (~31k dòng), 81 file test, 38 nguồn truyện.

**Đọc trước khi làm bất cứ gì (bắt buộc):**
- `CLAUDE.md` — luật GitNexus: **chạy `impact({target, direction:"upstream"})` trước khi sửa một symbol**, `detect_changes()` trước khi commit, cảnh báo nếu HIGH/CRITICAL.
- `docs/TONG-HOP.md`, `docs/review-ui-ux-performance.md`, `docs/review-reader-search-perf.md`, `docs/review-detail-account-download.md`, `docs/review-batch-dang-lam.md` — backlog đã research xong, **đừng research lại**, hãy đóng nó.
- `docs/style-guide.md` + `lib/theme/tokens.dart` — token màu/spacing là nguồn sự thật, không hardcode màu.
- `docs/perf-baseline.md` — số đo TTFB hiện có.

**⚠️ Đường dẫn: code nằm ở `lib/` NGAY TẠI ROOT repo.** Thư mục `metruyen_moi/` chỉ còn `build/` sau lần restructure 24-08 — chạy `flutter analyze` trong đó trả "No issues found (0.2s)" **giả**. Mọi lệnh analyze/test phải chạy ở root repo.

## Định nghĩa HOÀN THÀNH (gate, phải đo, không được tự nhận)

1. `flutter analyze` tại root → **No issues found**. *(Đo 2026-08-24 tại root: sạch, 3.4s — gate này là **giữ**, không phải **đạt**; mọi lần chẻ file phải đo lại.)*
2. `flutter test` tại root → xanh. Riêng `test/*_live_smoke_test.dart` cần mạng: chạy tách, nếu fail phải chỉ ra fail vì mạng (in output), không được lờ.
3. `dart format .` không còn diff.
4. **Không file nào trong `lib/pages/` > 400 dòng.** Hiện: `detail_page.dart` 958, `reader_page.dart` 869, `home_page.dart` 848, `account_page.dart` 461, `search_page.dart` 434. Chẻ thành widget con đặt trong thư mục con cùng tên (`lib/pages/detail/`, `lib/pages/reader/`…) như `lib/pages/home/` đang làm — **tách là dời code, không viết lại logic**.
5. Backlog UX đóng hết, mỗi mục có commit riêng **hoặc** một dòng lý do bỏ trong `docs/TONG-HOP.md`:
   - **R1** load-more im lặng ở `reading_page.dart` + `search_page.dart` (không báo gì khi tải thêm/ lỗi).
   - **R3** slider cỡ chữ rebuild toàn reader mỗi nấc (`reader_page.dart`) — tách pane text.
   - **R4** thiếu `Semantics` cho `_TapZone` + icon chương trước/sau (`reader_page.dart`).
   - **D1** chặn vào reader khi chương bị khoá (`detail_page.dart`).
   - **D2** `_loadList` không có in-flight guard (`download_page.dart`).
   - **D3** avatar lỗi = vòng trống (`account_page.dart`), **D5** `_openFolder` empty catch, **D6** không huỷ được 1 download đơn lẻ, **D8** text block cố định 112px vỡ khi phóng chữ hệ thống.
   - **P7** trích `PaginatedListController` dùng chung cho 4 màn danh sách (home/search/reading/download) — hiện mỗi màn tự chép logic phân trang.
   - **P1/P2** blur `BackdropFilter` sigma 24/30 ở `detail_page.dart` + thống nhất decode-width giữa `utils/image_cache.dart` và `widgets/app_cover.dart`.
   - TTL-cache `_Entry` trong `services/metruyen_api.dart`: **prune entry hết hạn** (đang phình theo phiên).

## Cách làm mỗi phiên

- Mỗi phiên chọn **1–2 mục**, không ôm cả backlog. Thứ tự: bug im lặng (R1, D2, D3, D5) → mượt (R3, P1, P2) → accessibility (R4, D8) → refactor (P7, chẻ file).
- Trước khi sửa một hàm/lớp: `impact` upstream, báo blast radius trong câu trả lời.
- Sau mỗi mục: `flutter analyze` + `flutter test` liên quan + `dart format`, rồi commit trên nhánh `opt/<slug>` (branch từ `main`). **KHÔNG push, KHÔNG merge vào `main`** — chờ tao bảo.
- Cập nhật trạng thái mục đó trong `docs/TONG-HOP.md` (✅/⏳ + số dòng thật), để phiên sau không làm lại.

## Cấm

- Cấm đổi logic parser/backend nguồn khi đang làm việc UI. Nguồn có test riêng — nếu buộc phải đụng, nói trước.
- Cấm thêm dependency mới (Bloc/Riverpod/GetX…) — app dùng `setState` + `ChangeNotifier` và **thế là đủ ở quy mô này**.
- Cấm tuyên bố "mượt hơn / nhanh hơn X%" nếu chưa đo. Có số thì đo bằng `dart run tool/bench_api.dart` hoặc DevTools timeline; chưa đo thì viết thẳng "chưa đo, kỳ vọng…".
- Cấm xoá test để cho xanh. Test đỏ = bug của mày, sửa code hoặc báo.
- Cấm sửa code chỉ vì "cho đẹp" mà không nằm trong gate ở trên.

## Báo cáo cuối mỗi phiên (bằng tiếng Việt, ngắn)

| Mục | file:line | Đã làm gì | Bằng chứng (analyze/test/số đo) |
|-----|-----------|-----------|--------------------------------|

Kết thúc bằng: còn lại bao nhiêu mục trong gate, và mục kế tiếp nên làm là gì.
