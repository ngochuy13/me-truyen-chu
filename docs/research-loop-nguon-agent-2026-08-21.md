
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

## 🔬 DEEP NGUỒN — truyennet.org · slot 330981 (2026-08-21 15:37 +07)
```
1. **Engine**: HTML thuần do PHP tự viết (khả năng cao Laravel/CodeIgniter-Blade) — không có dấu vết WordPress/Madara (`wp-content`, `wp-json`, comment Yoast/RankMath), không phải Hako; ảnh nằm ở `/images/` phẳng, meta SEO viết tay, `twitter:site` là domain chứ không phải @handle.
2. **Fingerprint/JS-challenge**: không thấy trong phần `<head>` này — chỉ có JSON-LD `WebSite`; không có FingerprintJS, `/lander`, `/cdn-cgi/challenge-platform/`, hay `window.location` redirect. (Chỉ kết luận cho đoạn head; script chặn thường nằm cuối `<body>` nên chưa loại trừ được.)
3. **URL đoán**: `https://truyennet.org/truyen/{slug}` · `https://truyennet.org/truyen/{slug}/chuong-{n}` · `https://truyennet.org/danh-sach/truyen-moi` (biến thể hay gặp: `/doc-truyen/{slug}` hoặc slug ngay ở root `/{slug}/chuong-{n}`).
4. **Độ tin cậy**: mục 1 cao, mục 2 trung bình (head bị cắt), mục 3 là suy đoán theo convention site truyện VN — cần 1 trang chi tiết thật để chốt.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

## 🔬 DEEP NGUỒN — truyennet.org · slot 330983 (2026-08-21 18:42 +07)
```
**1) Engine:** HTML thuần render server-side (custom PHP, non-CMS) — không có dấu vết `wp-content`/`wp-json`/Madara, không có `<meta name="csrf-token">` kiểu Laravel, không có `data-*` của Hako; head viết tay (whitespace lộn xộn, `/images/default.jpg`, `/favicon.ico` ở root).

**2) Fingerprint/JS-challenge:** Không có trong phần head này — chỉ 1 `<script type="application/ld+json">` (schema WebSite). Không thấy FingerprintJS, `/lander`, `cf-chl`/`__cf_bm`, hay `window.location` redirect. Lưu ý: mới chỉ đọc head, challenge có thể nằm ở cuối `<body>` hoặc ở tầng CDN (response header).

**3) URL đoán:** `https://truyennet.org/<story-slug>/` · `https://truyennet.org/<story-slug>/chuong-1/` · `https://truyennet.org/the-loai/<genre-slug>/` (biến thể hay gặp: `/truyen/<slug>`, `/<slug>/chapter-1`).

**4) Kết luận:** Site tĩnh-hoá đơn giản, khả năng cao chỉ cần GET + parse HTML (đặt User-Agent thật, throttle); chưa cần headless browser trừ khi test thấy 403/JS-gate ở tầng CDN.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

## 🔬 DEEP NGUỒN — truyennet.org · slot 330985 (2026-08-21 21:52 +07)
```
Phần HTML sau `HTML đầu:` bị rỗng — không có nội dung nào được gửi kèm, nên mình không bóc được gì (và bạn yêu cầu *chỉ* dựa vào HTML mẫu, nên mình không đoán từ trí nhớ).

Bạn dán lại giúp phần `<head>` + vài trăm dòng đầu `<body>` (giữ nguyên các thẻ `<script>`, `<link>`, `<meta name="generator">`, và các `href` trong menu/danh sách truyện) — mình trả về đúng 4 dòng markdown như yêu cầu.

Nếu muốn, mình có thể tự `WebFetch` https://truyennet.org để lấy HTML rồi phân tích — nói một tiếng là mình chạy.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.
