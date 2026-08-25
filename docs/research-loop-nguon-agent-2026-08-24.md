
## 🔬 DEEP NGUỒN — truyennet.org · slot 331027 (2026-08-24 12:29 +07)
```
- **Engine**: không phải WordPress/Madara (không có `wp-content`, `wp-json`, `generator`); markup thủ công + asset gốc (`/favicon.ico`, `/images/default.jpg`) → PHP custom/Laravel-style SSR, không phải Hako.
- **Fingerprint/JS-challenge**: trong đoạn head này **không có** — chỉ 1 `<script type="application/ld+json">` (schema WebSite); không thấy FingerprintJS, `/lander`, `cf-chl`/`__cf`, hay `window.location` redirect. (HTML bị cắt nên body/footer chưa kiểm chứng được.)
- **URL đoán**: `https://truyennet.org/<slug-truyen>/` (trang truyện) · `https://truyennet.org/<slug-truyen>/chuong-1/` (chương) · `https://truyennet.org/the-loai/<slug>/` (danh mục).
- **Lưu ý**: canonical dạng root gọn + og:url không query ⇒ routing slug-based phẳng, khả năng cao chapter là path con của story chứ không phải `?id=`.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

## 🔬 DEEP NGUỒN — truyennet.org · slot 331029 (2026-08-24 15:33 +07)
```
- **Engine**: không có marker WordPress/Madara (`wp-content`, `wp-json`), không Hako, không Laravel `csrf-token` → nhiều khả năng **PHP custom/MVC + template HTML thuần** (asset gốc `/images/`, `/favicon.ico`, JSON-LD `WebSite` tự chèn); chưa đủ dữ kiện để chốt vì mới có phần `<head>`.
- **Fingerprint/JS-challenge**: **không** — trong đoạn này chỉ có 1 `<script type="application/ld+json">`; không thấy FingerprintJS, `/lander`, Cloudflare (`cdn-cgi`, `__cf_bm`), hay `window.location` redirect.
- **URL đoán**: `https://truyennet.org/truyen/<slug>/` (trang truyện) · `https://truyennet.org/truyen/<slug>/chuong-1/` (chương) · `https://truyennet.org/the-loai/<slug>/` hoặc `?page=2` (list/phân trang).
- **Lưu ý**: HTML bị cắt ở `<script ld+json>`, nên phần `<body>`/footer (nơi hay nhét anti-bot, ajax endpoint) chưa kiểm chứng được.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

## 🔬 DEEP NGUỒN — truyennet.org · slot 331031 (2026-08-24 18:42 +07)
```
- **Engine**: không phải WordPress/Madara (không có `wp-content`, `wp-json`, generator, hay class Madara) — head viết tay, asset ở root (`/favicon.ico`, `/images/default.jpg`), JSON-LD tự chèn → nhiều khả năng **PHP MVC tự viết / Laravel-style template**, không phải Hako.
- **Fingerprint/JS-challenge**: trong đoạn head này **không có** — chỉ 1 `<script type="application/ld+json">` (data thuần, không thực thi). Chưa thấy FingerprintJS, `/lander`, `cf_chl`/`__cf_bm`, hay `window.location` redirect. Lưu ý: đây mới là phần đầu head, challenge có thể nằm cuối `<body>`.
- **URL đoán**: `https://truyennet.org/truyen/<slug>/` (trang truyện) · `https://truyennet.org/truyen/<slug>/chuong-1` (chương) · `https://truyennet.org/the-loai/<slug>` (danh mục).
- **Cách xác minh**: xin thêm phần cuối HTML (trước `</body>`) + 1 link truyện thật từ trang chủ để chốt pattern thay vì đoán.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.
