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
## 2026-09-10 (lượt lặp) — truyentv (code id tvtruyen, host tvtruyen.vip): timeout 3/3 lần trong lượt này (DNS ổn, connect không tới), downgrade healthy→degraded, lần fail đầu (09-04 ghi 200). Theo dõi 2 lượt nữa; nếu vẫn fail → dead. inApp=true nên nếu dead phải báo ngay. Các nguồn khác healthy.
## 2026-09-10 (lượt lặp) — truyentv/tvtruyen.vip: retest 4 lần, 1×200 + 3×timeout → INTERMITTENT, giữ degraded (không dead vì có 200 thật; không healthy vì chủ yếu timeout). Run 2 theo dõi.
## 2026-09-10 (lượt lặp) — truyentv/tvtruyen.vip run3: 1×200 + 2×timeout, intermittent kéo dài, giữ degraded (không dead nhờ có 200 mỗi lượt). Khác: truyenfull.live, truyenchu.top, mangadex healthy. Không repo <10.
## 2026-09-10 (lượt lặp) — truyentv/tvtruyen.vip run4: probe 20s toàn timeout NHƯNG probe 25s → 200 (1.49s). Kết luận KHÔNG DEAD — site chậm/không ổn định, cần timeout ≥25s. Giữ degraded. (Cluster: tvtruyen.vip nằm sau Cloudflare 104.21/172.67 — kết nối intermittent từ môi trường.)
## 2026-09-10 (lượt lặp) — truyentv/tvtruyen.vip: CHUẨN ĐOÁN ĐƯỢC — tvtruyen.vip (app khai) 301 → www.tvtruyen.live (ỔN ĐỊNH 200 ×3 ~0.3s). Vậy nguồn KHÔNG chết, chỉ host .vip intermittent. Giữ degraded, ghi để implement sau đổi host sang .live.
## 2026-09-10 - truyentv: .vip lẫn .live đều intermittent từ môi trường (200 thật + 000 xen kẽ), không dead; khả năng Cloudflare/geo. Giữ degraded.
## 2026-09-10 (lượt lặp) — health-check xoay vòng: jikan, kitsu, mangadex, vnexpress-rss, pinecast đều 200. Không có thay đổi.
## 2026-09-10 (lượt lặp) — tieuthuyet.vn: SSL connection timeout 4/4 (DNS ổn, http 301 loop về https chậm). Lần fail đầu (09-04 200). degraded, inApp=true, theo dõi. Truyentv giữ degraded.
## 2026-09-10 (lượt lặp) — tieuthuyet FAIL 2 lượt liên tiếp (timeout toàn bộ) — gần ngưỡng dead, inApp. truyentv: tvtruyen.live ổn định (200) trong khi .vip intermittent → đổi host nên làm khi implement.
## 2026-09-10 (lượt lặp) — tieuthuyet HỒI PHỤC 3/3 × 200 (~0.3s), healthy trở lại. 2 lượt timeout trước là flake, không dead. (Lessons: 2 lượt chưa đủ kết luận; source sau Cloudflare hay flake.)
## 2026-09-10 (lượt lặp) — truyentv: .vip 2/2 timeout, .live ổn định 200. Củng cố đề xuất đổi host .vip→.live khi implement. Khác: tvmaze, phimapi, mangadex, .live healthy.

## 2026-09-11 10:40 — discover · hướng: LNReader/lnreader-plugins + vBook-Extensions + WebSearch site truyện chữ/light novel/đam mỹ
Hướng mới: me-truyen-chu đang ~36 nguồn gần hết là WordPress truyenfull-convert. Nhắm **kho khác loại**: light novel dịch, sáng tác Việt, đam mỹ/ngôn tình chuyên sâu.

**Ứng viên đạt (1):**
- `hako` (ln.hako.vn) — **kept `untested`** (chưa verify trọn 5 cửa): Cổng light novel + sáng tác Việt lớn nhất VN, kho khác hoàn toàn app. List + detail + search server-render 200 (tim-kiem, /truyen/<id>-<slug>, /c<chapid>). **Rào cản**: nội dung chương bị obfuscate `div#chapter-c-protected data-c=...` XOR-shuffle, cần decrypt bằng JS external (plugins.js). Chưa lấy được plaintext → chưa tính `healthy`. Ghi rõ để MODE=implement có decryptor.

**Ứng viên trượt (5):**
- `valvrareteam` — Next.js, chương client-render ("Đang tải...", không API JSON) → cần browser engine, loại.
- `sangtacviet` — platform aggregator render JS (ui.swiftload), /search/ không trả data server-side; metruyenchu.org, truyen247.pro redirect về family này → cùng kho, loại.
- `truyendammy` — Next.js link nội bộ về truyenfull.vip/truyenvip.com (đã có trong app) → mirror family truyenfull, loại.
- `zingtruyennew` — WP Flatsome nhưng /tong-hop//truyen-chu/ chỉ là listicle review 'Top 5/6/7 truyện', không có catalog chương → không đủ 5 cửa.
- (ẩn/000 từ môi trường): vip.bachngocsach, truyentienvuc, truyentiki, zingtruyen.net, truyendichz, thichtruyen, hamtruyenmoi, gettruyen — timeout từ môi trường test, chưa kết luận (ghi nhận để lượt sau dò lại).

**Health-check nhỏ (4 nguồn in-app cũ nhất):** doctruyenvn 200, etruyen.online 200, hangtruyenchu 200, metruyen.org 200 — đều healthy, không đổi.

**Hướng lượt sau:** Hako thiếu plaintext content → tải plugins.js phân tích thuật toán XOR-shuffle để chốt implement hoặc loại. Đồng thời retry các host 000 (bachngocsach, thichtruyen...) bằng timeout dài + WorldIP đổi geo để lọc mirror vs kho thật.
