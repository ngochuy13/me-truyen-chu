# 📋 MeTruyen — Research tổng hợp sáng 20-08 (ý kiến UI/UX/perf + nguồn mới + chạy xuyên đêm)

> Phiên sáng 20-08 · Đối chiếu **code thật** + verify live `curl`.
> **Hệ thống chạy xuyên đêm:** 2 launchd agents — (1) `com.metruyen.nightloop` probe nông mỗi 45', (2) `com.metruyen.research` **DEEP research mới** mỗi 90' (xem phần C).
> **Cập nhật đêm 20-08 (15:0x–16:5x, cron deep):** +2 nguồn low-cost (`doctruyenfree.com`, `lightnovelheaven.com`); `truyendich.vn` blocked (site **đóng cửa**); `khotruyenchu.vn` = OceanWP + CPT `htt_bo_truyen`, chương nạp JS → **Cao, chờ**; **rút P3 load-more** (code thật `reading_page`/`search_page` đã có guard+spinner — mục đóng). Chi tiết: `docs/research-loop-{nguon,uiux}-agent-2026-08-20.md`.

---

## A. UI/UX & Performance — ý kiến (đã đối chiếu code)

### ✅ Đã xử lý tốt (có sẵn trong working tree, chưa commit — nhớ commit)
- **Blur nền giảm sigma 24/30 → 10** (`detail_page.dart`) — hết giật khi cuộn/đổi chương.
- **Feed cache chạy isolate cả đọc + ghi** (`feed_cache.dart`: `Isolate.run`) — mở app không nghẽn UI.
- **Decode ảnh đúng cỡ + prefetch khớp hero** (`image_cache.dart`, `app_cover.dart`).
- **Detail tách component** (`_HeaderBackground`, `_StatsRow`, `_Genres`, ...) — bớt whole-page rebuild.
- **Home gộp setState + repaint boundary + Semantics** (`home_page.dart`).
- **Reader**: content-cache phiên, prefetch chương kế, haptic, epub isolate, restore vị trí đọc.
- **TTL-cache tầng `metruyen_api.dart`** (`_Entry`, TTL 5m–1h) — đáng commit; nit: chưa prune entry hết hạn (RAM phiên phình nhẹ nếu phiên dài).

### 🔴 Còn tồn đọng — nên sửa (xếp theo lợi ích/công sức)
| # | Vấn đề | Vị trí | Tác động | Đề xuất |
|---|--------|--------|----------|---------|
| **P1** | `_navFuture ??=` **không reset khi tải rỗng/lỗi** → mục lục chết âm thầm sau 1 lần lỗi | `reader_page.dart:173,177,183,185` | Bấm "Mục lục" chỉ báo "chưa có danh sách chương" mãi, không thử lại | Trong `_doLoadNav`: khi `nav.isEmpty` hoặc `on ApiException` → `_navFuture = null` để lần sau thử lại (2 dòng, sửa ngay, đã verify root cause đúng) |
| **P2** | Kéo slider cỡ chữ → `setState` **rebuild toàn reader** mỗi nấc | `reader_page.dart` (`_openSettings.onChanged`) | Chương dài giật khi lướt nhanh | Tách text-pane ra widget con, chỉ rebuild pane (dùng `ValueNotifier<ReaderSettings>` hoặc setState cục bộ) |
| **P2** | HTTP thiếu **in-flight dedup** — cùng URL kích hoạt nhiều request trùng | `services/source/source_http.dart` | Tốn băng thông, cache đè | Map URL→Future đang chạy, trả Future chung |
| **P3** | Reader HTTP **chưa retry/backoff** ngoài 1 lần 401 + host failover | `source_http.dart` | Sóng yếu → reader lỗi phải bấm lại tay | Thêm retry 1–2 lần có backoff ngắn cho chapter **GET** (không retry POST) |
| ~~P3~~ | ~~Load-more im lặng + thiếu in-flight guard~~ — **ĐÃ RÚT 16:4x**: code thật `reading_page.dart:118-136,184-191` + `search_page.dart:87-125,205-211` **đã có** guard `if (_loading...) return;` + spinner/skeleton đuôi + `_generation`; `download_page` không load-more (scan thư viện 1 lần) | — | — | **Đóng mục** — không còn tồn đọng |
| **P3** | Accessibility: nút icon-only chưa đủ `Semantics` | `reader_page.dart` (`_TapZone`, chương trước/sau, mục lục) | VoiceOver kém | Thêm label Semantics cho icon-only |

> Những điểm trên đã **verify thật trong code phiên này** (không chỉ gợi ý): P1 root-cause chạy tay xác nhận đúng; dedup/retry hiện `source_http.dart` chỉ nhảy host + 1 lần 401, không dedup/backoff; TTL-cache không prune.

### 💡 Ưu tiên ngay
1. **Batch commit working tree hiện tại** (blur, isolate feed-cache, TTL-cache, decode-width, component detail, truyenfull parser `int.tryParse` — tất cả `flutter analyze` = 0 lỗi).
2. Sửa **P1 `_navFuture`** (2 dòng) trong cùng batch.

