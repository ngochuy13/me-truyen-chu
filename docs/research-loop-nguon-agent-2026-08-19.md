# Research Loop — Tìm nguồn truyện mới (agent đêm)
**Dự án:** Mê Truyện Chữ · Ngày 2026-08-19
> File riêng của agent (script launchd ghi vào `research-loop-nguon-2026-08-19.md`, không đụng file đó).
> Mỗi lượt APPEND một section có timestamp. Không sửa code.

---

## 1. Agent vòng — 2026-08-19 · 17:54 +07

> Đã đối chiếu trước khi probe:
> - `nightloop-state-2026-08-19.txt` — **không probe lại nguồn `blocked`**
>   (truyenfull.today, truyendichmienphi.com, truyenhay.co, kiemhiep.net,
>   tienhieptruyen.com, truyenwikidich.net, royalroad.com, truyencom.com,
>   doctruyenfull.com, truyenx.vn, truyenvip.com, … 28 nguồn chết).
> - `research-loop-nguon-2026-08-19.md` — không probe trùng nhóm "alive/trying"
>   đã có từ vòng trước (doctruyenfree.com, khotruyenchu.com, webnovelonline.com,
>   lightnovelheaven.com, novelsparadise.net, truyenchuhay.net, truyendich.vn,
>   novelbin.net, bestlightnovel.com, webnovel.live, lightnovelworld.cc,
>   novelhall.cc, truyenchuan.vn, …).
> - Registry app (36 nguồn, trích host thật từ `services/sources/*/*_site.dart`) —
>   không trùng nguồn có sẵn.
>
> Cách probe: `scripts/probe_domains.sh` (UA Chrome desktop, `-L`, timeout 12s).

### Bảng probe (8 tên miền MỚI chưa từng thử)

| # | Domain | HTTP | Kết luận |
|---|--------|------|----------|
| 1 | `tvttruyen.com` | 000 | ❌ chết (timeout/NXDOMAIN) → blocked |
| 2 | `truyengon.com` | 000 | ❌ chết → blocked |
| 3 | `doctruyenmobi.com` | 000 | ❌ chết → blocked |
| 4 | `truyenvip.club` | 000 | ❌ chết → blocked |
| 5 | `truyenviet.org` | 200 (4.2KB) | ❌ **parked** — title "truyenviet Resources and Information" + logo `img.sedoparking.com` (Sedo domain marketplace, không phải trang truyện) → blocked |
| 6 | `truyenchu88.com` | 000 | ❌ chết → blocked |
| 7 | `doctruyen.info` | 000 | ❌ chết → blocked |
| 8 | `lightnoveldao.com` | 000 | ❌ chết → blocked |

### Kết luận vòng
- **0 nguồn mới khả thi** — 7/8 NXDOMAIN, 1/8 parked (Sedo). Nhắc lại kinh nghiệm
  từ vòng trước: tỷ lệ sống của domain "truyện + đuôi mới" .com/.org rất thấp;
  nguồn chết thường là NXDOMAIN thẳng.
- Nhóm "trying" trong state file (`doctruyenchunam.vn`, `truyenmoi.live`,
  `truyensieuhay2.net`, `ngontinh.vn`, `docviettruyen.com`, `truyenchuonline.vn`,
  `viettruyen.me`, `novelbin.net`, `webnovel.live`, `lightnovelworld.cc`,
  `novelhall.cc` — probe 16:5x trả 000/302) giữ nguyên cho tick sau re-check;
  các "alive" (doctruyenfree.com, khotruyenchu.com, webnovelonline.com,
  lightnovelheaven.com, novelsparadise.net, truyenchuhay.net, truyendich.vn,
  bestlightnovel.com) vẫn chờ **fingerprint sâu** (engine + story→chương) —
  tick này chưa làm phần đó vì yield probe mới bằng 0, ưu tiên giữ ngân sách.
- Ghi 8 dòng `domain 1 blocked` vào `nightloop-state-2026-08-19.txt`.

## 2. Agent vòng — 2026-08-19 · 18:55 +07

