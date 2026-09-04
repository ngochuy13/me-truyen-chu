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
