
## 🔬 DEEP NGUỒN — truyennet.org · slot 330971 (2026-08-21 00:08 +07)
```
- **Engine**: Không phải WordPress/Madara (không có `wp-content`, `wp-json`, `generator`), không có dấu Hako (`/truyen/xxx-abc`, Livewire). Head viết tay, asset gốc `/images/`, `/favicon.ico` + JSON-LD `WebSite` → PHP tự viết hoặc framework MVC nhẹ (Laravel/CI), theme custom.
- **Fingerprint/JS-challenge**: Trong đoạn head này **không có** — chỉ 1 `<script type="application/ld+json">` (data thuần, không thực thi). Không thấy FingerprintJS, `/lander`, `cf-chl`/`__cf_bm`, `window.location`. Lưu ý: HTML bị cắt giữa chừng nên chưa loại trừ script ở cuối `<body>`.
- **URL đoán (story)**: `https://truyennet.org/<slug-truyen>` và `https://truyennet.org/the-loai/<slug>` (canonical gốc `/` phẳng, không prefix `/truyen/`).
- **URL đoán (chapter)**: `https://truyennet.org/<slug-truyen>/chuong-1` (biến thể có thể: `/<slug>/chuong-1.html` hoặc `/<slug>/<id>-chuong-1`).
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

## 🔬 DEEP NGUỒN — truyennet.org · slot 330973 (2026-08-21 03:16 +07)
```
**1) Engine:** Không phải WordPress/Madara (không có `wp-content`, `wp-json`, `generator`); template HTML tự viết + JSON-LD thủ công, URL sạch `/images/...` → nhiều khả năng **PHP MVC custom (Laravel/CodeIgniter-style)**, không phải Hako.

**2) Fingerprint/JS-challenge:** Trong phần `<head>` mẫu **không có** FingerprintJS, `/lander`, script Cloudflare hay `window.location` redirect — chỉ meta SEO/OG + 1 block `application/ld+json`. (Chưa loại trừ được script ở cuối `<body>` vì mẫu bị cắt.)

**3) URL đoán:**
- `https://truyennet.org/<story-slug>/` (trang truyện)
- `https://truyennet.org/<story-slug>/chuong-1/` (chương)
- `https://truyennet.org/truyen/<story-slug>` hoặc `/doc-truyen/<story-slug>/chuong-1` (biến thể dự phòng)

**4) Lưu ý:** Cần xem phần cuối HTML (`</body>`) và 1 URL truyện thật để xác nhận pattern chương + có ajax load nội dung hay không.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

## 🔬 DEEP NGUỒN — truyennet.org · slot 330979 (2026-08-21 12:31 +07)
```
1. **Engine**: Không phải WordPress/Madara (không có `wp-content`, `wp-json`, `generator`) — mẫu HTML tự viết, minify sát nhau, asset gốc `/images/`, `/favicon.ico` ⇒ nhiều khả năng PHP custom / Laravel-style template (Hako cũng loại, vì Hako có markup + `/truyen/<id>-<slug>` đặc trưng và meta khác).
2. **Fingerprint/JS-challenge**: Trong phần head đưa ra **không có** — chỉ `application/ld+json` (schema WebSite). Không thấy FingerprintJS, `/lander`, `cf-` / `__cf_chl`, hay `window.location` redirect. Lưu ý HTML bị cắt nên chưa loại trừ script ở cuối `<body>`.
3. **URL đoán**: `https://truyennet.org/<story-slug>/` (trang truyện) · `https://truyennet.org/<story-slug>/chuong-1/` (chapter) · `https://truyennet.org/the-loai/<genre-slug>/` hoặc `/danh-sach/truyen-moi/` (listing để crawl slug).
4. **Kiểm chứng nhanh**: `curl -sI https://truyennet.org/` xem header `Server`/`Set-Cookie` (`laravel_session`/`XSRF-TOKEN` ⇒ Laravel; `ci_session` ⇒ CodeIgniter) và tail HTML tìm `<script src=` để chốt mục 2.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.