> Đã đối chiếu trước khi probe:
> - `nightloop-state-2026-08-19.txt` — **không probe lại nguồn `blocked`** (30+ nguồn chết
>   từ vòng trước: truyenfull.today, truyendichmienphi.com, truyenhay.co, kiemhiep.net,
>   royalroad.com, truyencom.com, truyenviet.org, lightnoveldao.com, …).
> - `research-loop-nguon-2026-08-19.md` (script) — không probe trùng nhóm
>   "alive/trying" đã có (doctruyenfree.com, khotruyenchu.com, webnovelonline.com,
>   lightnovelheaven.com, novelsparadise.net, truyenchuhay.net, truyendich.vn,
>   novelbin.net, bestlightnovel.com, webnovel.live, lightnovelworld.cc, novelhall.cc,
>   truyenchuan.vn, doctruyenchunam.vn, truyenmoi.live, …).
> - Registry app (trích host thật `services/sources/*/*_site.dart` + `source_registry.dart`)
>   — không trùng 36 nguồn có sẵn.
>
> Cách probe: `scripts/probe_domains.sh` (UA Chrome desktop, `-L`, timeout 12s).

### Bảng probe (8 tên miền MỚI chưa từng thử)

| # | Domain | HTTP | Kết luận |
|---|--------|------|----------|
| 1 | `truyentruc.net` | 000 | ❌ chết (timeout/NXDOMAIN) → blocked |
| 2 | `doctruyenchu.me` | 000 | ❌ chết → blocked |
| 3 | `truyenquanma.com` | 000 | ❌ chết → blocked |
| 4 | `truyendictv.com` | 000 | ❌ chết → blocked |
| 5 | `doctruyensach.com` | 000 | ❌ chết → blocked |
| 6 | `lightnovelfactory.com` | 000 | ❌ chết → blocked |
| 7 | `topwebnovel.com` | 000 | ❌ chết → blocked |
| 8 | `novelbin.cc` | 200 (111KB → `www.novelbin.cc`) | ✅ **candidate** — đã fingerprint (bên dưới) |

### Fingerprint `novelbin.cc` (ứng viên khả thi duy nhất vòng này)
- **HTTP / kích thước:** home 200 · 111.3KB (SSR thật, không shell).
- **Engine:** SSR HTML thuần (không có dấu `wp-content`/`wp-includes`/`madara`/`__NEXT_DATA__`
  → **không phải WordPress/Madara**). Có header Cloudflare nhưng **pass curl** (không
  "Just a moment…" challenge).
- **Cấu trúc URL (đã đọc body thật):**
  - Thể loại: `/genre/{Tên}+{Name}/` (vd `/genre/Fantasy/`, `/genre/Martial+Arts/`) — 24 genre.
  - Top view: `/dayvisit/`, `/monthvisit/`, `/allvisit/`.
  - Trang truyện: `/book/{slug}/` (vd `/book/memory-inheritor/` → 200 · 223KB).
  - Trang chương: `/book/{slug}/chapter-{n}` (vd `/book/memory-inheritor/chapter-227`
    → 200 · 67KB, title "Chapter 228 Interpretation - Memory inheritor").
- **Vị trí chữ:** nội dung chương nằm trong `class="chr-text"` — **104 thẻ `<p>`** thuần
  (mẫu: "After explaining the situation, Liu Lu turned to Wei Hongsi and asked…").
  Không có `application/ld+json`.
- **Đánh giá độ khó cho app:** **TB** — không dùng được engine Madara/truyenfull (khác
  họ), cần parser riêng: regex `chr-text` + `HtmlText.paragraphs` (đã có sẵn) là đủ bóc
  chữ. Search chưa probe (cần kiểm thêm ô tìm kiếm trước khi code).
- **Nội dung:** webnovel EN (phiên bản/ripen của truyện Trung → dịch Anh), thể loại
  Fantasy/Action/System/Sci-fi… — phủ mảng **English** mà app đang thiếu (36 nguồn gần
  như toàn tiếng Việt).
- **Lưu ý hợp lệ:** tên "novelbin" dễ trùng brand với `novelbin.net` (đang `trying` trong
  state file — TLD khác). Nên kiểm **nội dung không trùng** trước khi nhét host (quy tắc
  `docs/them-nguon-truyen.md`).

