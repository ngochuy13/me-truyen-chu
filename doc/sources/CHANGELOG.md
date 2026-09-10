# Sources Registry — CHANGELOG

## 2026-09-04
- Khởi tạo registry từ backlog sẵn có: 36 backend thật (lib/services/sources/*), đủ ≥10 — không cần tìm thêm.
- Mới set status untested cho cả 36 — chưa health-check từng nguồn (sẽ vài nguồn chết/đổi cấu trúc) — chờ lượt sau.

## 2026-09-04 (lượt 2)
- Health-check mẫu: **truyenfull** 200 healthy. **truyendoc.vn**, **truyenhot.net** 403 với curl thô → đánh `degraded`, nghi bot-block (backend app có header riêng, chưa chắc chết). Chưa health-check hết 36 — cần lượt sau duyệt từng nguồn.

## 2026-09-04 (lượt 4)
- Health-check thêm 15 nguồn → healthy: etruyen, hangtruyenchu, metruyen, mtruyen, sautruyen, tieuthuyet, truyenchufun, truyenchutop, truyenfullmoi, truyenfulllive, truyenkimdung, truyenmoi, truyenmoiaz, ztruyen, truyenfull (đều 200, title hợp lệ).
- Còn ~21 nguồn chưa verify (nhiều baseUrl trong code là subdomain/CDN img./api. — curl root sai, cần đọc backend parser để lấy root thật).

## 2026-09-04 (lượt 5)
- Health-check toàn bộ backlog — thêm 18 nguồn healthy (200): doctruyenvn, idtruyen, metruyenchu, metruyenhotvn, rungtruyen, truyenchu_net, truyenchuvip, truyendichfree, truyendichfull, truyendocmoi, truyendocviet, truyenfullz, truyenhaynhat, truyenhub, truyenngontinhhay, truyentv, truyenyy, yeutruyen.
- **truyenhot** — hồi phục healthy (200).
- **metruyencv** — CHẾT (đóng cửa 10/02/2026, trang tạm biệt). Backend app trỏ service chết — **BÁO: nguồn chết đang được app dùng** tại me-truyen-chu/lib/services/sources/metruyencv/metruyencv_backend.dart.
- **truyendoc** — giữ degraded (403 UA-block, site còn sống).
- **yeutruyen** — healthy, ghi chú đổi host .me→.net.

## 2026-09-04 (lượt 6) — reconcile metruyencv & truyendoc (probe live)
- **metruyencv** — đảo `dead → healthy` (đánh nhầm trước đó): website `metruyencv.com` đóng cửa ("Tạm biệt") nhưng **backend API app dùng vẫn sống** — cả 3 host `ios.lonoapp.net`, `worker.metruyencv.com`, `backend.metruyencv.com` đều `200` trả dữ liệu thật & mới (sách mới nhất 2026-09-04, 393 truyện published). Giữ nguyên trong in-app + SourceRegistry.
- **truyendoc** — nâng cấp `degraded → dead`, đổi `inApp:false`, **gỡ khỏi SourceRegistry.all**: site đã rebuild từ WordPress sang Laravel skeleton rỗng. Trang chủ/thể loại render default Breeze (`<title>Laravel</title>`, "Chưa có truyện nào phù hợp" — kho trống); mọi đường nội dung 404 (`/truyen/`, `/tac-gia/`, `/xem/`, `/wp-json/`, `/sitemap.xml`); parser app đọc selector WordPress (`book-list`, `book-name`, `book-title`, `post__detail__cnt`) đã không còn tồn tại. Không còn nội dung để cào → giữ file backend (`lib/services/sources/truyendoc/`) phòng site hồi phục, nhưng không hiện nguồn chết trong app. `kTruyenDocSource` không còn trong danh bạ → `SourceRegistry.byId('truyendoc')` về fallback (đúng thiết kế cho nguồn bị gỡ).
## 2026-09-10 — health-check tuần hoàn
Kết quả: không có thay đổi. Cả 4 repo ≥10 nguồn healthy.
## 2026-09-10 (lượt lặp :07) — health-check: không có thay đổi. ≥10 healthy ở cả 4 repo; truyen-tranh đã re-check mangadex/truyenqq/comick, podcast re-check vnexpress/pinecast/vietnamnet — tất cả 200.
## 2026-09-10 (lượt lặp) — truyenfull family: verify host THẬT trong code. App dùng truyenfull.live / truyenhoan.com / truyenfull.win / truyenfullz.com / truyenfullmoi.net — tất cả 200. (Registry trước ghi baseUrl None; giờ ghi rõ host thật đã probe.) Không repo nào dưới 10 healthy.
## 2026-09-10 (lượt lặp) — sửa probe-sai-domain lần nữa: truyenchu.top, metruyenhotvn.com, truyenchuvip.com đều 200 (host THẬT trong code; domain đoán .com/.top khác không phải nguồn chết). Ghi baseUrl thật vào registry. Không repo < 10.
