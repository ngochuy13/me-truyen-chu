
## 🔬 DEEP NGUỒN — truyennet.org · slot 330987 (2026-08-22 00:59 +07)
```
1. **Engine:** không phải WordPress/Madara (0 dấu `wp-content`, `wp-json`, `madara`), không Hako/Laravel lộ dấu — head viết tay + asset gốc phẳng (`/images/default.jpg`, `/favicon.ico`) ⇒ **custom PHP/HTML server-render (theme tự code)**.
2. **Fingerprint/JS-challenge:** **không thấy** trong đoạn này — chỉ có `<script type="application/ld+json">` (schema WebSite); 0 FingerprintJS, 0 `/lander`, 0 `cf-*`/`__cf_bm`, 0 `window.location` redirect. Lưu ý: mới là phần `<head>` bị cắt, chưa loại trừ script cuối `<body>`.
3. **URL đoán (story/chapter):**
   - `https://truyennet.org/truyen/<slug>/` — trang truyện
   - `https://truyennet.org/truyen/<slug>/chuong-1` — trang chương
   - `https://truyennet.org/the-loai/<slug>` hoặc `/danh-sach/truyen-moi` — listing để crawl slug
4. **Kết luận:** site tĩnh-hoá đơn giản, khả năng cao crawl được bằng HTTP request thường (chỉ cần `User-Agent` + `Referer`), không cần headless browser — nhưng nên test 1 URL chương thật để xác nhận nội dung không load qua AJAX.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.