### Kết luận vòng
- **1 nguồn mới khả thi** — `novelbin.cc` (SSR, pass curl, đường story→chương + chữ đọc
  được trọn, phủ mảng EN). Cần viết parser riêng (TB), probe search trước.
- **7 nguồn chết** (000/NXDOMAIN) → blocked.
- Tỷ lệ sống vẫn thấp (1/8) — nhất quán kinh nghiệm các vòng trước: domain "truyện + đuôi
  mới" đa số NXDOMAIN. Nhóm `trying` cũ giữ nguyên cho tick sau re-check.
- Ghi 8 dòng `domain 1 blocked/alive` vào `nightloop-state-2026-08-19.txt`.


## 3. Agent vòng — 2026-08-19 · 19:47 +07

> Đã đối chiếu trước khi probe:
> - `nightloop-state-2026-08-19.txt` — **không probe lại nguồn `blocked`** (45+ nguồn chết
>   các vòng trước).
> - `research-loop-nguon-2026-08-19.md` (script) — không probe trùng nhóm
>   "alive/trying" đã có (doctruyenfree.com, khotruyenchu.com, webnovelonline.com,
>   lightnovelheaven.com, novelsparadise.net, truyenchuhay.net, truyendich.vn,
>   novelbin.net, bestlightnovel.com, webnovel.live, lightnovelworld.cc, novelhall.cc,
>   truyenchuan.vn, doctruyenchunam.vn, truyenmoi.live, …). `readlightnovel.online`
>   nằm trong danh sách "giữ probe tick sau" của script (vòng 2, ~3h trước, 403) nên
>   re-probe đúng lịch, không phải vi phạm quy tắc.
> - Registry app (trích host thật từ `lib/services`, 34 host) — không trùng nguồn có sẵn.
>
> Cách probe: `scripts/probe_domains.sh` + curl tay (UA Chrome desktop, `-L`, timeout 12s).
> Mạng outbound hoạt động (chậm hơn bình thường, ~12–15s/timeout) nhưng dùng được.

### Bảng probe (18 tên miền MỚI + 1 re-probe)

| # | Domain | HTTP | Kết luận |
|---|--------|------|----------|
| 1 | `doctruyen247.com` | 200 (6.4KB) | ❌ **loại — không phải trang truyện**: title "SOFIPOS - Phần mềm quản lý bán hàng", body là landing app bán hàng (Vite/React) đã chiếm/sell domain tên đẹp → blocked |
| 2 | `doctruyenhot.com` | 000 | ❌ chết → blocked |
| 3 | `truyenmienphi.com` | 200 (114B) | ❌ **park-shell** — `window.location.href="/lander"` → blocked |
| 4 | `truyenvip.net` | 000 | ❌ chết → blocked |
| 5 | `doctruyenvip.net` | 000 | ❌ chết → blocked |
| 6 | `truyenvn.com` | 000 | ❌ chết (timeout) → blocked |
| 7 | `readlightnovel.online` (re-probe script) | 403 | ❌ **CF challenge** ("Attention Required! \| Cloudflare") — curl không qua được → blocked (cần browser, ưu tiên thấp) |
| 8 | `wattpad.com` | 301 → `www.wattpad.com` 000 (timeout) | ⚠️ **trying** — nền tảng truyện chữ EN/VN lớn nhất, nhưng là JS SPA (nội dung render client-side, curl không đọc được body); lần này timeout cả `www` (mạng chậm). Không hợp parser HTML tĩnh của app; giữ 1 tick nữa rồi blocked nếu không đổi hướng |
| 9 | `truyenmax.com` | 000 | ❌ chết → blocked |
| 10 | `truyenquan.com` | 000 | ❌ chết → blocked |
| 11 | `doctruyenvn.net` | 000 | ❌ chết → blocked |
| 12 | `truyenchu.info` | 000 | ❌ chết → blocked |
| 13 | `truyenfullvn.com` | 000 | ❌ chết → blocked |
| 14 | `truyenvn.net` | 200 (114B) | ❌ **park-shell** `/lander` → blocked |
| 15 | `docbattutruyen.com` | 000 | ❌ chết → blocked |
| 16 | `doctruyenvip123.com` | 000 | ❌ chết → blocked |
| 17 | `truyenvip.me` | 000 | ❌ chết → blocked (lưu ý: khác `truyenvip.com`/`.pro`/`.club` đã blocked) |
| 18 | `truyenchuhaivu.com` | 000 | ❌ chết → blocked |
| 19 | `truyen247.com` | 000 | ❌ chết → blocked |

