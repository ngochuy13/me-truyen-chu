
## 🔬 DEEP NGUỒN — truyennet.org · slot 331043 (2026-08-25 12:23 +07)
```
1. **Engine**: Không phải WordPress/Madara (không có `wp-content`, `wp-json`, `generator`), không phải Hako. Là **custom PHP MVC** (Laravel/CI-style) render server-side — dấu hiệu: asset gốc `/images/`, `/favicon.ico`, template thủ công với `prefix="og:..."`, `ld+json` WebSite tự viết.
2. **Fingerprint/JS-challenge**: **Không có** trong phần `<head>` này — không thấy FingerprintJS, `/lander`, `cf-chl`/`__cf_bm`, hay `window.location` redirect; chỉ có `application/ld+json`. Lưu ý: HTML bị cắt giữa chừng nên chưa loại trừ script ở `<body>`/cuối trang.
3. **URL đoán**: `https://truyennet.org/<story-slug>/` (trang truyện) · `https://truyennet.org/<story-slug>/chuong-1/` (chương) · `https://truyennet.org/the-loai/<genre-slug>/` hoặc `/danh-sach/truyen-moi/` (listing).
4. **Ghi chú**: URL phẳng (không prefix `/truyen/`) là suy đoán từ `canonical` gốc `https://truyennet.org/` + không có rewrite hint nào khác — cần 1 mẫu HTML trang truyện để chốt chắc.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

## 🔬 DEEP NGUỒN — truyennet.org · slot 331045 (2026-08-25 15:38 +07)
```
- **Engine**: Không phải WordPress/Madara (không có `wp-content`, `wp-json`, `generator`, emoji-script) và không có dấu Hako. Nhiều khả năng **custom PHP server-side render (Laravel/CI-style)** — dấu hiệu: `<!doctype html>` viết thường, asset gốc `/images/default.jpg`, `/favicon.ico`, head tự soạn tay + `ld+json` thủ công.
- **Fingerprint/JS-challenge**: **Không có** trong phần head này — không thấy FingerprintJS, `/lander`, `cf-`/`__cf_chl`, hay `window.location` redirect; chỉ có 1 block `application/ld+json`. (Head bị cắt, nên vẫn cần xem `<body>`/footer script để chốt.)
- **URL đoán (story)**: `https://truyennet.org/truyen/{slug}` hoặc `https://truyennet.org/{slug}`
- **URL đoán (chapter)**: `https://truyennet.org/truyen/{slug}/chuong-1` và `https://truyennet.org/{slug}/chuong-1.html`
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.