---

## B. Nguồn truyện mới

### ✅ Đã verify khả thi — **chưa tích hợp cả 6** (đều KHÔNG có trong `source_registry.dart`)
| Nguồn | Engine | Cấu trúc | Độ khó | Ghi chú |
|-------|--------|----------|--------|---------|
| `truyennet.org` | HTML thuần + `itemprop`/ld+json | `/{slug}`, chương `/{slug}/chuong-{n}-{hash}` | **Thấp** | ✅ fingerprint lại phiên này: không CF/FingerprintJS/`/lander` → sạch, làm đầu tiên |
| `medoctruyenchu.net` | Laravel + `ld+json` Book | `/truyen/{slug}`, chương `/{slug}/chuong-{N}` (`div.chapter-content`) | TB–thấp | Verify đủ selector 18–19-08 |
| `truyensach.com` | Laravel render | `/story/{slug}`, `/story/{slug}/{N}`, list `/books` | TB | Card `a.book-card-home`; không JSON API ẩn |
| `docln.sbs` (Kho LN) | Laravel Hako | `/truyen/{id}-{slug}`, browse `/danh-sach?...&page=N` (~2300 truyện) | TB (cần Dart-decryptor XOR+base64) | chương mã hóa — de-risk OK 19-08 |
| `wikicv.org` | HTML server-render | `/truyen/{slug}/chuong-{n}`, browse `/chuong-moi?start=N` | TB | content đọc được, không mã hóa |
| `saytruyen.vn` | Laravel (cùng họ `medoctruyenchu`) | `/{slug}/chuong-{N}`, genre `/the-loai/...` | TB–thấp | Tái dùng parser `medoctruyenchu` |

### 🆕 Probe thêm đêm 19/20-08 — chưa fingerprint sâu
- `doctruyenfree.com`, `khotruyenchu.com`, `webnovelonline.com`, `lightnovelheaven.com`, `novelsparadise.net`, `truyenchuhay.net`, `truyendich.vn`, `bestlightnovel.com` → **HTTP 200** (`alive`, chưa tích hợp) → đưa vào hàng chờ DEEP fingerprint.
- `ngontinh.vn`, `docviettruyen.com`, `truyenchuonline.vn`, `webnovel.live`, `lightnovelworld.cc`, `novelhall.cc`, `truyenchuan.vn`, ... → HTTP 000/CF-challenge (`trying`) → giữ probe.

### ⛔ Cảnh báo
- `metruyenhot.me` → redirect `metruyenhotvn.com` (đã có) → bỏ.
- `truyentv.online` → nghi re-host TruyenTV đã có → đối chiếu CSDL trước khi nhét.
- `truyenchuan.vn` ký tự "chuan" — **KHÁC** nguồn `truyenchuvip`/`truyenchutop` đã có, đừng nhầm.

### 🎯 Khuyến nghị thứ tự tích hợp
1. `truyennet.org` (rẻ nhất, máu HTML `itemprop`, sạch — làm ngay) → 2. `medoctruyenchu.net` + `saytruyen.vn` (chung Laravel) → 3. `truyensach.com` → 4. `wikicv.org` → 5. `docln.sbs` (kho lớn nhất, tốn công nhất) → 6. fingerprint sâu `doctruyenfree.com`/`khotruyenchu.com`/... nếu cần thêm dung lượng.
> Blueprint chi tiết + selectors: `docs/blueprint-trien-khai.md`, `docs/nguon-moi-de-xuat.md`.

---

## C. "Chạy xuyên đêm" — trạng thái hệ thống

| Agent | Chu kỳ | Làm gì | Trạng thái |
|-------|--------|--------|-----------|
| `com.metruyen.nightloop` | 45' | probe HTTP state + `flutter analyze` + grep pointer | ✅ đã nạp, chạy ổn |
| `com.metruyen.research` | **90'** ⭐mới | **DEEP**: mỗi vòng 1 UI/UX code-review topic → ý kiến `file:line`+P1/P2/P3; so le: fingerprint sâu 1 nguồn alive-chưa-tích-hợp | ✅ vừa nạp, test E2E qua |

- Cả 2 agent vào `startup`... thực tế: launchd agent nạp `RunAtLoad=false` + `StartInterval` → **tự chạy tới sáng, không cần giữ terminal** (macOS chỉ chạy khi máy thức; nếu để sleep qua đêm sẽ tạm ngừng và bắt lại khi thức).
- Verify nhanh sáng: `launchctl list | grep metruyen`; đọc `docs/research-loop-*-{ngày}.md`.
- `flutter analyze` các vòng gần nhất: **0 lỗi / 0 warning**.

---

## D. Việc chốt cho phiên sau
- **UI/UX**: batch commit working tree + sửa P1 `_navFuture`; theo dõi ý kiến DEEP tích lũy trong `research-loop-uiux-*.md`.
- **Nguồn**: bắt đầu `truyennet.org`; gom kết quả fingerprint DEEP của đêm trong `research-loop-nguon-agent-*.md` trước khi chốt parser.