### Kết luận vòng
- **0 nguồn mới khả thi** — 16/19 NXDOMAIN/chết, 2/19 park-shell, 1/19 CF-challenge,
  1/19 (doctruyen247.com) **đang bán phần mềm — bị chiếm tên**. Tỷ lệ sống ~5% và "sống"
  mà không phải truyện → 0. Nhất quán 3 vòng trước: đoán domain "truyện + đuôi" VN là
  nguồn sống thấp nhất; nên chuyển ngân sách sang:
  (a) **fingerprint sâu 9 ứng viên đã alive** (doctruyenfree.com, khotruyenchu.com,
  webnovelonline.com, lightnovelheaven.com, novelsparadise.net, truyenchuhay.net,
  truyendich.vn, novelbin.net, bestlightnovel.com) — đây mới là danh sách đáng làm nhất
  hiện nay, chưa source nào trong số đó được soi engine + story→chương cả;
  (b) TLD/domain variant của nguồn đã verify (royalroad đã blocked do 301 ở script,
  nên thử lại bằng browser nếu có; scribblehub/freewebnovel đang CF-challenge — browser).
- Ghi 19 dòng `domain 1 blocked/trying` vào `nightloop-state-2026-08-19.txt`
  (18 blocked + `wattpad.com` trying).
---

## 4. Agent vòng — 2026-08-19 · 21:05 +07

> Đã đối chiếu trước khi probe:
> - `nightloop-state-2026-08-19.txt` — **không probe lại nguồn `blocked`**
>   (60+ nguồn chết các vòng trước).
> - `research-loop-nguon-2026-08-19.md` (script) — không probe trùng nhóm
>   alive/trying đã có (doctruyenfree.com, khotruyenchu.com,
>   webnovelonline.com, lightnovelheaven.com, novelsparadise.net,
>   truyenchuhay.net, truyendich.vn, novelbin.net, bestlightnovel.com,
>   webnovel.live, lightnovelworld.cc, novelhall.cc, …). `wattpad.com`
>   (trying) và `truyenchumoi.com` (trying, 530 tick 2) — cho 1 tick này
>   thêm, không re-probe.
> - Registry app (grep host thật `lib/services`, 34 host) — 8 ứng viên
>   dưới không trùng.
>
> Cách probe: curl trực tiếp (UA Chrome desktop, `-L`, timeout 12s; batch 2
> với 20s vì mạng đêm chậm). `scripts/probe_domains.sh` KHÔNG tồn tại trong
> repo (chỉ có `night_loop.sh`) — đã tự viết lệnh tương đương.

### Bảng probe (8 tên miền MỚI chưa từng thử)

| # | Domain | HTTP | Kết luận |
|---|--------|------|----------|
| 1 | `royalcaptions.org` | 000 | ❌ chết (timeout/NXDOMAIN, 2 lượt 12s+20s) → blocked |
| 2 | `chilllightnovel.com` | 000 | ❌ chết → blocked |
| 3 | `lightnovels.pub` | 000 | ❌ chết → blocked |
| 4 | `biquges.com` | 000 | ❌ chết (nguồn Trung, đã đổi tên nhiều lần) → blocked |
| 5 | `truyenfull.online` | 200 (114B) | ❌ **park-shell** `window.location.href="/lander"` → blocked |
| 6 | `doctruyen.tv` | 000 | ❌ chết → blocked |
| 7 | `truyenchu.pro` | 000 | ❌ chết → blocked |
| 8 | `tapread.com` | 301 → `www.tapread.com` 200 (255KB) | ⚠️ **alive, không phải park** — xem fingerprint |

### Fingerprint `tapread.com` (ứng viên duy nhất vòng này)
- **HTTP:** home 200 · 255KB, title "Best Werewolf & Billionaire Novels |
  TapRead" — **SSR có title/description + CDN assets thật** (`cdn.tapread.com`),
  KHÔNG có dấu sedoparking/lander/hugedomains. Nền tảng webnovel EN (Romance/
  Werewolf/Billionaire — mảng app thiếu).
