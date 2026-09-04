# Sources Registry — CHANGELOG

## 2026-09-04
- Khởi tạo registry từ backlog sẵn có: 36 backend thật (lib/services/sources/*), đủ ≥10 — không cần tìm thêm.
- Mới set status untested cho cả 36 — chưa health-check từng nguồn (sẽ vài nguồn chết/đổi cấu trúc) — chờ lượt sau.

## 2026-09-04 (lượt 2)
- Health-check mẫu: **truyenfull** 200 healthy. **truyendoc.vn**, **truyenhot.net** 403 với curl thô → đánh `degraded`, nghi bot-block (backend app có header riêng, chưa chắc chết). Chưa health-check hết 36 — cần lượt sau duyệt từng nguồn.
