
## 🔬 DEEP NGUỒN — truyennet.org · slot 331027 (2026-08-24 12:29 +07)
```
- **Engine**: không phải WordPress/Madara (không có `wp-content`, `wp-json`, `generator`); markup thủ công + asset gốc (`/favicon.ico`, `/images/default.jpg`) → PHP custom/Laravel-style SSR, không phải Hako.
- **Fingerprint/JS-challenge**: trong đoạn head này **không có** — chỉ 1 `<script type="application/ld+json">` (schema WebSite); không thấy FingerprintJS, `/lander`, `cf-chl`/`__cf`, hay `window.location` redirect. (HTML bị cắt nên body/footer chưa kiểm chứng được.)
- **URL đoán**: `https://truyennet.org/<slug-truyen>/` (trang truyện) · `https://truyennet.org/<slug-truyen>/chuong-1/` (chương) · `https://truyennet.org/the-loai/<slug>/` (danh mục).
- **Lưu ý**: canonical dạng root gọn + og:url không query ⇒ routing slug-based phẳng, khả năng cao chapter là path con của story chứ không phải `?id=`.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.