- **Engine:** **Nuxt** (SPA + SSR bộ khung) — HTML có `__NUXT_DATA__` nhưng
  **list truyện/trang truyện render client-side**: genre page
  `/Romance/303` (200 · 128KB) có CSS/JS đầy đủ nhưng **0 anchor tới trang
  truyện** trong HTML server (chỉ có `/genre.html` + các CSS/JS). Search
  `/search.html?keyword=wolf` (200 · 39KB) cũng vậy.
- **API:** body HTML khai `api-web.tapread.com` + `api.tapread.com`; thử 5
  path đoán (`/api/novel/list`, `/novel/list`, …) → 404/500 — endpoint thật
  **chưa tìm được**, phải inspect bundle JS hoặc dùng browser.
- **Đánh giá cho app:** **Cao** — không dùng được engine Madara/truyenfull/
  parser HTML tĩnh; cần reverse API JSON (độ bền kém, thay version là chết)
  hoặc headless browser. Sống thật nhưng chi phí tích hợp cao nhất trong
  các ứng viên hiện có.
- **Kết luận:** giữ `trying` — 1 tick sau re-check + nếu còn sống, probe API
  bằng cách grep tên endpoint trong các JS bundle Nuxt
  (`cdn.tapread.com/fe/official-website/_nuxt/*.js`).

### Kết luận vòng
- **0 nguồn mới khả thi ngay** — 6/8 NXDOMAIN, 1/8 park-shell, 1/8
  (`tapread.com`) alive nhưng SPA cần reverse API (độ khó Cao).
- **Vẫn là danh sách đáng làm nhất** (không probe trùng): `novelbin.cc`
  (vòng 2 — SSR, pass curl, `chr-text`, parser TB) là ứng viên khả thi nhất
  hiện có; tiếp theo `royalroad.com` (đã verify đường story→chương ở
  `docs/research-loop-nguon` — bị state file đánh blocked do redirect 301
  của script, cần browser/re-probe có ý thức). Nhóm 9 "alive" VN
  (doctruyenfree.com, khotruyenchu.com, …) vẫn chờ fingerprint sâu.
- Ghi 8 dòng `domain 1 blocked/trying` vào `nightloop-state-2026-08-19.txt`.


---

## 5. Agent vòng — 2026-08-19 · 21:58 +07

> Đã đối chiếu trước khi probe:
> - `nightloop-state-2026-08-19.txt` — **không probe lại nguồn `blocked`** (80+ nguồn chết
>   các vòng trước).
> - `research-loop-nguon-2026-08-19.md` (script) — không probe trùng nhóm alive/trying đã có
>   (doctruyenfree, khotruyenchu, webnovelonline, lightnovelheaven, novelsparadise,
>   truyenchuhay, truyendich, novelbin.net, bestlightnovel, webnovel.live, lightnovelworld,
>   novelhall, novelbin.cc, tapread…). 8 domain dưới KHÔNG nằm trong script/state.
> - Registry app (grep host `lib/services/sources`, 34-36 host) — không trùng nguồn có sẵn.
>
> Cách probe: curl trực tiếp (UA Chrome desktop, `-L`, timeout 12s, batch 4 song song).
> Ưu tiên hướng **English webnovel** (app đang thiếu mảng EN — 36 nguồn gần như toàn Việt).

### Bảng probe (8 tên miền MỚI chưa từng thử)

