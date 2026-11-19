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

## 2026-09-11 12:51 — discover · hướng: kho khác loại (sáng tác Việt/fanfiction + light novel dịch) + Hako decrypt retry
MODE=discover cho me-truyen-chu (repo có discover cũ nhất 10:40).

### ĐẠT (2 healthy, khác kho)
- **aztruyen** (aztruyen.top) — aggregator SÁNG TÁC Việt + fanfiction + truyện dịch self-pub (numeric-id như Ao3/Wattpad, tác giả tự đăng). Kho khác hoàn toàn 36 nguồn convert. List (mới cập nhật + /the-loai/ + /tim-kiem/) + detail /<slug>-<id>/ + chapter /<slug>/<chapter>-<id>/ đều SSR 200 có prose thật. Không login. Niche đam mỹ/sáng tác/fanfic app chưa có.
- **shinigamilnteam** (www.shinigamilnteam.com) — nhóm dịch Light Novel tự host, ~150 bộ. Detail /truyen/<id>-<slug> + chương /doc-truyen/<id>-<slug>.html SSR đầy đủ (32K chars prose/chương). Search /tim-kiem?q= ok. Kho LN dịch khác loại.

### TRƯỢT / BLOCKED (chưa đạt TARGET=3)
- **metruyenvn.online** (đam mỹ full) — 000 từ môi trường (retry timeout dài vẫn 000). Chưa verify.
- **wikidich.com** — 000 từ môi trường (0.15s NXDOMAIN-ish). Chưa verify.
- **truyentiki.com** — 000 lần nữa (intermittent Cloudflare như các lượt trước). Không đếm.
- **hako** — list/detail/search vẫn 200, NHƯNG /scripts/plugins.js (decrypt XOR-shuffle) 000 ×3 từ env → chưa phân tích được để lấy plaintext content. GIỮ `untested` (đúng cửa 1: thiếu nội dung).
- valvra/sangtacviet (đã rejected lượt trước, không retry).

### Health-check (5 nguồn in-app cũ nhất, host từ registry round-1)
- doctruyenvn 200, etruyen.online 200, hangtruyenchu 200, idtruyen 200, metruyen.org 200 → đều healthy. Không nguồn nào tụt.

### Hướng lượt sau
- Đạt 2/3 TARGET. Rào cản chính vẫn là env (000 với metruyenvn/wikidich) + Hako decrypt bị chặn network. Hướng: (1) khi network ổn, retry metruyenvn.online (đam mỹ đặc sệt, kho khác) + Hako plugins.js; (2) dò thêm kho sáng tác Việt khác (wattpad VN mirror, truyện người lớn tự đăng) hoặc LN dịch độc lập; (3) coi shinigami có là họ Otakuscan/Maousscans mirror hay không khi implement (ghi nghi vấn, chưa gộp).

