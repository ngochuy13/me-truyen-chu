# LOOP — Tìm nguồn truyện mới (dán nguyên khối dưới đây)

> Dùng cho: chế độ **Loop** / `/loop`. Mỗi tick là một mẻ độc lập, phải tự đọc lại state.

---

**NHIỆM VỤ MỖI TICK:** tìm thêm nguồn truyện chữ tiếng Việt dùng được cho app, **kết luận dứt điểm** từng tên miền, và nếu rẻ thì tích hợp luôn.

**Repo:** `/Users/macbook/WorkPlace/Hackathon/me-truyen-chu` (code ở `lib/` **ngay tại root**, không phải `metruyen_moi/`).

## Bước 1 — Nạp lại trí nhớ (bắt buộc, trước mọi request mạng)

Đọc để biết cái gì ĐÃ có kết luận, tránh probe lại:
- `lib/services/source/source_registry.dart` — **38 nguồn đã tích hợp**, domain nào có ở đây là xong, bỏ qua.
- `docs/nguon-moi-de-xuat.md` — bảng "đã loại dứt khoát" + bảng khả thi (đừng lật lại nếu không có bằng chứng mới).
- `docs/nguon-vbook.md` — danh bạ 74 nguồn rút từ extension vBook, còn nhiều tên chưa ai đụng.
- `docs/nightloop-state-<hôm-nay>.txt` — cột 3: `alive` / `trying` / `blocked`. **`blocked` = thôi, không probe nữa.**
- `docs/research-loop-nguon-<hôm-nay>.md` — kết luận đã ghi hôm nay.

## Bước 2 — Chọn tối đa **3** tên miền chưa có kết luận

Ưu tiên: (a) đang `alive`/`trying` mà chưa nằm trong registry → probe sâu; (b) tên mới từ `nguon-vbook.md` hoặc từ tìm kiếm web nếu có tool.

## Bước 3 — Probe theo checklist này, mỗi bước phải in bằng chứng

1. `curl -sIL` lấy HTTP code + `curl -s | wc -c` lấy độ dài body. **< 3KB = park domain → LOẠI.**
2. Grep body: `/lander`, `FingerprintJS`, `window.location.replace` → **cổng quảng cáo, LOẠI** (đã dính `thichdoctruyen.xyz`, `truyenhd.com`, `truyenyy.xyz`).
3. Grep `wc/store`, `woocommerce`, "Sách Hay" → **bán sách, không phải truyện chương, LOẠI** (đã dính `truyenvkl.com`).
4. **Bẫy soft-404:** gọi một URL bịa (`/truyen/khong-ton-tai-abc123`) — nếu vẫn 200 y hệt trang thật thì mọi kết quả 200 ở site này vô nghĩa, ghi rõ.
5. **Chứng minh có chữ thật:** lấy **1 truyện + 1 chương thật**, đếm số thẻ `<p>` và số ký tự nội dung. Dưới ~1000 ký tự / dưới 20 `<p>` → nghi mã hoá hoặc cần JS, ghi rõ (đừng kết luận "khả thi").
6. Nếu nội dung bị mã hoá (như `docln.sbs` XOR+base64): ghi lại chính xác thuộc tính chứa key/data, **đừng đoán**.
7. Nếu duyệt được cả kho: tìm URL danh sách có phân trang (`?page=`, `?start=`) và cho biết tới trang bao nhiêu còn dữ liệu.

**Lịch sự với site:** tối đa **1 request/giây/domain**, tổng **≤ 40 request/tick**, User-Agent trình duyệt thật. **Không đăng nhập, không vượt paywall, không phá CAPTCHA/Cloudflare** — gặp challenge thì ghi `CHỜ` và đi tiếp.

## Bước 4 — Kết luận mỗi domain đúng MỘT trong ba nhãn

- **LOẠI** — kèm lý do một dòng (bằng chứng ở bước 3).
- **CHỜ** — kèm lý do cụ thể (CF-challenge / timeout / rate-limit) **và** tick sau sẽ thử khác ở chỗ nào. Cấm ghi chung chung kiểu "cần fingerprint sâu".
- **KHẢ THI** — bảng: engine (Madara/WordPress/Laravel/Hako/HTML thuần/Next.js) · URL story · URL chapter · selector danh sách · selector nội dung · có mã hoá không · browse phân trang tới đâu · độ khó S/M/L.

## Bước 5 — Ghi log, KHÔNG ghi trùng

Append vào `docs/research-loop-nguon-<YYYY-MM-DD>.md`. **Trước khi append, `grep` domain đó trong file** — nếu đã có cùng kết luận thì bỏ qua. (Log 24-08 lặp y nguyên một khối 20 dòng hàng chục lần, đọc vô dụng — đừng tái diễn.)

## Bước 6 — Rẻ thì làm luôn

Nếu nguồn **KHẢ THI** và engine là **Madara/WordPress chuẩn**: app đã có engine dùng chung ở `lib/services/sources/madara/` → tích hợp = khai một `MadaraSite` + một `NovelSource` + **một dòng** trong `source_registry.dart`. Làm luôn, kèm một test theo mẫu `test/madara_endpoint_test.dart`, rồi `flutter analyze` + `flutter test test/<file>` (chạy ở root repo).
Hợp đồng đầy đủ cho engine khác: `docs/them-nguon-truyen.md` (mapper → backend → registry, `id` không được đổi sau khi phát hành).
Commit trên nhánh `nguon/<ten-mien>`, **không push, không merge `main`**.

## Kết thúc tick

Trả về **≤ 10 dòng**: mỗi domain một dòng `domain → NHÃN → lý do`, cộng một dòng "tick sau làm gì".
Không có gì mới thì nói thẳng **"tick này không có gì mới"** — cấm bịa cho có việc, cấm ghi lại y nguyên kết quả tick trước.