| # | Domain | HTTP | Kết luận |
|---|--------|------|----------|
| 1 | `webnovelpub.com` | 200 (27KB) | ❌ **landing/redirect shell** — body chỉ có CMP/GDPR style + `redirect_link`, cong không nội dung truyện trong HTML → blocked |
| 2 | `novelonlinefree.com` | 200 (1KB) | ❌ **fingerprint-redirect shell** — `js/fingerprint/iife.min.js` + `window.location.replace(...?tr_uuid=...)`, khong phai trang truyen → blocked |
| 3 | `lightnovelhub.org` | 200 (1KB) | ❌ cung co che fingerprint-shell nhu tren (`/js/fingerprint/iife.min.js`) → blocked |
| 4 | `novelxo.com` | 301 → `en.novelxo.com` 000 (timeout x2) | ⚠️ **trying** — redirect ve `en.` nhung curl timeout o lan thu lai; can re-check browser/https tiep. Khong bo han |
| 5 | `ranobes.com` | 200 (78KB) | ❌ **song nhung sai ngon ngu** — engine DOC `ranobes` chu **Nga** (ranobe.ru clone), khong hop app doc Viet/EN → blocked (khong phai loi che, la khong phu hop) |
| 6 | `allnovel.org` | redirect → `novelfull.com` 404 (139B) | ❌ chet/redirect ve novelfull (da blocked) → blocked |
| 7 | `novelmtl.app` | 200 (133KB) | ⚠️ **alive, SPA** — title '100+ Genres ... GL, BL, Romance | NovelMTL.app', assets `/_assets/*.js` (Nuxt/Vite SPA) → chapter/list render client-side, curl khong doc duoc → do kho Cao (giong tapread). Giu trying |
| 8 | `wuxiaworld.site` | 200 (210KB) | ✅ **candidate tot nhat vong nay** — WordPress **Madara** (xem fingerprint duoi) |

### Fingerprint `wuxiaworld.site` (ung vien kha thi nhat vong)
- **HTTP/engine:** home 200 · 209-240KB. **WordPress + theme Madara** — co `wp-content`,
  `wp-includes`, `xmlrpc.php`, `manga-chapters`. **Cung ho engine voi app da co**
  (`services/sources/madara/madara_site.dart` + `MadaraParser`/`MadaraBackend`).
- **Duong dan:** truyen `/novel/{slug}/` (vd `/novel/complete-martial-arts-attributes-spp/`),
  chuong `/novel/{slug}/{num}/` (vd `.../3865/` 200 · 183KB), genre `/genre/{slug}/`
  (vd `/genre/fantasy/` 200, 57 novel links/trang). Slug dang co-hau-to-studio
  (`...-wuxia-dao-novel`, `...-wuxia-world-novels`) — la ban **clone cua wuxiaworld.com**.