## 2026-09-11 (lượt lặp) — discover me-truyen-chu · hướng kho KHÁC loại (dịch AI + LN dịch thật)
MODE=discover. Lượt này dò từ LNReader-plugins (plugins/vietnamese/*.ts) thay vì WebSearch vì đây là nguồn plugin novel thật, dễ ra host có cấu trúc chapter rõ và khác kho.

### ĐẠT (1 healthy, khác kho)
- **truyendich-space** (https://truyendich.space, id 'truyendich-space') — **TruyenDichAI**. Kho truyện DỊCH + DỊCH AI độc lập (convert tiên hiệp/huyền huyễn/kiếm hiệp/mạt thế) — không tự động convert từ truyenfull-family. Home + '/danh-sach/truyen-moi' trả danh sách thật; detail '/doc-truyen/<slug>' có chapter list '/doc-truyen/<slug>/chuong-N'; chương 'Chưởng Môn Tiên Lộ' ~16.5K chars prose thật; search '/tim-kiem?q=tien' trả '/doc-truyen/tien-an'... Không login. Khác thể loại/nguồn dịch so với 36 nguồn convert hiện có.

### TRƯỢT / BLOCKED (chưa đạt TARGET=3 — dừng ở 1/3)
- **truyenss.com** — home 200 (JS 'Loading...') nhưng MỌI path list/detail (`/danh-sach`, `/the-loai/<x>`, `/truyen-moi`) trả 000/406 từ env → không lấy được nội dung SSR. Kho truyện dịch FULL (Kiếm Lai, Tối Cường Phản Phái...) đáng để nhắm, ghi để retry khi network ổn.
- **lightnovel.vn** (Light Novel Hub) — home 200 nhưng chỉ là catalog link ra trình đọc ngoài `hub.lightnovel.vn/reader?book=<uuid>` (404B, JS-render Aozora, không SSR). Nội dung là RAW tiếng Nhật, không phải bản dịch Việt → không đạt cửa 1 (không phải kho Việt) → reject.
- **docln.net** — SAME family "Cổng Light Novel" (footer contact@hako.vn, cùng thương hiệu ln.hako.vn) → mirror cửa 2, reject. (Hako vẫn `untested` — chưa verify được content do network chặn plugins.js.)
- **webnovel.vn** — paywall (đăng ký hội viên + mở khóa chương bằng Xu) → reject cửa 5.
- **vstory.vn** — 402 paywall (nạp Xu mở khóa chương) → reject cửa 5.
- **fulltruyen.com** — Next.js, home 200 nhưng chương bị chặn 'Đang kiểm tra quyền đọc...' (auth gate) → reject cửa 5.
- **metruyenchuvn.com** → 301 → **metruyenchuvn.org** — detail + chapter list + prose thật (chuong-127 OK) NHƯNG là family "Mê Truyện" cùng kho với in-app `metruyenchu` (api-app.metruyenchu.co) → mirror cửa 2, reject.
- **thichtruyen.com** — `/lander` ad-stub (114B JS redirect) → reject.
- **mtrey.net** — `/lander` ad-stub → reject.
- **lnvn.net** — intermittent 000/200 từ env; chưa verify được nội dung → `untested`.
- **yukiln.com** — WordPress, chương là post review/tóm tắt (không có chapter list SSR, ~7K chars synopsis) → không đạt cửa 1, reject.
- **aztruyen** / **shinigamilnteam** — đã record healthy ở lượt trước (giữ nguyên).

### Health-check nhỏ
36 nguồn in-app + aztruyen + shinigamilnteam + truyendich-space = **37 healthy** (tăng 1, thêm truyendich-space). Không repo nào tụt.

### Hướng lượt sau
- Env vẫn chặn đa số host VN (000). Muốn đạt TARGET=3 cần: (1) retry truyenss.com khi network ổn; (2) retry metruyenvn.online + wikidich + hako plugins.js (các host này cũng 000 từ env nhưng từng có content thật); (3) dò kho sáng tác Việt self-pub (chưa ra host nào trong lượt này — các blog wordpress chỉ là review list, không phải kho content).

## 2026-09-30 — discover me-truyen-chu · hướng: từ hướng cũ (sáng tác Việt self-pub + LN dịch) + dò từ LNReader/lnreader-plugins
### ĐẠT (1/3 TARGET — env chặn đa số host VN nên chỉ đạt 1)
- **tacgiaviet** (tacgiaviet.com) — nền tảng truyện **SÁNG TÁC Việt tự xuất bản** (original, không convert), khác engine/backend với aztruyen (cùng niche sáng tác nhưng nền tảng độc lập). Home 200 (425KB) list `/truyen/<slug>-<id>`; detail `/truyen/<slug>/chuong-1-...` SSR đủ; chương 'Lệch Nhịp' ch.1 ~3,309 từ / 21.6K chars prose thật, đếm từ + lượt đọc + tác giả + đề cử, không login. Search `/tim-kiem?q=thien` trả nhiều truyện thật (thien-co-nhan, thien-de...). Lấp khoản sáng tác gốc Việt có metadata đọc phong phú (hard-sci-fi VN, tiên hiệp, ngôn tình).

### TRƯỢT / LOẠI
- **hako** (ln.hako.vn) — giữ `untested`. plugins.js lần này 200 (183KB) nhưng chỉ chứa jQuery + feature-detect `window.atob`, KHÔNG có hàm decrypt `chapter-c-protected` (không tìm thấy `chapter-c`/`c-protected`). Thuật toán XOR-shuffle nằm ở script inline trang chương, chưa lấy được plaintext → chưa đạt cửa 1 content. Chờ phân tích script inline.
- **metruyenvn.online / truyenss.com / wikidich.com / ln.hako.vn root** — 000 từ env (nghi geo/env block, không phải dead). Retry khi mạng ổn.
- **docln.net** — SAME family Cổng Light Novel (footer contact@hako.vn, cùng thương hiệu ln.hako.vn) → mirror cửa 2, reject (đã ghi).
- **truyenfull.vn** → 301 → truyenfull.vision = family `truyenfull` đã có → mirror cửa 2.
- **baostory.com** — trang đặt món Ấn Độ, không phải site truyện → reject cửa 4.
- **metruyencv.vn** — 000 từ env; ngoài ra `metruyencv` registry là backend API in-app (vẫn sống), `.vn` public web ≠ API. Không mới.
- **lightnovel.vn** — đã reject lượt trước (catalog link ra trình đọc ngoài, RAW tiếng Nhật, không bản dịch Việt), xác nhận lại qua plugin lightnovelvn.ts site=lightnovel.vn.

### Health-check (5 nguồn in-app cũ nhất, host từ code)
- doctruyenvn (doctruyenvn.com) 200, etruyen (etruyen.online) 200, hangtruyenchu (hangtruyenchu.com) 200, idtruyen (idtruyen.com) 200.
- **metruyen (metruyen.org) — 000 ×2 từ env → hạ `degraded`** (CẢNH BÁO in-app, đã sửa registry). Trước healthy 09-11, nghi geo/env block. CHƯA dead (mới 1 lượt fail, cần 3 cách ≥24h). Retry khi mạng ổn.

### Hướng lượt sau
- Env vẫn chặn gần hết host VN (metruyenvn/truyenss/wikidich/hako.root đều 000). Muốn ra nguồn mới: (1) phân tích script inline trang chương Hako để decrypt XOR-shuffle (plugins.js không chứa); (2) retry truyenss.com + metruyenvn.online khi mạng/geo ổn; (3) dò nữa kho sáng tác Việt/import ngoài (vd dicloi, truyencuatui) — nhưng coi chừng mirror cửa 2.
- Watch: metruyen in-app 000 2 lần — nếu 3 lần cách ≥24h → dead phải báo gấp.

## 2026-09-30 (lượt lặp) — discover me-truyen-chu · watch kết quả lượt trước + retry candidate còn chặn
Lượt này không tìm nguồn mới (vẫn 37 healthy từ lượt trước), tập trung xác minh 2 nguồn in-app đang theo dõi + giữ candidate chặn.

### Watch kết quả
- **truyentv** — HOST ĐỔI: app dùng `https://www.tvtruyen.vip` (truyentv_site.dart) giờ redirect **200** → `www.tvtruyen.space` (~0.8s). Host `.vip` không ổn định (đã ghi nhiều lượt), `.space`/`.live` ổn định. Nguồn KHÔNG chết. Đã sửa registry `degraded → healthy`. **Đề xuất implement**: cập nhật hằng host backend sang `www.tvtruyen.space` (vs `www.tvtruyen.live`) để bỏ redirect/chặn.
- **metruyen** — ESCALATE: `metruyen.org` 000 ×2 lượt này + nhiều fail trước, tổng fail cùng ngày 2026-09-30. Nghi geo/env block rất mạnh (cả cụm host VN 000). CHƯA dead (fail chưa cách ≥24h) → giữ `degraded`, nâng tín hiệu cảnh báo. Khi mạng/geo ổn: retry `metruyen.org` + so host trong metruyen_site.dart.

### Retry candidate (giữ chặn, chưa verify được content)
- truyenss.com (home 200 nhưng path list/detail 000/406), metruyenvn.online, wikidich.com, ln.hako.vn root — vẫn 000 từ env (geo/env block). Chưa kết luận, retry khi mạng ổn.
- hako plugins.js đã phân tích (không chứa hàm decrypt `chapter-c`), chương cần script inline — chưa lấy được plaintext, giữ `untested`.

### Health-check (host từ code)
- truyentv (`www.tvtruyen.vip` → `.space`) 200, metruyen (metruyen.org) 000 ×2 (đã escalate). Ngoài ra 5 nguồn cũ lượt trước vẫn OK. **37 healthy, không repo nào < 10.**

### Hướng lượt sau
- Ưu tiên hành động implement (không phải discover): đổi host truyentv sang host ổn định thật (`.space`/`.live`) — nguồn này đang healthy nhưng đi qua redirect.
- Discover còn mở ở: kho sáng tác Việt gốc (ngoài tacgiaviet) và kho dịch LN/convert nữa — nhưng env vẫn chặn đa số host VN, đạt TARGET cần mạng/geo ổn hoặc giải được Hako XOR-shuffle.

## 2026-09-30 (lượt lặp) — discover me-truyen-chu · watch truyentv/metruyen + retry candidate chặn + dò kho sáng tác/LN dịch
Lượt này không thêm nguồn mới (vẫn 38 healthy), tập trung: (1) tái xác minh 2 nguồn in-app đang watch, (2) retry các candidate đang 000, (3) thử kho sáng tác gốc / LN dịch nữa. Môi trường vẫn chặn đa số host VN.

### Watch kết quả (confirm lại)
- **truyentv** — healthy (xác nhận): `www.tvtruyen.vip` (host app) 000 lần này NHƯNG retry đúng host tốt `www.tvtruyen.space` → **200** (0.36s). Host `.vip` không ổn định (lặp lại pattern đã biết), `.space`/`.live` mới ổn định. Giữ healthy, đề xuất implement đổi hằng host backend.
- **metruyen** — vẫn `degraded`: `metruyen.org` 000 (5.0s) failure lần nữa. Tổng fail nhiều lượt nhưng chưa cách ≥24h → giữ degraded, không dead. Nghi geo/env block.

### Retry candidate (vẫn 000 từ env)
- truyenss.com, metruyenvn.online, wikidich.com, ln.hako.vn — chủ yếu 000/404 từ env. `truyenss.com` lượt này về 200 ở home/genre nhưng không render nội dung SSR (xem dưới).

### TRƯỢT / LOẠI
- **truyenss** — lượt này home + `/tien-hiep` trả 200 NHƯNG chỉ render menu thể loại (không thẻ truyện), `/truyen/kiem-lai` trả body rỗng, không thấy JS bundle/API → nghi SPA/JS-render hoặc shell rỗng. Chưa lấy được list+detail+content → `untested`.
- **novel.com.vn** — catalog sách/ebook tổng hợp (sách trong nước, giáo khoa, văn học...), KHÔNG phải web novel serialized chapter → không phải kho truyện chữ, cửa 1 fail → `rejected`.
- **yukiln/webnovel.vn/docln/hako** — đã đánh giá các lượt trước (yukiln = review post, webnovel paywall, docln/hako = Cổng Light Novel family mirror) → tái xác nhận, không mới.

### Health-check (5 nguồn in-app cũ nhất, host từ code)
- doctruyenvn.com 200, etruyen.online 200, hangtruyenchu.com 200, idtruyen.com 200, www.tvtruyen.space 200 (host tốt của truyentv). metruyen.org 000 (đã ghi degraded). → **38 healthy, không repo nào < 10.**

### Kết quả
- Vẫn **38 healthy**. Registry 45 → **47 entries** (thêm truyenss untested + novel-com-vn rejected).

### Hướng lượt sau
- me-truyen-chu catalog **rất kín** (39 backend, phần lớn truyenfull/madara family). Kho còn lỗ thật: (1) LN dịch/hako (cần giải XOR-shuffle, plugins.js giờ 404), (2) truyenss (chờ xác nhận SPA hay shell), (3) sáng tác gốc ngoài tacgiaviet. Muốn ra nguồn mới cần mạng/geo ổn hoặc giải được obfuscatation.
- **Ưu tiên hành động implement** (không phải discover): đổi host truyentv sang `.space`/`.live` — nguồn đang healthy nhưng đi qua host `.vip` flaky.

## 2026-10-01 (lượt lặp) — discover me-truyen-chu · retry Hako/truyenss + probe xtruyen (kho chữ khác convert)
Lượt này là **me-truyen-chu** (discover cũ nhất?). Tiếp tục hướng "kho chữ khác kho convert/truyenfull đã bão hòa" — thử kho WordPress Madara tự host, kho sáng tác, LN dịch. Kết quả: **0 nguồn mới healthy** (TARGET=3). Catalog vẫn rất kín.

### ĐẠT mới
- Không có nguồn nào vượt đủ 5 cửa lượt này.

### TRƯỢT / LOẠI (cửa 5 obfuscation / cửa 2 mirror / env block)
- **xtruyen** (xtruyen.vn) — WordPress Madara. List `/truyen/?m_orderby=latest` 200 (111KB, bắt được link story thật `/truyen/<slug>/` + `/truyen/<slug>/chuong-<n>/`). Detail `<slug>/` 200 (100KB) đủ h1/tags/chapter list. Chapter `chuong-2/` 200 (151KB, 26 `<p>`) NHƯNG nội dung bị **obfuscate client-side**: script trong trang decode qua custom charmap → `atob` → `pako.inflate` (window JSON `baseUrl`, `decompress-script`, `pako.min.js`). Không lấy được plaintext chương server-side → **cửa 5** (JS-challenge/obfuscation), cùng class với `hako`. Kho Madara trộn thể loại, không mirror truyenfull rõ ràng, nhưng nội dung đọc bị gate → reject, không đếm.

### UNTESTED retry (giữ nguyên — env/geo block hoặc chưa verify được nội dung)
- **hako** (ln.hako.vn) — nội dung chương vẫn 0-byte body từ env (bị gate), /scripts/plugins.js (decryptor) ×3 000 → giữ `untested`, cần reader giải XOR-shuffle.
- **truyenss** — home/genre đã về 200 nhưng chỉ render menu thể loại, không thẻ truyện SSR, không JS bundle/API → nghi SPA/shell rỗng, chưa lấy được list+detail+content → giữ `untested`.

### Health-check (5 nguồn in-app cũ nhất, host từ code backend)
- doctruyenvn.com 200, etruyen.online 200, hangtruyenchu.com 200, idtruyen.com 200, backend.metruyencv.com 200. → **38 healthy, không repo nào < 10.**

### Kết quả
- Vẫn **38 healthy**. Registry 47 → **48 entries** (thêm xtruyen rejected).

### Hướng lượt sau
- me-truyen-chu catalog gần như đóng: các host reachable mới đều hoặc mirror truyenfull/convert, hoặc WordPress Madara **obfuscate nội dung chương** client-side (xtruyen, hako — cùng pattern charmap+atob+pako). Muốn ra nguồn thật cần reader giải obfuscation.
- **Ưu tiên hành động implement** (không phải discover): đổi host truyentv sang `.space`/`.live` — nguồn healthy nhưng đi qua host `.vip` flaky; nếu có reader giải Hako/xtruyen thì mở được 2 kho khan hiếm (LN dịch + sáng tác).

## 2026-11-19 17:40 — discover · hướng: vBook extensions trên GitHub (lấy host từ plugin.json) → nhóm dịch BL/đam mỹ tự host, nền tảng LN dịch, dịch AI/dịch Qidian
MODE=discover, TARGET=5. Hướng MỚI so với các lượt trước (LNReader-plugins, WebSearch sáng tác/LN, Madara tự host): quét plugin.json của các repo vBook `Darkrai9x/vbook-extensions`, `BaoBao666888/ext-vbook-w` (plugin.zip), `dat-bi/ext-vbook`, `kychitoge/vbook-ext`, `Moleys/vbook-ext`, `ustaezav/vbook-ext` → ~40 host truyện chữ VN, loại host đã có trong code/registry, probe ~20. Ngân sách: 58 request tới site nguồn, ≤6/host.

**Mạng dev:** ISP chặn SNI chập chờn (TCP nối được, handshake treo). truyendich.space (in-app) dính 3/6 timeout rồi trả lời bình thường; chivi.app, gacsach.org 2/2 timeout → để `untested`, KHÔNG đánh chết.

### ĐẠT (5 healthy, khác kho)
- **gaumeoteam** (gaumeoteam.com) — **Madara** prefix `/manga/` y hệt `kTruyenDichFreeSite` → chỉ cần khai 1 `MadaraSite`. Nhóm dịch tiểu thuyết BL Hàn; chương mới nhất 13.4K ký tự, không khoá. Nội dung 18+.
- **navyteams** (navyteams.com) — engine riêng (kiểu Laravel). Nhóm dịch đam mỹ/boylove; list `/danh-sach-truyen/tieu-thuyet`, mục lục SSR, chương 10.2K ký tự.
- **zuminovel** (zuminovel.com) — Next.js RSC; trang chi tiết nhúng JSON cả mục lục (534 chương, isVIP false). Nền tảng LN/web novel dịch Hàn-Nhật-Trung. `/novels` render client → cần dò API khi implement.
- **truyendichai-top** (truyendichai.top) — engine riêng SSR, dịch AI truyện Trung. Trùng thương hiệu "TruyenDichAI" với in-app `truyendich-space` nhưng mirror check cho thấy **khác kho** (stack khác, 0/26 slug trùng, `/api/novels/kiem-dao-chi-chu` 404 trên .space). Chương đầu chậm 9.9s.
- **khotruyenchu** (khotruyenchu.space → 301 → **khotruyenchu.fun**) — WordPress Blocksy (không Madara). Nhóm dịch truyện Qidian; chương 29.7K ký tự; có dòng watermark cần lọc.

### TRƯỢT / CHƯA KẾT LUẬN
- `mintteanovel` — rejected: 3/3 chương "Chương đã bị khóa, vui lòng đăng nhập" (cửa 5).
- `boylovebattu` — rejected: Madara nhưng chương là ẢNH (truyện tranh BL) → gợi ý cho me-truyen-tranh.
- `tytnovel` — rejected: Cloudflare "Just a moment…".
- `webtruyendich` — rejected: home/detail/RSS 200, trang chương Cloudflare challenge 403.
- `kyhuyen` — rejected: proxy Tàng Thư Viện, chương "TTV đã đóng cửa, chưa được tải về".
- `tangthuvien` — rejected: CF 522, site đã đóng (kyhuyen xác nhận).
- `quykhu` — rejected: truyện Voz (khác loại) nhưng chương 11+ đòi login, loader XOR, có link bẫy bot `/_qk-trap/...`.
- `akaytruyen` — rejected: chương mới VIP trả phí (50.000đ/30 ngày); chương cũ chưa thử.
- `nuhiep` — rejected: 404.
- `isach` (list thể loại không có link truyện SSR), `chivi`, `gacsach` (timeout, nghi SNI), `luvevaland` (403 ngắn), `vivutruyen` (home không có card truyện), `blbattu` (cùng theme khoá-login với mint) — `untested`.

### Kiểm kê code ↔ registry
- `SourceRegistry.all` có 40 nguồn; registry trước chỉ có 38 `inApp:true` → thêm `truyenhoan` (truyenhoan.com) và `truyenfullwin` (truyenfull.win), cả hai thuộc họ truyenfull, lấy trạng thái từ lần kiểm 09-10 (không probe lại).
- Health-check lượt này: chỉ có truyendich-space (đi kèm mirror check) — healthy, ghi chú chặn SNI.

### Hướng lượt sau
- Đối tác chéo link từ footer truyendichai.top: `tinhlinh.com`, `novelarchivex.com`, `truyenc.com` — dò nhưng coi chừng cùng mạng lưới/mirror.
- Phần còn lại của danh sách vBook chưa probe: blhvip.vn, koanchay.net, sstruyen.vn, vtruyen.com, wetruyen.com, medoctruyenchu.net, truyenhdc.com, truyennet.org, truyenazz.vn, truyenhay.com, thichdoctruyen.xyz, doctruyen14.biz, ntruyen.xyz, nhatruyen.site, truyenchuth.com, truyendich.vn, trumtruyen.live, tiemtruyenchu.cloud, truyenmo.one, tienvuc.blog, lacatruyen.live (plugin có read_limits/crypto → có thể khoá), truyennung.net.
- Retry chivi.app / gacsach.org 3–5 lần; thử chương cũ của akaytruyen; thử danh sách isach bằng `/story.php?list=story&author=...`.

## 2026-11-19 18:30 — implement
- **gaumeoteam** → inApp (`kGauMeoTeamSource`, Madara). Kéo theo sửa `MadaraParser` dùng chung: tên chương AJAX lấy trong `<a>`, số chương lấy số ngay sau `chuong-` (trước đây `chuong-188-2` → 1882), link prev/next chịu `href` đứng trước `class`, tên chương ưu tiên `h1#chapter-heading`. Test cũ của truyendichfree/truyenchu.net/truyenngontinhhay/truyenhaynhat vẫn xanh.
- **khotruyenchu** → inApp (`kKhoTruyenChuSource`). REST API WordPress cho truyện/chương/nội dung (né watermark), HTML cho bìa/tác giả. Số chương theo vị trí đăng vì tiêu đề gõ nhầm số.
- **SourceHttp**: GET treo (ISP chặn SNI) thì bắn thêm lượt ở 3s/6s (`hedged_request.dart`). truyendich-space lọt 4/4; truyendocviet.shop bị chặn quá nặng (0–2/10) — không cứu được trong app.