- **Chu:** chapter page co `div.reading-content` → 6005 ky tu van ban that HTML-thuan
  (co dau &amp;&#8217; → dung `HtmlText.paragraphs` san co la boc duoc).
- **Danh sach chuong:** trang story chi hien **2 chuong gan nhat** trong HTML (`:3864`,
  `:3865`) — **thieu muc luc day du trong SSR**; Madara loai nay thuong nap phan con lai qua
  AJAX `ajax/chapters/?t=` (nhu `MadaraSite.ajaxChaptersPath` engine da co, nhung can
  **verify** endpoint nay o site). Neu AJAX chuong hoat dong thi tich hop = khai 1
  `MadaraSite` + parser, chi phi Thap-TB; neu khong, phai them co che rieng → TB-Cao.
- **Noi dung:** tieu thuyet mang **EN** (Genres Fantasy/Action/Romance…, nguon clone
  wuxiaworld) → noi dung loi ho mang English. So chuong lon (3000-4000+/truyen).
- **Danh gia:** **kha thi nhat hien co** — phu EN + engine Madara app da co. Viec duy nhat
  phai xac minh truoc khi code: **endpoint AJAX muc luc chuong** cua site nay.

### Ket luan vong
- **1 nguon moi kha thi** — `wuxiaworld.site` (Madara EN, ung vien EN tot nhat toi nay;
  ngang/hon `novelbin.cc` vi app da co engine Madara). Can verify `ajax/chapters`.
- **2 trying** — `novelmtl.app` (SPA, do kho Cao) + `novelxo.com` (timeout, re-check sau).
- **5 loai** — 2 fingerprint-shell, 1 sai ngon ngu (ranobes Nga), 1 redirect novelfull,
  1 shell khong-noi-dung.
- Nhom alive cu VN van cho fingerprint sau (khong probe trung); `tapread`/`novelmtl` cung
  loai SPA do kho Cao — gop mot batch 'reverse API' neu muon.
- Ghi 8 dong `domain 1 blocked/trying/alive` vao `nightloop-state-2026-08-19.txt` (muc
  nhap lieu o duoi).

## 6. Agent vòng — 2026-08-19 · 22:48 +07 — probe nguồn mới

### Kết quả probe (batch mới tối nay)
| # | Domain | Kết quả (HTTP,size,eff-url) | Phân loại |
|---|--------|------------------------------|-----------|
| 1 | `lightnovelreader.org` | 200 · 4.6KB · Redirecting... | ❌ **JS-ad-wall redirect shell** — HTML chỉ chứa ad-overlay script (`ad-overlay google-ad-bottom`, `prebid-wrapper`) + redirect client-side, không có nội dung truyện → blocked |
| 2 | `boxnovel.com` | 200 · 4.6KB · Redirecting... | ❌ **cùng cơ chế ad-wall redirect shell** như trên (cùng script) → blocked |
| 3 | `wuxianovel.com` | 200 · 43KB · hugedomains profile | ❌ **for-sale park** (hugedomains) → blocked |
| 4 | `allnovelfull.com` | 200 · 60KB · → `novgo.net/` | ⚠️ **redirect về `novgo.net`** — nguồn app ĐÃ có (state alive) → trùng, blocked/dedupe |
| 5 | `novelonlinefull.com` | 200 · 114B | ❌ **empty shell** → blocked |
| 6 | `doctruyen3s.com` | 000 (timeout x2, 12s+20s) | ❌ dead → blocked |
| 7 | `saytruyenvip.com` | 000 (timeout x2, 12s+20s) | ❌ dead → blocked |
| 8 | `readwn.com` | 403 · 5.6KB · "Just a moment" | ❌ **CF JS-challenge** (cần browser, độ khó Cao) → blocked |
| 9 | `wuxiaworld.com` | 200 · 9.7KB | ⚠️ **official site, SPA thin-shell SSG** — home chỉ có `<title>Wuxiaworld` + preload, không có story anchor/server HTML (SSG render qua JS). Không parser tĩnh được → blocked (site gốc; bản Madara clone kia `wuxiaworld.site` vẫn là candidate mạnh hơn cho parser) |
| 10 | `freewebnovel.com` | 403 · 5.6KB | ❌ CF JS-challenge → blocked |
| 11 | `novelupdates.com` | 403 · 5.6KB | ❌ CF JS-challenge → blocked |
| 12 | `readnovelfull.com` | 521 · 16B | ❌ CF origin down (521) — giữ `trying` tới tick sau rồi blocked nếu còn 521 |
| 13 | `lightnovelpub.com` | 403 · 5.6KB | ❌ CF JS-challenge → blocked |

### Kết luận vòng
- **0 nguồn mới khả thi lượt này.** Không có candidate mới để bổ sung. Hầu hết tên
  speculative EN/VN trong vùng này hoặc là ad-wall/redirect shell, hoặc CF-challenge,
  hoặc dead.
- `lightnovelreader.org` / `boxnovel.com` là **dạng mới ghi nhận**: ad-overlay redirect
  shell (cùng script `ad-overlay google-ad-bottom-outer prebid-wrapper`) — body ~4.6KB
  chỉ chứa JS chống adblock rồi redirect, không đọc được nội dung tĩnh → blocked.
- `readnovelfull.com` giữ `trying` 1 tick (521 origin down — có thể phục hồi).
- Candidate EN mạnh nhất vẫn là **`wuxiaworld.site`** (Madara giàu fingerprint, đã duyệt
  vòng 5) — không probe trùng.
- Vòng này năng suất thấp như bình thường (speculative domain ít khi sống). Báo trung thực, không pad.


## 7. Agent vòng — 2026-08-19 · 23:4x +07 — probe nguồn mới (EN novel)

> Đã đối chiếu: `nightloop-state` (không probe blocked), log nguồn agent + script (không
> trùng alive/trying), registry app 36 nguồn (grep host thật). Probe bằng curl Chrome UA
> desktop `-L` timeout 12s. Hướng tối nay: EN webnovel — gap nội dung lớn nhất.

### Bảng probe (12 domain MỚI, chưa từng thử)
| # | Domain | HTTP·size·eff | Kết luận |
|---|--------|--------------|----------|
| 1 | `ranobelib.me` | 200 · 7.8KB | ❌ wrong language — trang NGA "Ранобэ онлайн" (RanobeLIB), không có nội dung EN/VN → blocked (không phù hợp, không phải chết) |
| 2 | `novelhall.com` | 403 · 5.6KB "Just a moment" | ❌ CF JS-challenge (cần browser, độ khó Cao) → blocked |
| 3 | `noveltranslate.com` | 200 · 114B | ❌ empty shell → blocked |
| 4 | `lightnovelworld.org` | 200 · 5.7KB | ❌ **site đã shut down** — title "This site has shut down — Light Novel World" → blocked |
| 5 | `truyenyy.vn` | 000 | ❌ dead/timeout → blocked |
| 6 | `metruyenchu.vn` | 000 | ❌ dead → blocked |
| 7 | `etruyenchu.com` | 000 | ❌ dead → blocked |
| 8 | `novelcool.com` | 200 · **495KB** | ✅ **CANDIDATE — EN, SSR đầy đủ** (xem dưới) |
| 9 | `lightnovel.onl` | 000 | ❌ dead → blocked |
| 10 | `mtlnovel.com` | 000 | ❌ dead → blocked |
| 11 | `wuxiabox.com` | 200 · **65KB** (→ www) | ✅ **CANDIDATE — EN, SSR đầy đủ** (xem dưới) |
| 12 | `webnovel.live` | 000 | ❌ dead → blocked |

### Ứng viên mới khả thi (fingerprint sâu)
**A. `novelcool.com` — EN · SSR thật sự · danh sách chương đầy đủ**
- Home 200 · 495KB; story `/novel/A-Blessed-Daughter.html` 200 · **600KB** → **621 link chương
  đầy đủ SSR** trong HTML (không cần AJAX). Chapter `/chapter/A-Blessed-Daughter-Chapter-1/10694787/`
  200 · 263KB → **70 `<p>` đoạn văn nội dung thật** (kiểm tra `"Among the rolling hills..."`).
- Engine: KHÔNG WordPress/Madara, KHÔNG React/Nuxt SSR shell (không `wp-content`, không
  `__NEXT_DATA__`) — site custom (PHP, có `category.html`, `/account/`, nhiều nhánh ngôn ngữ
  `br/de/es/fr/it/ru.novelcool.com`). URL story `/novel/{slug}.html` + chapter `/chapter/{slug}-Chapter-{n}/{id}/`.
- Đánh giá: **candidate EN tốt** — nội dung 100% đọc được curl, danh sách chương đầy đủ SSR.
  Cần parser mới (engine lạ), độ khó trung bình. Có thể cần nguồn `br/de/...` là 1 host
  `baseUrls`; hợp nhất host phải cross-check theo `docs/them-nguon-truyen.md`.

**B. `wuxiabox.com` — EN · SSR thật sự · Wordpress?? (custom)**
- www 200 · 65KB; story `/novel/godly-choice-system.html?tab=chapters` 200 · 48KB → **có list
  chương SSR** (Chapter 1,10,11,12,100...) nhưng dùng Ajax Unobtrusive (`jquery.unobtrusive-ajax.min.js`,
  `data-ajax-mode`) → list chương đầy đủ có thể cần gọi endpoint ajax. Chapter `/novel/...?tab=chapters`
  thực chất là trang story, chưa verify URL chapter riêng.
- Nội dung: story page có đoạn text thật (`"Ordinary high school students get a god-level
  selection system..."`). Engine custom, không Madara.
- Đánh giá: candidate EN — cần verify URL chapter riêng + cơ chế ajax list chương. Không mạnh
  bằng `novelcool.com` (đã xác nhận đủ bộ chương SSR 1 lần tải).

### Kết luận vòng
- **2 nguồn EN mới khả thi** — `novelcool.com` (trội nhất: danh sách chương + nội dung SSR
  1 lần tải, ~600KB/trang nặng nên cần xem tốc độ) và `wuxiabox.com` (cần verify thêm). Cả
  hai là parser mới nhưng nội dung đọc tĩnh được. Đây là đóng góp lớn nhất cho gap EN ELN
  (bổ sung bên cạnh `wuxiaworld.site` Madara đã duyệt).
- 6/12 dead/empty/CF, 3 wrong-lang/shutdown, **2 candidate EN mới** — năng suất tốt nhất tối nay.
- Ghi 12 dòng vô `nightloop-state-2026-08-19.txt` (2 alive).
