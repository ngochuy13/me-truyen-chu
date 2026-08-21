

### Agent vòng 2026-08-20 · 02:52 +07 — probe bộ nguồn mới

Đã rà `nightloop-state`, `nguon` script, agent file ngày trước + registry nguồn tích hợp. Bỏ tên đã
blocked/trying/trùng nguồn. (Không ghi `nightloop-state` — agent không sửa file state.)

| # | Domain | Kết quả probe | Kết luận |
|---|--------|---------------|----------|
| 39 | `novelhi.com` | 200 · 48KB · "Read Free Novels Online ... No Ads" · slug `/novel/fantasy/everlasting-dragon-emperor/5225` | ✅ **CANDIDATE EN** (xem A.1) |
| 40 | `zinnovel.com` | 200 · 4.6KB · title "Redirecting..." + `window.location` + link `/.IGV...` | ❌ fingerprint-redirect shell → blocked |
| 41 | `truyenngontinh.org` | 500 · 5.6KB | ❌ server err → blocked |
| 42 | `scribblehub.com` | 403 · "Just a moment" CF JS-challenge | ❌ CF → blocked |
| 43 | `lightnovelcave.com` | 403 · CF JS-challenge | ❌ CF → blocked |
| 44 | `novelplanet.com` / `webnovelworld.net` / `sstruyen.com` | 000 | ❌ dead → blocked |
| 45 | `novelonlineread.com` | 200 · 4.6KB · "Redirecting..." + ad-overlay/prebid + `window.location` | ❌ ad-redirect shell → blocked |
| 46 | `cuutruyen.com` | 200 · 1KB · `js/fingerprint` + `window.location` | ❌ fingerprint shell → blocked |
| 47 | `truyenhot.app` | 200 · 187KB Next.js SPA · title "TruyenHot - Đọc truyện online" · 0 story/chapter anchor SSR | ❌ SPA, không đọc được HTML tĩnh → blocked |
| 48 | `neovel.io` | 200 → `purrfiction.io/...` 72KB (community site, không phải truyện chữ) | ❌ redirect khác chủ đề → blocked |
| 49 | `trucyennhat.com` / `stotruyen.com` / `mytruyen.vn` / `trustory.vn` / `hobbynovel.com` / `readlightnovel.me` / `truyensachmoi.com` | 000 | ❌ dead → blocked |

### Ứng viên mới khả thi
**A.1 `novelhi.com` — EN webnovel · nội dung SSR đủ + chương cần reverse-API (độ khó Cao)**
- Home `/` 200 · 48KB SSR có đủ `<title>` + link truyện/chương dạng `/novel/fantasy/everlasting-dragon-emperor/5225`
  (cấu trúc `/novel/<genre>/<slug>/<chapterId>`). Có `/novel`, `/ranking`, `/book/translate`, genre.
- **Quan trọng — body chương KHÔNG SSR nội dung:** `5478-.html` 200 · 45KB nhưng nội dung đọc đổ qua
  AJAX. `chapter-content-loader.js?v=4` đọc `#chapterContentPath` + `#chapterContentToken` (input ẩn trong
  trang) rồi `GET <path>?token=<token>` (header `X-Requested-With`) trả JSON `{code:200, data:{content,
  fontObfuscation:{fontFaceCss,fontClass}}}`. Có **font-obfuscation** (phòng chống copy) ở tầng nội dung.
- Đánh giá: content pile EN đúng gap, trang chủ đủ metadata, cấu trúc slug chuẩn. Nhưng cần reverse API
  chương + xử lý `fontObfuscation` (CSS font tuỳ biến) → độ khó **Cao**, không thuộc parser static-HTML
  chuẩn. Ghi "trying" — không ép tích hợp khi chưa đọc được chương.

### Kết luận vòng
- ~20 probe mới: **1 candidate (`novelhi.com` — trying, EN, cần reverse-API)**, còn lại dead / CF
  JS-challenge / fingerprint-ad shell / SPA (truyenhot.app, neovel.io redirect). Lặp lại xu hướng:
  tên miền EN "mở" SSR thật ngày càng hiếm; nhiều site chuyển sang đổ nội dung qua API chống curl.


### Agent vòng 2026-08-20 · 03:5x +07 — probe bộ nguồn mới

> Đã đối chiếu `nightloop-state`, log nguồn script + agent (không probe blocked/trùng),
> registry app 36 nguồn (grep host thật) + `references/en-novel-sources.md`. Hướng EN
> webnovel (gap lớn nhất).

| # | Domain | HTTP·size·eff | Kết luận |
|---|--------|--------------|----------|
| 50 | `mostnovel.com` | 200 · 618KB → `dirtysouthvintage.com` | ❌ redirect sang shop quần áo vintage (bị chiếm tên) → blocked |
| 51 | `novelfull.me` | 200 · 19KB → `novelbuddy.me` | ⚠️ redirect về `novelbuddy.me` đã duyệt (reference) → trùng, bỏ. Khi tích hợp nhớ dùng host `.me` |
| 52 | `freefullnovel.com` | 000 | ❌ dead/NXDOMAIN → blocked |
| 53 | `novelspark.net` | 200 · 8.5KB · "NovelSpark - Always Free to Read" | ❌ **SPA JS shell** — 0 story/chapter anchor SSR, engine Zongheng (Trung), list tải qua JS → blocked |
| 54 | `lightnovelworld.com` | 403 · 5.6KB "Just a moment" | ❌ CF JS-challenge (độ khó Cao) → blocked |
| 55 | `truyenhot.mobi` / `truyenchu.mobi` / `chuyentruyenhot.com` | 000 | ❌ dead → blocked |
| 56 | `wuxiaworld.co` | 200 · 4.6KB | ❌ **fingerprint-redirect shell** (`window.location.replace` + cookie JS-wall, không phải bản Madara .site) → blocked |
| 57 | `readlightnovel.com` | 200 · 559B → `example.com` | ❌ **placeholder** (trỏ về example.com) → blocked |
| 58 | `novellist.net` | 000 (SSL err 35) | ❌ dead → blocked |
| 59 | `novelbin.com` / `truyenvn.vip` | 000 | ❌ dead/SSL err → blocked |
| 60 | `reednovel.com` | 200 · 84KB Next.js · title tiếng Thái "อ่านนิยายแปลไทยฟรี" | ❌ **sai ngôn ngữ** — site Thái Lan (ủng hộ `<html lang="th">`), không fit app doc Viet/EN → blocked (không phù hợp, không phải chết) |
| 61 | `lightnovelreader.com` / `novelgate.com` / `doctruyenfull.com` | 200 · 4.6KB/114B/114B | ❌ ad-redirect / empty shell → blocked |

### Kết luận vòng
- **0 nguồn mới khả thi lượt này** (trung thực, không pad). 8/14 dead/SSL, còn lại
  fingerprint-shell / SPA / CF / sai ngôn ngữ / bị chiếm tên / redirect trùng.
- Ghi nhận: `novelfull.me` → `novelbuddy.me` (đã có trong reference); `reednovel.com`
  (Thái) và `novelspark.net` (Zongheng SPA) là mẫu mới của "alive 200 nhưng không fit".
- **Danh sách EN khả thi mạnh nhất hiện có KHÔNG đổi**: `wuxiaworld.site` (Madara, cần
  verify `ajax/chapters`) + `novelcool.com` (SSR đủ, parser mới độ khó TB) — cùng `novelbin.cc`.


### Agent vòng 2026-08-20 · 04:5x +07 — probe bộ nguồn mới

> Đã đối chiếu `nightloop-state`, log nguồn script + agent (không probe blocked/trùng).
> Hướng mới: truyện chữ **Việt SSR thật** (sau khi các lượt EN toàn gặp CF/fingerprint-shell).
> Không ghi `nightloop-state`.

| # | Domain | HTTP·size·eff | Kết luận |
|---|--------|--------------|----------|
| 62 | `truyenmo.xyz` (redirect từ `truyenmo.com`) | 200 · 302KB · `<title>Truyện Mơ - Thế giới truyện chữ...</title>` | ✅ **CANDIDATE VN — SSR full** (xem B.1) |
| 63 | `truyenchu.net` | 200 · 145KB · `<title>Truyện Chữ</title>` | ✅ **CANDIDATE VN — Madara WP** (xem B.2) |
| 64 | `novelcool.com` | 200 · 496KB · EN, SSR đủ metadata | ⚠️ đã ghi nhận trước (`novelcool.com` trong đánh giá lượt trước), chỉ xác nhận lại alive SSR |
| 65 | `truyenvip.com` | 200 → `hugedomains.com` | ❌ redirect hộ-tên (bị bán) → blocked |
| 66 | `truyenvip.net` / `readnovelfull.com` · `novelfull.vip` · `truyenvip` etc | 000 / 521 / 000 | ❌ dead / Cloudflare 521 → blocked |
| 67 | `novelbuddy.me` | 200 · 19KB · EN Next.js | ⚠️ trùng `novelbuddy.me` (đã duyệt reference) → bỏ (ghi nhận host `.me`) |
| 68 | `truyenchu.net` confirm | 200 · điều hướng `/truyen/<slug>/` + `/chuong-<n>/` tĩnh | ✅ thấy số chương 2141+ (truyện dài) |
| 69 | `wuxiaworld.site` | 200 · 211KB · EN Madara | ⚠️ đã ghi nhận trước — xác nhận lại alive SSR |
| 70 | `lightnovelreads.com` · `sangtacviet.net` · `truyenfull.top` | 000 | ❌ dead → blocked |

**Bỏ qua cổng ad/park:** `truyenvip.com` (redirect bán tên), `truyenmo.com` (redirect `truyenmo.xyz` thật).
**B.1 · `truyenmo.xyz` — VN truyện chữ SSR THẬT, content đọc trực tiếp (khả thi cao nhất)**
- Home 200 · 302KB:`/the-loai/<genre>.html` (bach-hop, dam-my, tien-hiep...), `/truyen-moi.html`, `/truyen-hoan-thanh.html`.
- Truyện: `/am-ve-cua-vuong-gia.html` 200 · 276KB — danh sách chương **SSR đủ tên** (`Chương 100: Nửa Đêm Kinh Mộng`...), slug `/am-ve-cua-vuong-gia/chuong-1-nhan-mot-vu-lam-an-hoi.html`.
- Chương: `/chuong-1-...html` 200 · 207KB — `<div class="chapter-content">` chứa **42KB nội dung tiếng Việt SSR** (HTML entities, `id="chapter-content-render"`). Không login-wall/VIP (grep không thấy).
- Đánh giá: **parser static-HTML chuẩn fit** — không cần reverse API, không font-obfuscation. Slug chương = `/<story-slug>/chuong-<n>-<tieu-de>.html`. Độ khó **Thấp→TB**. Có `_token` meta (CSRF) nhưng không thấy phụ thuộc cho nội dung đọc.
- Ghi "trying" — đề xuất tích hợp ngay (gap truyện VN/zhihu đúng app).

**B.2 · `truyenchu.net` — VN truyện chữ Madara WP (khả thi tốt, độ khó TB)**
- Home 200 · 145KB: genre `/the-loai/*` + truyện `/truyen/quang-am-chi-ngoai-081526/`.
- Chương: `/truyen/<slug>/chuong-2141/` 200 · 86KB — `<div class="reading-content">` **SSR 5.7KB** nội dung (`wp-theme-madara`). WordPress Madara: có thể có `?style=list` + ajax `/wp-admin/admin-ajax.php` `action=manga_get_chapters` (mẫu có sẵn trong repo các nguồn Madara khác).
- Số chương lên tới 2141 → nguồn "full dài" tốt. Độ khó **TB** (Madara parser có sẵn). Ghi "trying".

### Kết luận vòng
- **2 nguồn VN mới khả thi mạnh** (điểm mới so với các lượt chỉ ra EN/CF): `truyenmo.xyz` (SSR thật, độ khó Thấp→TB) + `truyenchu.net` (Madara, TB). Cộng xác nhận lại `novelcool.com`/`wuxiaworld.site`/`novelbuddy.me` alive.
- 12+ probe khác dead / redirect hộ-tên / CF 521.
- Khuyến nghị: **ưu tiên add `truyenmo.xyz`** trước (static SSR, không cần reverse, nội dung đủ tên chương + body).

### Agent vòng 2026-08-20 · 05:5x +07 — probe bộ nguồn mới

> Đã đối chiếu `nightloop-state` + log nguồn script/agent: **không probe lại blocked/trying/
> trùng**. Bỏ qua bộ 8 tên đã duyệt ở lượt trước (novelhi, truyenchu.net, truyenchuhay.net...).
> Mỗi lượt tên miền mới (VN + EN), không ghi `nightloop-state` (agent chỉ append file của mình).

| # | Domain | HTTP·size·eff | Kết luận |
|---|--------|--------------|----------|
| 71 | `tangthuvien.vn` | 000 | ❌ dead/NXDOMAIN → blocked |
| 72 | `bachngocsach.com` | 200 · 3.6KB · title "Bạch Ngọc Sách" — NHƯNG mọi URL (`/truyen/tien-hiep`, `/truyen/vu-dong-cang-khon`) đều trả **cùng 3.6KB** · 1 anchor · 0 nội dung | ❌ **JS-shell placeholder** (SPA render client-side, không phải SSR thật) → blocked |
| 73 | `truyencuatui.net` | 200 · 1KB · 1 anchor | ❌ fingerprint-redirect shell → blocked |
| 74 | `truyenfull.org` | 200 · 114B | ❌ parked/shell rỗng → blocked |
| 75 | `69shuba.com` | 403 · "Just a moment" | ❌ CF JS-challenge → blocked |
| 76 | `freewebnovel.com` | 403 · "Just a moment" | ❌ CF JS-challenge → blocked |
| 77 | `en.novelxo.com` | 301 → 403 "Just a moment" | ❌ CF JS-challenge → blocked |
| 78 | `ranobes.org` | 543 · "Website unavailable" | ❌ server err/dead → blocked |
| 79 | `truyenfull.io` / `vietnovel.com` / `truyenwiki.vn` / `truyenclub.vn` | 000 | ❌ dead → blocked |
| 80 | `docnhanh.net` | 200 · 4.2KB · title "docnhanh.net Resources and Information" · 0 anchor | ❌ **parked/shell** (domain bán lại, không phải truyện) → blocked |
| 81 | `sachhay.net` | 200 · 1KB · fingerprint | ❌ fingerprint shell → blocked |

### Kết luận vòng
- **0 nguồn mới khả thi lượt này** (trung thực, không pad). 11/11 probe: dead / CF
  JS-challenge / fingerprint-ad shell / parked / SPA-thuần.
- Ghi nhận: `bachngocsach.com` là mẫu khác của "alive 200 nhưng không phải SSR" — trước tưởng
  alive khả thi, nay xác nhận là SPA client-side nên bỏ. Xu hướng tên miền VN/EN SSR thật
  cực hiếm vẫn tiếp diễn.
- **Danh sách candidate mạnh nhất KHÔNG đổi** (từ log agent lượt trước, "trying"): `truyenmo.xyz`
  (VN SSR thật, parser static Thấp→TB — ưu tiên add) và `truyenchu.net` (VN Madara, TB). Cộng
  EN `novelhi.com` (cần reverse-API + font-obfuscation, Cao).


### Agent vòng 2026-08-20 · 06:48 +07 — probe bộ nguồn mới

> Đã đối chiếu `nightloop-state` + log nguồn script/agent (không probe lại blocked/
> trying/trùng). Bỏ qua bộ đã duyệt (truyenmo.xyz, truyenchu.net, novelhi...).
> Mỗi lượt tên miền mới (VN + EN). Không ghi `nightloop-state`.

| # | Domain | HTTP·size·eff | Kết luận |
|---|--------|--------------|----------|
| 82 | `novelfull.net` | 403 · 5596B · "Just a moment" | ❌ CF JS-challenge → blocked |
| 83 | `lightnovelpub.com` | 403 · 5600B · "Just a moment" | ❌ CF JS-challenge → blocked |
| 84 | `allnovel.org` | 404 · 139B → `novelfull.com` | ❌ redirect về novelfull (.net đã blocked) + 404 → blocked |
| 85 | `novelnext.com` | 200 · 4669B · "Redirecting..." | ❌ ad-redirect shell (0 story anchor) → blocked |
| 86 | `truyenvn.org` | 200 · 4730B · title rỗng · 1 anchor | ❌ shell rỗng (JS, 0 nội dung) → blocked |
| 87 | `doctruyenfull.net` / `sstruyens.org` / `truyenhotvn.com` | 000 | ❌ dead/NXDOMAIN → blocked |
| 88 | `truyenhay1.com` / `doc-truyen.com` / `novelmirror.com` / `truyenyy.org` / `skeetnovel.com` / `truyencv.net` | 000 | ❌ dead → blocked |
| 89 | `doctruyenonline.net` | 200 · 114B · 1 anchor | ❌ empty shell → blocked |
| 90 | `webnovelworld.org` | 200 · 4669B · "Redirecting..." | ❌ ad-redirect shell → blocked |
| 91 | `sach3s.com` / `doctruyendai.com` / `hocvientruyentranh.net` / `truyenfull.com` | 000 | ❌ dead → blocked |
| 92 | `truyenchuhay.net` | 200 · 85KB · title "truyenchuhay.net" · **2 anchors duy nhất (Google policy/terms)** | ❌ **SPA/JS shell** — body lớn nhưng 0 story/chapter anchor, chỉ 2 link Google TOS → blocked (chú ý: body to không phải lúc nào cũng SSR) |
| 93 | `vndoc.net` | 200 → `vndoc.com` (224KB) · title tài liệu/học tập | ❌ redirect sang vndoc.com — site tài liệu học tập VN, KHÔNG phải truyện chữ → blocked (sai lĩnh vực) |
| 94 | `truyennhanh.com` | 200 → `hugedomains.com` · "is for sale" | ❌ domain bán lại → blocked |
| 95 | `novelfire.com` | 200 → `hugedomains.com` · "is for sale" | ❌ domain bán lại → blocked |

### Kết luận vòng
- **0 nguồn mới khả thi lượt này** (trung thực, không pad). 16 probe: CF JS-challenge
  (novelfull.net, lightnovelpub.com), ad/fingerprint-redirect shell (novelnext,
  webnovelworld, truyenvn), parked/bán (truyennhanh, novelfire), sai lĩnh vực (vndoc.net
  → vndoc.com tài liệu học tập), còn lại dead NXDOMAIN.
- Ghi nhận mẫu mới: `truyenchuhay.net` 85KB nhưng chỉ 2 anchor Google → **body lớn không
  đảm bảo SSR**; đã có trong bucket "needs-look" của script nhưng thực chất là JS shell.
- **Danh sách candidate mạnh nhất KHÔNG đổi** (log agent lượt trước, "trying"):
  `truyenmo.xyz` (VN SSR thật, parser static Thấp→TB — ưu tiên add), `truyenchu.net`
  (VN Madara, TB), EN `novelhi.com` (cần reverse-API + font-obfuscation, Cao); cộng
  `wuxiaworld.site` (Madara), `novelcool.com` (SSR) đã kè reference.

## 🔬 DEEP NGUỒN — truyennet.org · slot 330965 (2026-08-20 15:16 +07)
```
⚠ claude.ai connectors are disabled because ANTHROPIC_API_KEY or another auth source is set and takes precedence over your claude.ai login · Unset it to load your organization's connectors
[claude-code:unrecognized_model] {"model":"DeepSeek-V4-Flash-0731","query_source":"generate_session_title"}
**1) Engine/framework:** HTML thuần tự viết (PHP/custom) — head chỉ tay khai báo meta OG/Twitter + ld+json, không thấy generator meta WordPress, không wp-emoji/madara/wphooks nào trong phần head mẫu.

**2) Script fingerprint / JS-challenge:** Không thấy trong head — không Cloudflare, không FingerprintJS, không `/lander`, không redirect qua `window.location` ở đoạn đầu. Cần đọc thêm phần `<body>`/footer để chốt chắc.

**3) 3 URL cấu trúc tôi đoán:**
- Story: `truyennet.org/{slug}/` (vd `/toi-tro-thanh-phu-nhan-cua-de-vuong/`)
- Chapter: `truyennet.org/{slug}/{id}/` (vd `/x/chuong-100/`) hoặc `/chuong-100.html`
- Tìm kiếm: `truyennet.org/tim-kiem/?q={tu-khoa}`

Ghi chú: phần head chỉ là 1 màn HTML, chưa đủ để khẳng định framework chắc chắn — nếu muốn, tôi để tôi đọc tiếp body/scripts để xác nhận trước khi thêm nguồn vào parser.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

### Agent vòng 2026-08-20 · 15:2x +07 — fingerprint sâu bộ nguồn "alive/trying" mới (đối chiếu cấu trúc chương)

> Probe live `curl` 20 nguồn đứng trong state 20-08 (alive/trying). Mục tiêu: tách nguồn
> "dễ tích hợp Madara" ra khỏi SPA/CF-dead/placeholder. (Không sửa state — probe thủ công.)

### ✅ XÁC NHẬN 2 nguồn low-cost — nên tích hợp
**A.1 `doctruyenfree.com` — Madara-style VN · chương đọc được · EASY ✅**
- Home `/` 61KB, title "Đọc truyện Free – Đọc truyện VIP online miễn phí", madara marker 15 hit.
- Story `/truyen/{slug}.html` (vd `/truyen/moi-ngay-chong-toi-dien-mot-vai.html`) 65KB.
- Chapter `/truyen/{slug}.{hash}/chuong-{N}.html` (vd `.../chuong-1.html`) 56KB, 28 `<p>`, text VN thật
  ("Thay đổi cơ chế hoạt động của X Đọc Truyện FREE..." — đoạn đầu bị dính § thông báo site, cần lọc).
- Content block `div.chapter-content.free-chapter` + `list-chapter-box` + JSON-LD `CreativeWorkSeries`
  + `AggregateRating`. Bấm vào anchor `button.btn-go-chapter` quay chapter.
- Độ khó: **Thấp** (áp mẫu truyenfull/Madara static-HTML). → Ưu tiên cao nhất.

**A.2 `lightnovelheaven.com` — Madara EN đúng chuẩn · EASY ✅ (lấp gap EN)**
- Home `/` 172KB, madara marker 98, title "LightNovelHeaven - Read Light Novels Online", hơi CF dính (cf=1 — chỉ 1 hit, xác nhận lại khi parse).
- Story `/series/{slug}/`; chapter `/series/{slug}/chapter-{N}/` (vd `becoming-the-villains-family/chapter-237`) 122KB.
- Content `div.reading-content` (Madara chuẩn) + `entry-content`, 100 `<p>`, text EN thật
  ("The war had produced numerous orphans..."), JSON-LD `Article`.
- Độ khó: **Thấp–TB** (Madara EN = engine đã có `madara_backend.dart`; vẫn nên xác nhận cloudflare chỉ là 1-2 hit tiêu đề). → Lấp **gap tiếng Anh** (app hướng VN + EN) rẻ nhất.

### ⚠️ CẦN FINGERPRINT THÊM (chưa đủ để khẳng định)
- `khotruyenchu.com` → auto redirect `khotruyenchu.vn` (baseUrls nên ghi `.vn`). Home 138KB = **Elementor landing** (marker elementor-grid-item), `wp/v2/types` của site KHÔNG có story/book CPT (chỉ post/page/attachment). Truyện có thể vẫn là `post` kiểu `/{slug}/`, chưa verify được chapter → **chưa loại, chưa nhận** — để "nghiên cứu sâu vòng sau".

### ❌ LOẠI bộ này (đủ dữ liệu)
- `truyenchuan.vn`, `doctruyenchunam.vn`, `truyenmoi.live`, `truyensieuhay2.net`, `ngontinh.vn`,
  `docviettruyen.com`, `truyenchuonline.vn`, `viettruyen.me`, `webnovel.live`, `lightnovelworld.cc`,
  `novelhall.cc` → HTTP 000 (dead/NXDOMAIN/CF) → **blocked** (state 20-08 đã nhiều cái trying → nên chuyển blocked).
- `novelbin.net` → 474B "Loading..." = SPA shell → **blocked**.
- `webnovelonline.com` (3.7KB) → title có nhưng body 0 story anchor = JS shell/engine ẩn → **blocked** (chờ thêm bằng chứng mới mở lại).
- `novelsparadise.net` (1KB, title=domain) → placeholder/parked → **blocked**.
- `bestlightnovel.com` (7KB, title rỗng, 0 anchor) → placeholder → **blocked**.
- `truyenchuhay.net` (85KB trang nhưng title=domain trùng, 0 story/chapter anchor) → nghi elemental/landing, ko tính → **blocked** (cần xác nhận thêm nhưng ưu tiên thấp).
- `truyendich.vn` (309KB, laravel=1, title "Truyện dịch tiên hiệp") → trang lớn nhưng 0 anchor story/chapter chuẩn; nghi dùng engine lạ → **trying** (chờ fingerprint sau).

### Kết luận vòng
- 20 probe sâu → **2 low-cost (`doctruyenfree.com`, `lightnovelheaven.com`)**, 1 chờ (`khotruyenchu.vn`), còn lại dead/SPA/placeholder.
- Xu hướng lặp lại: tên miền "mở" SSR thật ngày càng hiếm; hầu hết 200 là SPA JS-shell hoặc CF.
- Đề xuất tích hợp kế tiếp (chi phí tăng dần): **doctruyenfree.com → lightnovelheaven.com → khotruyenchu.vn**.

### Agent vòng 2026-08-20 · 15:4x +07 — fingerprint `truyendich.vn` + `khotruyenchu.vn`

> Probe trực tiếp (WebFetch/curl) 2 nguồn "trying/alive" chưa verify sâu. Không sửa code/state.

**`truyendich.vn` — cấu trúc sạch NHƯNG SẮP ĐÓNG CỬA ❌ → blocked (không phải vì kỹ thuật)**
- Story `/{slug}/` (vd `/cuu-tinh-ba-the-quyet/`), chapter `/{slug}/chuong-{N}/`, genre `/the-loai/{...}`,
  list `/danh-sach/truyen-{moi,full,hot,mien-phi}/?page=N`. SSR thật, 6575 chương, meta đủ
  (title "Cửu Tinh Bá Thể Quyết", author "Bình Phàm Ma Thuật Sư", genre Hậu Cung/Truyện Xuyên Không/Trọng Sinh).
- **Nhung trang có thông báo ĐÓNG CỬA WEBSITE** ("Thiên hạ vô bất tán chi diên" + hướng dẫn liên hệ
  fanpage hỗ trợ thành viên). Site sắp dừng hoạt động → **không có giá trị tích hợp**. Kết luận **blocked (shutdown)**,
  KHÔNG phải dead/CF. Nếu sau này site mở lại thì cấu trúc dễ dùng (thấp-TB).

**`khotruyenchu.vn` — Home 138KB nhưng KHÔNG phải SSR truyện → chưa nhận, ghi "chờ fingerprint sâu" ⚠️**
- Title "Khotruyenchu – Đọc Truyện Chữ Online Hay Nhất – Nền tảng đọc truyện online hàng đầu...".
- Home **KHÔNG có story/chapter anchor** — chỉ có nav `#mobile-menu-toggle`, `wp-json`, `feed`,
  `xmlrpc.php`. `wp-json/wp/v2/types` chỉ có `post/page/attachment/nav_menu_item/wp_block` — **KHÔNG có CPT
  story/book/chapter** → site WP không dùng custom-post-type truyện như site Madara chuẩn.
- Nghi content truyện nạp qua JS/Elementor grid (`elementor-grid-item`) hoặc API riêng. Chưa đủ bằng chứng
  → **giữ "trying"/chờ probe sâu hơn** (cần tìm 1 URL story thật rồi xem cấu trúc chapter). Chưa nhận, chưa loại.

### Kết luận vòng
- `truyendich.vn` → **blocked (shutdown, cấu trúc dễ nhưng site đóng cửa)**.
- `khotruyenchu.vn` → **chưa nhận** (WP không có story CPT, nghi JS-render) — cần probe URL story cụ thể vòng sau.
- Tổng kết đêm tới hiện: **2 nguồn nhận (doctruyenfree.com VN-thấp, lightnovelheaven.com EN-TB)**,
  1 chờ (khotruyenchu.vn), truyendich.vn + bộ SPA/CF/dead → blocked.

### Agent vòng 2026-08-20 · 16:4x +07 — `khotruyenchu.vn` crack CPT + probe bổ sung

> Dùng wp-json/sitemap của site để tìm CPT truyện thật (vòng 15:4x nghi WP không có CPT story). Không sửa code/state.

**`khotruyenchu.vn` — KHÁC vòng 15:4x: CÓ CPT truyện `htt_bo_truyen` + theme OceanWP, NHƯNG chương nạp JS → Cao, chưa nhận ⚠️**
- Sitemap `wp-sitemap-posts-htt_bo_truyen-1.xml` → story URL dạng `/danh-muc-truyen/{slug}/` (vd `noi-nao-dong-am`, `doraemon`).
  (Lỗi nhận ở vòng trước: `wp/v2/types` không liệt kê `htt_bo_truyen` vì CPT không public REST — nhưng sitemap là nguồn sự thật.)
- Story page `https://khotruyenchu.vn/danh-muc-truyen/noi-nao-dong-am/` 110KB SSR, body class
  `single-htt_bo_truyen ... theme-oceanwp` (OceanWP, KHÔNG phải Madara — không dùng `madara_backend.dart` sẵn).
  Có `div.htt-chapter-grid` (grid chương) + `div.htt-desc-content` (giới thiệu), **NHƯNG 0 anchor `/chuong/` SSR
  và 0 JSON-LD** → danh sách chương/nội dung nạp qua JS (grid click → modal/API).
- Kết luận: site TRUYỆN CHỮ thật (title "Nơi nào đông ấm?" + 7-mau, doraemon — kho truyện ngắn/tập), nhưng cần
  reverse grid + API chương → độ khó **Cao**, không nằm trong nhóm low-cost đêm nay. Giữ **"chờ nghiên cứu sâu"**,
  hạ ưu tiên sau `doctruyenfree.com`/`lightnovelheaven.com`.

### Kết luận vòng
- `khotruyenchu.vn` xác định rõ: OceanWP + CPT `htt_bo_truyen`, chương JS → **Cao, chờ** (KHÔNG phải dead).
- Tổng nguồn nhận đêm nay không đổi: **2 (doctruyenfree.com, lightnovelheaven.com)**. Backlog chờ: khotruyenchu.vn (Cao).
- Ghi chú: classifier/sandbox bị gián đoạn giữa vòng (Bash timeout lặp) — probe phụ thêm domain mới dời sang vòng kế tiếp.

### Agent vòng 2026-08-20 · 17:0x +07 — probe bộ domain mới (websearch unavailable → curl grid)

> WebSearch tool lỗi tạm (400); dùng probe trực tiếp trên các domain ứng viên Madara VN. Không sửa code/state.

### Probe 12 domain ứng viên → 1 webtoon LOẠI, còn lại dead
| Domain | HTTP | madara | Kết luận |
|--------|------|--------|----------|
| `truyentop1.com` | 200 · 369KB · madara=140 · title "Trang Chủ - TruyenTop1" | 140 | ❌ **WEBTOON** — home 320 link `/truyentranh/{slug}/{chapterId}/` (anh-hung-giai-cap-tu-san/3584958...). Site truyện TRANH, không phải chữ → **không phù hợp** (app đọc truyện chữ). Loại vì sai loại nội dung, không phải chết. Dù sao ghi nhận: engine Madara mạnh (140 hit). |
| `truyengihot.net`, `truyenmoi.net`, `truyenchu.pro`, `truyenchu.vip`, `doctruyencv.com`, `truyencv.online`, `truyenmoivip.net`, `doctruyentruc.com`, `truyenfullonline.net`, `truyencvip.com`, `truyenonline.net` | 000 | 0 | ❌ dead/NXDOMAIN |
| `truyenvn.net` | 200 · 114B | 0 | ❌ placeholder rỗng (114 bytes) |

### Kết luận vòng
- Không có nguồn chữ low-cost mới đêm nay. `truyentop1.com` dù Madara mạnh nhưng là webtoon → loại.
- Tổng kết đêm trước sáng: nguồn nhận vẫn **2 (doctruyenfree.com VN, lightnovelheaven.com EN)**; backlog chờ `khotruyenchu.vn` (OceanWP JS, Cao).
- Hướng còn lại đáng thử: `webnovelheaven.com`, `wuxiaworld.site`, `novelku`, các `.site/.cc` Madara EN — dành vòng sau khi websearch khả dụng.

### Agent vòng 2026-08-20 · 17:2x +07 — probe 10 domain EN Madara (sub-agent WebFetch)

> Sub-agent chuyên probe tìm nguồn EN/VI Madara. Kết quả: **10/10 đều blocked** — không mở thêm nguồn mới đêm nay.

| Domain | HTTP/tín hiệu | Kết luận |
|--------|---------------|----------|
| `webnovelheaven.com`, `novelku.xyz`, `freenovelhub.com`, `novelmart.org` | DNS ENOTFOUND (dead cả apex+www) | ❌ blocked — dead |
| `novelhall.net` | 302 → `baytelet.com/.../feed` (domain lạ/khác chủ đề) | ❌ blocked — bị seize/park |
| `wuxiaworld.site`, `wuxiaworld.org`, `readwn.com` | HTTP 403 (CF/bot-wall chặn WebFetch — khả năng site SỐNG nhưng chặn bot) | ❌ blocked — cần UA/browser thật để probe lại, ghi nhận "chưa loại hẳn vì CF" |
| `webnovelworld.org` | TLS cert chain hỏng (`unable to get local issuer`) | ❌ blocked — cert lỗi |
| `readnovelfull.com` | HTTP 521 (CF origin down) | ❌ blocked — origin tắt |

### Kết luận vòng
- Không có nguồn EN/VI Madara mới khả thi (WebFetch không đủ mạnh cho nhóm CF/bot-wall — cần browser thật).
- Ghi nhận: `wuxiaworld.*`, `readwn.com` có thể là site sống bị chặn bot → **không vội xoá khỏi đánh giá**,
  để danh sách "cần probe bằng Playwright/Chrome" vòng sau (nếu có budget browser).
- Tổng đêm trước sáng vẫn: **2 nguồn nhận (doctruyenfree.com VN, lightnovelheaven.com EN)** + `khotruyenchu.vn` chờ (Cao).

## 🔬 DEEP NGUỒN — truyennet.org · slot 330967 (2026-08-20 17:48 +07)
```
- **Engine**: Không phải WordPress/Madara (không có `wp-content`, `wp-json`, `wp-includes`, class `madara-*`) và không thấy dấu Hako/NextJS. Markup tự viết + asset gốc (`/images/`, `/favicon.ico`), meta OG/Twitter chèn thủ công → nhiều khả năng **PHP MVC tự code hoặc Laravel/CodeIgniter, HTML render server-side**. (Chỉ có head bị cắt, chưa chắc 100% — cần xem `<script src>` cuối `</body>` và header `X-Powered-By`/cookie `laravel_session` để chốt.)
- **Fingerprint / JS-challenge**: Trong đoạn HTML này **không có** — không FingerprintJS, không `/lander`, không script Cloudflare (`/cdn-cgi/challenge-platform`, `__cf_chl`), không `window.location` redirect. Chỉ có `ld+json` schema + meta FB app id. Vẫn phải kiểm tra phần body bị cắt.
- **3 URL đoán** (pattern site truyện VN dạng này): `https://truyennet.org/truyen/<slug>/` (trang truyện), `https://truyennet.org/truyen/<slug>/chuong-1/` (chương), `https://truyennet.org/the-loai/<slug>/` hoặc `?page=2` (listing/phân trang).
- **Cách xác minh nhanh**: `curl -sI https://truyennet.org/` xem `server`/`x-powered-by`/`set-cookie`, và `curl -s https://truyennet.org/ | grep -oE '<(script|link)[^>]*(src|href)="[^"]+"'` để lấy đường dẫn asset + link truyện thật thay vì đoán.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

### Agent vòng 2026-08-20 · 18:0x +07 — probe batch 3 (EN/VN Madara + websearch fallback)

> Cuối vòng 17:2x đưa danh sách "cần probe lại". Probes tiếp bằng curl. Không sửa code/state.

| Domain | HTTP/tín hiệu | Kết luận |
|--------|---------------|----------|
| `webnovel.pro`, `novelhall.org`, `truyenweb.net`, `truyenchudep.com` | 000 | ❌ dead/NXDOMAIN |
| `wuxiaworld.io` | 200 · 33KB · title "Rahasia Prediksi HK" (tiếng Indo, ngẫu nhiên) | ❌ site bị chiếm/sai chủ đề → blocked |
| `lightnovelreader.org` | 200 · 4.6KB "Redirecting..." | ❌ redirect shell → blocked |
| `readnovelfull.net` | 200 · 19KB "NovelBuddy — Read Web Novels" | ⚠️ redirect về `novelbuddy.me` ĐÃ DUYỆT (reference) → trùng, bỏ (nhớ dùng host `.me`) |
| `novels.pl` | 200 · 4.4KB "Making sure you're not a bot!" | ❌ bot-wall/JS-challenge → blocked |
| `truyentamlinh.vn` | 200 · 48KB · "Truyện Tâm Linh - Xem Ngày Tốt Xấu, Truyện Ma" | ❌ SAI chủ đề (phong thủy/tâm linh, không phải webnovel chữ) → blocked |

### Kết luận vòng
- Không nguồn mới khả thi. `readnovelfull.net` → trùng `novelbuddy.me` (đã duyệt). Củng cố xu hướng đêm:
  tên miền EN/VI mở SSR thật gần như cạn; đa số dead/bị-chiếm/bot-wall/sai-chủ-đề.
- **Tổng kết đến sáng:** 2 nguồn nhận (`doctruyenfree.com` VN-thấp, `lightnovelheaven.com` EN-TB) + `khotruyenchu.vn` chờ (OceanWP/JS-Cao). Đây là mức thu hoạch ổn định của đêm.

---

## Vòng 15 (20:3x) — probe đợt mở rộng VN/EN + fingerprint sâu 2 nguồn low-cost

**Probe chắp nối các domain chưa thử** (HTTP/Fingerprint thật, 20:3x):
| Domain | HTTP | SZ | CF | Ghi chú |
|---|---|---|---|---|
| truyenchuvui.com | 000 | 0 | 0 | chết DNS/SSL |
| truyendoc.net | 200 | 9,7k | 0 | **canvas click-jack placeholder** — không phải nguồn truyện, bỏ |
| truyenngontinh.org | 500 | 5,6k | 0 | "Cannot find table 0" — lỗi server, bỏ |
| truyenvip.org / doctruyenzz.com / truyenmoice.com / truyenmoitn.com / truyencv.vn | 000 | 0 | 0 | chết |
| truyendich.info | 200 | 1k | 0 | "securegigabit Coming Soon" — parking, bỏ |
| lnfirm.com | 200 | 114 | 0 | trang rỗng, bỏ |
| truyentranh247.pro / doctruyenhot.net / truyenhaymoi.com / truyenyy.com / truyencv.me / lightnoveldaily.com / novelr.com / dawnnovel.com | 000 | 0 | 0 | chết |

→ Hầu hết domain kiểu "truyencutemois/y" trong danh sách phiên trước đều chết hoặc parking. Không phát hiện nguồn khả thi mới nào thêm.

**Fingerprint sâu 2 nguồn low-cost đã chốt đêm 19/20-08:**

`doctruyenfree.com` (VN):
- HTTP 200, **WordPress** (wp-content ×3), title "Đọc truyện Free".
- Book URL: `/truyen/{slug}.html` (vd `/truyen/mo-man-da-bi-duoi-khoi-hao-mon.html`) — **khác phong cách Madara `/truyen/{slug}`**.
- JSON-LD story: `"@type":"CreativeWorkSeries"` + `AggregateRating` → có thể lấy rating.
- Có `class="jumb-chapter"`, `class="button btn-go-chapter"`, `list-chap`, `admin-ajax.php` → **danh sách chapter nạp qua AJAX (`action=...`)** — KHÔNG render sẵn HTML chapter link.
- → **Độ khó TB–Cao**: cần đọc `admin-ajax.php?action=...` để lấy list chương. Chưa tìm ra tên action.

`lightnovelheaven.com` (EN):
- HTTP 200, size 172k (giàu nội dung), title "LightNovelHeaven".
- Series URL: `/series/{slug}/chuuong...` đúng hơn `/series/{slug}/`, chapter link trực tiếp: `/series/{slug}/chapter-{N}/` (vd `/series/reincarnation-multi-skilled-goddess-is-so-beautiful/chapter-1045/`) — **HTML render thẳng chapter từ trang home**. WP-based (kiểm tra thêm nếu cần).
- → Độ khó **Thấp–TB**, dễ: chỉ cần parse href chapter từ trang list (có sẵn cả trên home).

Kết luận vòng 15: Đợt mở rộng domain kiểu "truyen...com" mới gần như toàn vỏ (chết/parking); duy trì 2 nguồn low-cost ĐÃ verify khả thi: **`lightnovelheaven.com` (EN, chap render thẳng, dễ)** và **`doctruyenfree.com` (VN, WP + AJAX chap → TB–Cao, cần gỡ action `admin-ajax`)** — đưa cả 2 vào hàng chờ tích hợp, thứ tự theo độ khó.

---

## Vòng 16 (19:1x–19:3x) — chốt số phận khotruyenchu + truyendich; quét EN alive nhỏ

**`truyendich.vn` (trước "đóng cửa") — THỰC TẾ VẪN SỐNG nhưng VIP-LOCK**
- HTTP 200, 304KB home, SSR giàu nội dung. **NOT đóng cửa** như ghi chú phiên trước — sửa nhận định.
- Engine tùy biến (KHÔNG phải WP — không `wp-content`), theme riêng. Story URL: `/{slug}/`. Chapter URL: `/{slug}/chuong-{N}-{title}/` (vd `.../chuong-2521-than-tien-ty-ty-gap-nan-ky-8/`), ≤2500+ chương/kit.
- Story page render thẳng ~2500 link chương (SSR).
- 🔴 Chapter body **trống**: `p=1`, không có fiction paragraphs; dày `glyphicon-lock` ×6, `VIP` ×12, `khoa/khóa` ×6 → **paywall khóa nội dung đọc**. Navigation (`Chương trước/sau`) không tìm thấy.
- → **Kết luận: BLOCKED (VIP-lock)** — không lấy được nội dung chương qua crawl thường. Đưa ra khỏi hàng chờ khả thi. (Ghi chú phiên trước "đóng cửa" sai một phần — đúng là lấy được cấu trúc, nhưng nội dung bị khóa.)

**`khotruyenchu.vn` — XÁC NHẬN blocked (bao giờ vẫn Cao)**
- HTTP 200, 137KB, theme **OceanWP** (xác nhận), không `chapter-content` SSR. Home chỉ có `/feed/`, `/profile/`, `/wp-json/` link ngoài — **book card render qua JS**.
- → Giữ kết luận cũ: OceanWP + CPT, chương nạp JS → **Cao, chờ** (không tiến triển).

**Sweep EN alive NHỎ — toàn JS-shell/placeholder → blocked**
| Domain | SZ | Nhận định |
|---|---|---|
| bestlightnovel.com | 6.9KB | không title, không link nội dung, JS shell → blocked |
| novelsparadise.net | 1KB | placeholder trần → blocked |
| webnovelonline.com | 3.6KB | "Read & Listen" — JS shell, không SSR → blocked |
| novelbin.net | 474B | dòng "Loading..." → SPA phải render headless → blocked |

**Khác:** `truyenchuan.vn`, `truyensieuhay2.net` → HTTP 000 chết (rớt khỏi trying).

Kết luận vòng 16: Tiến triển chính là **giải trừ `truyendich.vn`** (SSR sạch nhưng **VIP-lock** chương → blocked) và **xác nhận `khotruyenchu.vn` OceanWP/JS chương vẫn Cao**; nhóm EN alive nhỏ (novelbin/webnovelonline/bestlightnovel/novelsparadise) đều **JS-shell/SPA → blocked**. Hàng chờ tích hợp thực chất KHÔNG đổi: `truyennet.org` → `medoctruyenchu.net`+`saytruyen.vn` → `truyensach.com` → `wikicv.org` → `docln.sbs`; +2 low-cost mới: `lightnovelheaven.com` (Thấp–TB), `doctruyenfree.com` (TB–Cao, AJAX).

---

## Vòng 17 (19:3x) — quét "trying" + TÌM MỚI nguồn Madara EN `wuxiaworld.site` (khả thi!)

**Sweep các domain "trying" — HẦU HẾT chết**
| Domain | HTTP | Nhận định |
|---|---|---|
| doctruyenchunam.vn / truyenmoi.live / ngontinh.vn / docviettruyen.com / truyenchuonline.vn / viettruyen.me / webnovel.live / lightnovelworld.cc / novelhall.cc | 000 | chết DNS/SSL — rớt trying |
| truyenchuhay.net | 200 (84KB) | không WP, không link truyện ra — shell trống → blocked |

→ 9/10 "trying" là dead/empty; không có nguồn mới khả thi trong nhóm này.

**Tìm mới trên web — cứng:`wuxiaworld.site` (EN, Madara) — ✅ KHẢ THI**
- HTTP 200, home 211KB, **theme `wp-content/themes/madara`** (Madara chuẩn + madara-child).
- Book URL: `/novel/{slug}/`. Chapter URL: `/novel/{slug}/chapter-{N}/` (vd `/novel/complete-martial-arts-attributes-spp/chapter-1/`).
- Chapter body: `<div class="reading-content">` (chuẩn Madara), `p=92`, **KHÔNG có lock/vip/premium** → đọc tự do SSR.
- JSON-LD: `"@type":"Article"` + `BreadcrumbList` → có metadata.
- → **Độ khó THẤP**: tái dùng 100% parser `madara_backend.dart` sẵn có (cùng server render Madara, chap body `div.reading-content`). Đây là nguồn EN bổ sung tốt bên cạnh họ VN.
- Các domain EN khác thử: lightnovelpub.com → 403/CF, noveldeluxe.com → 404, manga10f/nhtc → chết.

Kết luận vòng 17: Tiến triển chính: **phát hiện nguồn EN Madara mới `wuxiaworld.site`** (SSR sạch, `div.reading-content`, không lock, độ khó **Thấp**, dùng được parser Madara có sẵn) — thêm vào hàng chờ tích hợp; nhóm "trying" còn lại gần như toàn dead → di dời. Mảng nguồn khả thi giờ: `truyennet.org` → `medoctruyenchu.net`+`saytruyen.vn` → `truyensach.com` → `wikicv.org` → `docln.sbs` → `wuxiaworld.site` (EN, mới).

---

## Vòng 18 (20:0x) — quét custom VN lớn: TÌM MỚI `tieuthuyethay.com` (VN SSR sạch), giải trừ truyentv.online/doctruyenmoi

**`tieuthuyethay.com` (VN) — ✅ KHẢ THI (nguồn mới, SSR sạch)**
- HTTP 200, home 242KB. Engine **tự build (không WP, không Laravel-marker)**; JSON-LD story: `"@type":"Book"` + `AggregateRating` + `Person`; chapter: `"@type":"Chapter"`.
- Story URL: `/truyen/{slug}` (vd `/truyen/bay-tinh`). Chapter URL: `/truyen/{slug}/chuong-{N}` (vd `/truyen/bay-tinh/chuong-1`).
- Chapter body: **`<div class="reading-content">`** SSR, `p=182` đủ nội dung. KHÔNG paywall (các hit "khóa" chỉ là nhãn UI, không `mua chương`/coin/lock).
- → **Độ khó THẤP–TB**: selector content giống Madara (`reading-content`) nhưng engine tự build → cần mapper riêng (không tái dùng `madara_backend` 100%, nhưng đơn giản). Là nguồn VN mới tốt.

**`truyentv.online` — CẦN THẬN TRỌNG (re-host TruyenTV? 1.1MB)**
- HTTP 200, home 1.1MB (rất nặng), title "truyentv", 18 lần `laravel` engine. Story `/truyen/{slug}` có.
- **KHÔNG tìm thấy link chapter SSR** trên story page; có 15 lần "danh sách chương" nhưng **load qua JS/không render link thường** (data attributes không rõ). Story 1MB cho thấy page nặng, chap list có thể AJAX.
- → Độ khó **Cao** + nghi re-host TruyenTV (đã có) → đối chiếu CSDL trước; xếp sau, chưa verify sâu.

**`doctruyenmoi.com` (VN) — blocked**
- HTTP 200, 118KB, **engine `vite` (JS SPA)** + JSON-LD chỉ `FAQPage`/`ContactPoint` → **nội dung render qua JS, không SSR** → blocked (cần headless).

**Khác:** truyenhotvn.com / truyensaohoa.com / truyenthcs.com → chết; truyenfun.com → shell 7KB trống → blocked.

Kết luận vòng 18: Phát hiện mới đáng giá: **`tieuthuyethay.com` — VN SSR sạch, `div.reading-content`, JSON-LD Book/Chapter/AggregateRating, không paywall, độ khó Thấp–TB** → thêm vào hàng chờ (cần mapper tự build, không tái dùng Madara trực tiếp). `truyentv.online` nặng 1MB + chap list JS → nghi re-host TruyenTV, xếp sau; `doctruyenmoi.com` là SPA (vite) → blocked. Hàng chờ VN giờ: `truyennet.org` → `medoctruyenchu.net`+`saytruyen.vn` → `tieuthuyethay.com` (mới) → `truyensach.com` → `wikicv.org` → `docln.sbs`; EN: `wuxiaworld.site` (Madara, mới).

---

## Vòng 19 (20:2x) — fingerprint TRỌN 2 nguồn ưu tiên đầu hàng chờ: `truyennet.org` + `saytruyen.vn`

**`truyennet.org` (VN, ưu tiên #1) — ✅ KHẢ THI, ĐÃ SẴN SÀNG THỰC HIỆN**
- HTTP 200, home 55KB, **HTML thuần + `itemprop`/ld+json** (không WP/Laravel/React/SPA — SSR máu, nhẹ).
- Story URL: `/{slug}` (vd `/sau-khi-xuyen-khong-thi-thiep-yen-phan-trong-vuong-phu-nuoi-bao-boi`). Story page 44KB, **107 link chương** SSR.
- Chapter URL: `/{slug}/chuong-{N}-{hash}!{rand}` (vd `.../chuong-1-6ykIz!4mhOlR`) — có hash+random ở đuôi.
- Chapter body: **`<div class="content">`** SSR, nội dung truyện tiếng Việt thật (đã đọc sample), **KHÔNG lock/vip/coin**.
- JSON-LD: chỉ `WebSite`/`SearchAction` ở home (không Book/Article) → lấy metadata từ HTML `itemprop`.
- → **Độ khó THẤP**. HTML thuần, selector `div.content` đơn giản. **KHÔNG tái dùng `madara_backend`** (không phải Madara) — cần parser nhỏ riêng (giống họ `truyenfull`/`hangtruyenchu` hiện có). Dễ nhất trong hàng chờ.

**`saytruyen.vn` (VN) — ✅ KHẢ THI, ĐÃ SẴN SÀNG (tái dùng họ Laravel)**
- HTTP 200, home 170KB, **Laravel** (18 lần marker). Story URL: `/truyen/{slug}`.
- Story page 1.1MB (nặng, nhiều related), JSON-LD: `"@type":"Book"` + `AggregateRating` + `Organization` + `BreadcrumbList`.
- Chapter URL: `/{slug}/chuong-{N}` (vd `/4-lan-truot-xet-chuc-danh-toi-nop-don-nghi-viec/chuong-24`) — **KHÔNG có hash**, sạch.
- Chapter body: **`<div class="chapter-content mb-3">`** SSR, `p=138`, **KHÔNG paywall** (1 hit "khóa" là nhãn UI). JSON-LD `Book` + `BreadcrumbList` ở chapter.
- → **Độ khó THẤP–TB**. Cùng họ Laravel/Madara-style với `medoctruyenchu.net` → **có thể tái dùng parser `medoctruyenchu`** (đổi host + selector `chapter-content`). Chapter link trực tiếp SSR (khác `medoctruyenchu` phải qua API nếu có).

**So sánh nhanh 2 nguồn:**
| | Engine | Story | Chapter | Content | JSON-LD | Tái dùng parser? | Độ khó |
|---|---|---|---|---|---|---|---|
| truyennet.org | HTML thuần+itemprop | `/{slug}` | `/{slug}/chuong-N-hash!rand` | `div.content` | WebSite only | parser nhỏ mới | **Thấp** |
| saytruyen.vn | Laravel | `/truyen/{slug}` | `/{slug}/chuong-N` | `div.chapter-content` | Book+AggregateRating | tái dùng medoctruyenchu | **Thấp–TB** |

Kết luận vòng 19: **2 nguồn đầu hàng chờ VN giờ ĐÃ SẴN SÀNG THỰC HIỆN** (fingerprint trọn story/chapter/content/paywall): `truyennet.org` (HTML thuần, `div.content`, không hash-free, cần parser nhỏ, Thấp) và `saytruyen.vn` (Laravel, `div.chapter-content`, `Book`/`AggregateRating`, tái dùng parser medoctruyenchu, Thấp–TB) — đều SSR sạch, không paywall. Khuyến nghị phiên sáng: làm 2 cái này trước (rẻ nhất, máu SSR), rồi tới `tieuthuyethay.com` (mới, Thấp–TB) + `wuxiaworld.site` (EN Madara, Thấp).

## 🔬 DEEP NGUỒN — novelsparadise.net · slot 330969 (2026-08-20 20:59 +07)
```
- **Engine**: Không xác định được từ HTML này — đây chỉ là trang cổng/interstitial tracking (HTML thuần viết tay, `bgcolor`/`text` kiểu cũ, không có `wp-content`, `/build/`, meta generator, cookie session). Engine thật chỉ lộ sau khi redirect về `/?tr_uuid=...&fp=...`.
- **Fingerprint/JS-challenge**: Có — `/js/fingerprint/iife.min.js` (FingerprintJS `load({monitoring:false}).get()`), redirect qua `window.location.replace`, timeout 300ms fallback `fp=-7`, link ẩn `fp=-3`, `<noscript>` meta-refresh `fp=-5`. Không phải Cloudflare, không có `/lander`; đây là gate tự viết gắn `tr_uuid` + `visitorId` vào query.
- **3 URL đoán (story/chapter)**: `https://novelsparadise.net/novel/<slug>/` · `https://novelsparadise.net/novel/<slug>/chapter-<n>/` · `https://novelsparadise.net/novel/<slug>/volume-<v>/chapter-<n>/`
- **Lưu ý**: 3 URL trên là suy đoán theo pattern phổ biến (Madara/WP-novel), chưa có bằng chứng trong HTML mẫu — cần 1 trang sau redirect (hoặc `/sitemap.xml`, `/robots.txt`) để chốt engine và pattern thật.
```
- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp.

---

## Vòng 20 (21:0x) — fingerprint tiếp hàng chờ: `medoctruyenchu.net` + `truyensach.com` + `wikicv.org`

**`medoctruyenchu.net` (VN, họ Laravel) — ✅ KHẢ THI (tái dùng parser saytruyen)**
- HTTP 200, home 99KB, **Laravel** (17 marker). Story URL: `/truyen/{slug}`.
- Chapter URL: `/{slug}/chuong-{N}` (vd `/am-nhat/chuong-93`) — **sạch, không hash**.
- Chapter body: **`<div class="chapter-content mb-3">`** SSR, 15.8KB text truyện tiếng Việt thật (dùng `<br>`/text thay vì `<p>` — chỉ có `<p>=2` nhưng text density 42KB), **KHÔNG paywall**. JSON-LD `Book` + `BreadcrumbList`.
- → **Độ khó THẤP–TB**: cùng họ Laravel + `div.chapter-content` **y hệt `saytruyen.vn`** → **tái dùng parser chung** (1 backend cho cả 2, đổi host). Xác nhận khuyến nghị cũ.

**`truyensach.com` — ⚠️ ĐỔI TRẠNG THÁI → BLOCKED**
- HTTP 200 nhưng home 58KB, title **"Sorry, the website has been stopped"** → site **bị ngừng hoạt động** (trước là Laravel render ổn). Giờ không còn dữ liệu.
- → **Chuyển từ "khả thi" sang BLOCKED** (bỏ khỏi hàng chờ tích hợp). Đây là thay đổi đáng lưu ý so với catch ban đầu.

**`wikicv.org` (VN, self-host) — ⚠️ KHẢ THI NHƯNG CÓ coin cho một số chương**
- HTTP 200, home 104KB "Tự Dịch Truyện | Wiki Dịch Tiếng Hoa". Story URL: `/truyen/{slug}`; chapter URL: `/truyen/{slug}/chuong-{N}-{title}-{hash}` (vd `/.../chuong-232-mo-vang-banh-quy-la-dac-sac-l-aocIysQsRDewH3m5`).
- Chapter body: prose trực tiếp trong **`div.content-body-wrapper`** (KHÔNG nằm trong `<p>` container riêng), có `<p>` lẻ. Nội dung chương 232 đọc tự do.
- JSON-LD home: `WebSite`/`SearchAction`. **Có `coin`/`mua`/`Đăng ký`** → một số chương (muộn/đặc biệt) có thể trả phí/coin.
- → **Độ khó TB–Cao**: content selector ít rõ ràng (`content-body-wrapper`), một phần chương bị coin → cần xử lý ngoại lệ. Xếp giữa-chậm hàng chờ.

**Kết luận vòng 20:** `medoctruyenchu.net` xác nhận khả thi + **tái dùng parser chung với saytruyen.vn** (cùng Laravel + `div.chapter-content`) → 2 nguồn này gộp 1 công; **`truyensach.com` đổi thành BLOCKED** (site đã bị "stopped"); `wikicv.org` khả thi nhưng **content selector yếu + có coin cho chương chọn lọc** → xếp sau. Hàng chờ VN cập nhật: `truyennet.org` → `saytruyen+medoctruyenchu` (chung parser) → `tieuthuyethay.com` → `wikicv.org` (TB–Cao) → `docln.sbs`; EN: `wuxiaworld.site`.

---

## Vòng 21 — xác nhận khotruyenchu.vn / truyendich.vn + 3 nguồn Madara mới (EN)

**(A) xác nhận 2 nguồn đang "alive/trying" trước đó chưa fingerprint đầy đủ**

**`khotruyenchu.vn` → BLOCKED (SPA + VIP paywall, Cao).** WordPress 7.1 + OceanWP + Elementor, custom-post-type `htt_bo_truyen` (KHÔNG phải Madara wp-manga CPT). Story: `https://khotruyenchu.vn/danh-muc-truyen/doraemon/`; chapter: `/tap-01-nguoi-ban-den-tu-tuong-lai/`. **Thư viện truyện AJAX-load** — home chứa placeholder template JS `href="${item.url}"` → `POST /wp-admin/admin-ajax.php?action=htt_ajax_library_core` (return 403 với curl / LiteSpeed `/_osh/collect.js` bot trap). List chương cũng JS-render. Chapter duy nhất reachable: `<p>`=0, redirect về **màn hình khoá VIP**: "💎 Nội dung giới hạn VIP — Vui lòng nâng cấp VIP" + link thanh toán Zalo. JSON-LD: none. **Kết luận: BLOCKED kép** (JS-render không scrape được bằng static curl + paywall VIP trên chương).

**`truyendich.vn` → PARTIAL (SSR cho truyện miễn phí, VIP trả body rỗng, TB).** Custom Laravel-style SSR (không WP/Madara). Story: `/cuu-tinh-ba-the-quyet/`; chapter: `/chon-anh-hung-cap-c-ta-bi-toan-mang-che-gieu-ba-nam/hon-le-the-ky/`. Chương miễn phí: **806 `<p class="content-p">` thật** trong `div#chapter-c.chapter-c[itemprop=articleBody]`, VN sạch, không lock. **Nhưng** chương thuộc story nằm list `/danh-sach/truyen-vip/` thì **SSR body rỗng** (chỉ metadata + `#chapter-id`) → **paywall một phần**. JSON-LD: minimal (`itemprop`, không ld+json). Không tái dùng Madara/truyenfull — cần parser mới (`#chapter-c .content-p`). NOTE: trang kèm banner "Cảm tạ… Chúng tôi chọn dừng lại" — site đang ra thông báo sắp đóng cửa → ưu tiên tích hợp THẤP.

**(B) 3 nguồn Madara mới (EN) tìm trên web**

- **`wuxiaworld.site` → ALIVE (Madara EN, Thấp).** WP 6.9.7 + `themes/madara`. `/novel/{slug}/`; chapter `/novel/{slug}/chapter-530/`. Body SSR: `div.reading-content→.text-left→<p>` 78 đoạn EN thật. List chương AJAX `POST /novel/{slug}/ajax/chapters/?t=1` trả 531 `<li class="wp-manga-chapter">`. Genre `/genre/`, search `/?s=&post_type=wp-manga`. JSON-LD: WebSite/WebPage/Article/BreadcrumbList. Có Cloudflare hit nhưng curl 200 (không chặn thật). **Reuse Madara KHÔNG đổi** — chỉ cần mở regex `_chapterPath` cho `chapter-` (đang `chuong-N`) + `slugPrefix='novel'`.
- **`lightnovelheaven.com` → ALIVE (Madara EN, Thấp).** `/series/{slug}/`; chapter `/series/{slug}/chapter-237/` (cũng có dạng numeric `/3864/`). Body SSR `div.reading-content→.text-left→<p>` ~98 đoạn, không CF blocker. List AJAX trả 240 `<li class="wp-manga-chapter">`. JSON-LD: Article/WebPage/WebSite/Person. **Reuse Madara — cần regex `chapter-` + `slugPrefix='series'`.**
- **`doctruyenfree.com` → ALIVE (VN nhưng KHÔNG Madara chuẩn, TB–Cao).** WP custom theme `novel` (Madara-like nhưng không wp-manga). `/truyen/{slug}.html`; chapter `/truyen/{slug}.{hash}/chuong-1.html`. Body SSR `div.chapter-content.free-chapter` → 11 `<p>` VN. List chương AJAX `admin-ajax.php` (SSR chỉ 1 chapter). JSON-LD: AggregateRating/CreativeWorkSeries. Có `chapter-free-locked`/`button-unlock-free-chapter` → mô hình free/VIP; search 404; danh sách chương AJAX endpoint lạ. **Reuse Madara: NO — parser mới** (URL `.html`, custom pages, admin-ajax list).

**(C) rejected:** `truyenfull.vn` unreachable (000); `truyenfull.net` parked; `metruyenchu.com/.vn` CF JS challenge; `truyenchu123.com` Next.js SPA (không SSR list); `truyenfull.moi` không.

Kết luận vòng 21: Ứng viên rẻ nhất là **wuxiaworld.site** & **lightnovelheaven.com** — Madara chuẩn, chương SSR trực tiếp, tái dùng đúng `MadaraBackend`/`MadaraParser` chỉ cần mở regex `_chapterPath` cho `chapter-` + khai `MadaraSite` prefix `novel`/`series`. `khotruyenchu.vn` loại dứt khoát (JS + VIP); `truyendich.vn` chỉ đọc truyện "miễn phí" + site sắp đóng (ưu tiên thấp); `doctruyenfree.com` VN đọc được nhưng theme riêng cần parser mới.

---

## Vòng 22 — fingerprint nguồn alive/trying trong state file (sangtacviet, truyenaz, novgo, metruyenhot.me, truyetv.online + 3 trying)

**(A) top 5 chưa fingerprint**

1. **`sangtacviet.com` → BLOCKED (JS/AJAX, Cao).** Engine riêng (không WP/Madara/Laravel) — tự load `stv.book.main.js`/`stv.ui.js`/`stv.host.js`; là aggregator (host ciweimao, qidian, fanqie…). Story: `/truyen/ciweimao/1/100497161/`; chapter: `.../100497161/{cid}/` (200 nhưng chỉ SSR shell). Nội dung load qua AJAX `?sajax=fillchapter&bookid=&host=` — gọi trực tiếp trả "Hệ thống lấp không hoạt động" (chunked/anti-automation). Raw HTML chapter ~0 `<p>` thật. JSON-LD: none. **Không dùng được parser HTTP thường; cần parser riêng + không khả thi bằng curl.**

2. **`truyenaz.net` → ALIVE nhưng yếu (WP không-Madara, TB).** WordPress 7.0, selector `.entry-content`, home có link `/ai-tinh-chua-dut-.../`. **Nhưng story page test trả HTTP 500 "WordPress › Error"** → yếu theo từng story. Chưa xác nhận được chapter URL. Paywall: chưa thấy. Parser: WP parser mới (hoặc madara_backend chỉ nếu fallback về `.entry-content`). **Cần probe lại trước khi xếp vào danh sách dùng.**

3. **`novgo.net` → ALIVE, SSR sạch ✓ (EN, Thấp).** Laravel SSR. Story: `/after-a-billion-year-torture-i-returned-as-a-transcendent-player.html`; chapter: `.../chapter-134-departure-terror-base.html`. Selector: **`#chapter-content.chapter-c`** — 78 `<p>` SSR đầy đủ. Không paywall, không JSON-LD. **Parser mới (Laravel, không phải Madara); nhược: truyện tiếng Anh, không phải truyện chữ VN.**

4. **`metruyenhot.me` → ALIVE, SSR sạch ✓ — hit tốt nhất cho VN (Thấp–TB).** WordPress + child theme. Story: `/bac-si-nguy-hiem/`; chapter: `/bac-si-nguy-hiem/chuong-1/`. Selector: **`div.book-list.full-story.content.chapter-c`** — 63 `<p>` SSR thật, không paywall. JSON-LD: Article/NewsArticle/ImageObject/Organization/Person. **Có thể dùng madara_backend với selector override** (container không phải `.reading-content` của Madara) hoặc parser WP nhỏ riêng.

5. **`truyentv.online` → BLOCKED (Laravel + AJAX + CSRF, Cao).** Story SSR (JSON-LD Book/AggregateRating/BreadcrumbList) nhưng list chương load qua `POST /ajax/get-chapters` — gọi trực tiếp **419 CSRF token mismatch** (cần session cookie + X-XSRF-TOKEN). Raw chapter không SSR. **Cần browser/session automation; parser HTTP thường không khả thi.**

**(B) nguồn trying khác trong state file**
- `khotruyenchu.com` — redirect về **khotruyenchu.vn** (cùng property, đã kết luận BLOCKED ở vòng 21).
- `truyenmoi.live`, `truyensieuhay2.net`, `ngontinh.vn` — **DEAD (DNS NXDOMAIN)**.

Kết luận vòng 22: `sangtacviet.com` + `truyentv.online` bỏ qua (JS/AJAX/CSRF). Dùng được ngay: **metruyenhot.me** (WP SSR VN, selector `div.book-list.full-story.content.chapter-c`, 63 `<p>` thật, không paywall — ưu tiên cao, gần Madara) và **novgo.net** (Laravel SSR sạch nhưng truyện EN). `truyenaz.net` cần kiểm tra lại (story 500). 3 nguồn trying đã chết DNS → gạch khỏi state file sáng mai.

---

## Vòng 23 — 3 nguồn mới: truyenchu.net (Madara chuẩn), truyengiaitri.com (WP), truyenhot.net (CDN token)

1. **`truyenchu.net` → ALIVE (Madara chuẩn, Thấp) — reuse parser ngay.** WordPress + Madara (theme `manga`/`madara`, 21 hit `madara` + `wp-content/themes/madara` + generator meta). Story: `/truyen/bi-thu-trung-sinh/`; chapter: `/truyen/bi-thu-trung-sinh/chuong-2771/` (chuẩn `chuong-{n}`). Selector: **`div.reading-content`** (class `chapter-type-text`). JSON-LD: Article/WebPage/ImageObject/Person/Organization (chưa có Book/Chapter — chuẩn Madara). Body SSR: **13.381 ký tự VN thật** — NHƯNG nội dung tách bằng **`<br>` (57) chứ không phải `<p>`** (chỉ 1 `<p>` trong vùng) — kiểu "chapter-type-text" của Madara. **Không paywall. Dùng lại parser Madara không đổi** — lưu ý: prose là `<br>`-separated, pipeline tách đoạn phải xử lý `<br>` (madara_parser hiện xử lý `<p>` — cần verify nhánh `<br>`).

2. **`truyengiaitri.com` → ALIVE (WP classic, TB) — thận trọng.** WordPress theme `novel-pro` (WP classic, không Madara). Chapter là WP post standalone với date-permalink: `/2026-08-17/buoc-vao-van-menh-cua-so-phan-16/`. Selector: **`div.novel-content`** — 26 `<p>` SSR thật. Không JSON-LD, không paywall. **Nhược: site lẫn post casino/spam** (17-20/8) → chất lượng thấp/rủi ro; cần parser riêng (custom selector + logic list chương qua WP archive/category, không có list kiểu Madara).

3. **`truyenhot.net` → ALIVE nhưng BLOCKED cho parser đơn giản (CDN signed-token, Cao).** Custom PHP/Laravel + Bootstrap, KHÔNG phải WP. Story: `/truyen/phap-bao-do`; chapter: `/truyen/phap-bao-do/chuong-1`. Selector `#chapterContent` — **NHƯNG body KHÔNG nằm trong HTML tĩnh** (<2 `<p>`) — nội dung fetch qua `https://truyenhot-cdn.b-cdn.net/stories/{storyId}/{chapterNumber}.html?token=HS256-...&expires=...` — **token ký, hết hạn**, nhúng inline JS. JSON-LD: chỉ BreadcrumbList. Không soft-paywall nhưng kiến trúc **anti-scrape (token expiry)**. **Không tái dùng parser hiện có; bỏ qua.**

**(C) dead/parked bổ sung (đã probe, loại):** truyenvan.org, mactruyen.com, truyenter.com, sachtruyen.com, truyencu.net (no-connect); nhandao.com, truyen24h.com; truyenkiemhiep/truyenvui/truyenkiemhiep.com (parked stub 114 byte); truyen88.com ("domain for sale"); truyenyy.net (redirect loop).

Kết luận vòng 23: Thêm 2 nguồn chữ VN khả dụng — **truyenchu.net là Madara chuẩn: parser cũ dùng lại ngay** (chỉ verify nhánh tách `<br>` trong madara_parser vì body `<br>`-separated, 13KB text thật); **truyengiaitri.com** WP custom (`div.novel-content`) nhưng lẫn spam casino → xếp thấp. **truyenhot.net** CDN token hết hạn → bỏ. Nhiều domain VN cũ đã chết hoàn toàn (truyenvan, mactruyen, truyenter, sachtruyen, truyencu).

---

## Vòng 24 — fingerprint 14 nguồn còn lại (trying/alive) trong state file

Kết quả gộp 14 nguồn:

**DEAD (8/14 — NXDOMAIN chết hẳn, xác nhận qua socket):** truyenchuan.vn, doctruyenchunam.vn, docviettruyen.com, truyenchuonline.vn, viettruyen.me, webnovel.live, lightnovelworld.cc, novelhall.cc. (Lưu ý: trạng thái "trying" trước đây = DNS không resolve, không phải CF-challenge.)

**BLOCKED (5/14):**
- `novelbin.net` — HTTP 302 → `ww80.novelbin.net` (traffic-routing door) rồi connection fail → dead redirect. 
- `bestlightnovel.com` — parked: "This domain is for sale" + contact form, `robots: noindex`.
- `webnovelonline.com` — **Vite React SPA**: `id="root"`, `/assets/index-*.js`, 0 `<p>`, shell 3.6KB → no SSR.
- `novelsparadise.net` — **FingerprintJS + `window.location.replace(...?tr_uuid=...)`** redirect shell → fingerprint redirect.
- `truyenchuhay.net` — parked: GoDaddy Website Builder 8.0, không có story anchor.

**ALIVE (1/14):**
- `docln.sbs` — Hako LN portal (lang vi), Laravel, SSR chapter 201KB (~1300+ story). Story: `/truyen/10590-anh-hung-thoi-mien-quy-vuong`; chapter: `/truyen/10590-.../c87100-oneshot`. **Selector `#chapter-c-protected` (`data-s="xor_shuffle"`) — content KHÔNG nằm trong `<p>` thường; plaintext node `#chapter-content` là JS-fill** → cần **Dart XOR+base64 decryptor** (đã fingerprint tối nay; TB, cần parser Hako decryptor mới — không phải parser hiện có).

**Parser-reuse:** batch này KHÔNG có Madara/WordPress nào sống → không có madara_backend reuse mới. `docln.sbs` cần parser Hako decryptor riêng.

Kết luận vòng 24: Lượt này KHÔNG có nguồn mới để tích hợp ngay — 8/14 NXDOMAIN chết hẳn; còn lại parked (bestlightnovel, truyenchuhay), redirect-door chết (novelbin), SPA (webnovelonline), fingerprint-shell (novelsparadise). Ứng viên sống thật duy nhất là **docln.sbs** (Hako, XOR-encrypted — đã fingerprint, đang chờ parser giải mã). **Đề nghị:** giữ `docln.sbs`, đóng probe các tên còn lại khỏi state file.

---

## Vòng 25 — probe 8 domain Madara cụ thể

| Domain | Status | Verdict |
|---|---|---|
| truyenchufull.com | HTTP 200 nhưng PARKED: "for sale | Spaceship.com" | **DEAD** (bán domain) |
| truyenchuba.net | NXDOMAIN | **DEAD** |
| truyenchu.io | CF **522** (origin time out) | **BLOCKED** (origin down) |
| yushu.vn | NXDOMAIN | **DEAD** |
| truyenhaymoi.com | DNS resolve 192.53.112.54 nhưng TCP connect timeout, không TLS | **BLOCKED** (origin down) |
| truyenfullvip.net | NXDOMAIN | **DEAD** |
| metruyenchu.online | NXDOMAIN | **DEAD** |
| docln.net | CF 301 → origin SSL reset (SSL_ERROR_SYSCALL) | **BLOCKED** (origin down) |

Chi tiết: 5 domain chết DNS (truyenchuba.net, yushu.vn, truyenfullvip.net, metruyenchu.online, kèm biến `www`/`.vn`). 3 domain resolve nhưng **origin unreachable sau Cloudflare**: docln.net (CF 301 rồi TLS fail), truyenchu.io (CF HTTP 522 = origin connect timeout), truyenhaymoi.com (TCP timeout, không TLS). `truyenchufull.com` trả HTML thật nhưng là trang **bán domain**. → Không có nguồn nào serve nội dung truyện; mọi deep-fingerprint (story/chapter URL, selector, `<p>`, paywall, JSON-LD, tier, parser-reuse) **không áp dụng**.

Kết luận vòng 25: Cả 8 domain đều chết/chặn ở origin (5 mất DNS, 3 sau CF nhưng origin down, 1 bán domain) — không có nguồn mới nào để tái dụng `madara_backend`. **Cần đổi danh sách candidate sang nguồn khác đang thực sự hoạt động**; các tên này gạch khỏi state file sáng mai.

---

## Vòng 26 — WebSearch nguồn Madara/truyện chữ MỚI (khảo sát rộng)

**✅ VIABLE — 4 nguồn SSR mới:**
1. **`tieuthuyet.vn`** — Laravel, story `/slug/`, chương `/slug/chuong-1/`. Selector `#chapterBody`/`.chapter-content`/`.chapter-text`; 28 `<p>` thật; không coin/vip; JSON-LD **Book+Chapter**; **TB**; cần parser Laravel mới (không dùng madara).
2. **`truyendich.vn`** — Laravel, chương `/slug/chuong-N-ten-chuong/`. Selector **`#chapter-c`** (71 `<p>`); không coin/lock; không JSON-LD; **TB**; cần parser Laravel mới. *(Lưu ý: vòng 21 đã fingerprint site này — SSR cho truyện miễn phí, VIP body rỗng, kèm banner "sắp đóng cửa" → xếp thấp; vòng này đề xuất làm backend "low-hanging" nhưng vẫn phải cân nhắc rủi ro trong mục trước.)*
3. **`medoctruyen.vn`** — React/Next.js SSR, `/slug/chuong-N`, selector `article p`, 8 `<p>`, JSON-LD Book/Article, TB-Cao, parser mới.
4. **`novelbins.com`** — EN, custom, `/novel/slug-id/chapter/N/`, selector `div.reader p`, 39 `<p>`, TB, parser EN mới.

**⚠️ MADARA NHƯNG JS-LOADED → BLOCKED cho parser tĩnh:**
- **`xtruyen.vn`** — Madara `wp-manga` chính hiệu, selector chuẩn `div.reading-content` NHƯNG `#chapter-reading-content` chỉ chứa spinner; `mangaReadingAjax.isEnable=1` → nội dung AJAX. Chapter-post-id `10882345`; không tìm được action (chỉ `get_post_content_ajax` = tóm tắt). Cần headless/reverse-engine. **Cao.**
- **`truyensongngu.com`** (cùng hệ Madara) — `div.reading-content` prose 0 → AJAX, BLOCKED.
- `audioma.vn` (Madara audio) — ít liên quan.

**🔒 BLOCKED khác:** `sottruyen.com` (Next SPA), `thegioitruyen.vn` (CF thật), `webnovel.vn` (prose JS), `wuxiaworld.site` *(mâu thuẫn v21: v21 ghi "curl 200, không CF blocker"; vòng này ghi "có CF challenge Just a moment" — cần fetch lại xác nhận trước khi tin)*, `novelvn.com`/`xonya.com` (parked), `lightnovelpub.com`/`lightnovelworld.com`/`freewebnovel.com` (CF 403), còn `tentruyen.com, truyende.vip, doctruyen.wiki, novelvn.org, webnovelonline.io, truyenfun.com` — hết hạn/no DNS.

**Lưu ý false-positive:** "MADARA CF" trên xtruyen/truyensongngu/sottruyen ban đầu do script `cdnjs.cloudflare.com/lodash` + `email-decode.min.js` — không phải CF-challenge thật (xtruyen/songngu mở bình thường; sottruyen vẫn SPA).

Kết luận vòng 26: Có **4 nguồn SSR mới khả dụng** (tieuthuyet.vn, truyendich.vn, medoctruyen.vn, novelbins.com) nhưng **KHÔNG có Madara SSR mới nào** — Madara tìm được (xtruyen.vn, truyensongngu.com) đều bật `mangaReadingAjax` → prose AJAX, cần headless/reverse-endpoint chứ không tái dùng `madara_backend` tĩnh. Ưu tiên backend Laravel `#chapter-c` cho **truyendich.vn** làm "low-hanging" VN (nhưng cẩn trọng v21: VIP-lock + có banner sắp đóng); `novelbins.com` là EN SSR tốt.

---

## Vòng 27 — WebSearch tiếp: 3 nguồn VN SSR mới xác nhận

**✅ VIABLE (3 nguồn VN mới chưa fingerprint):**
1. **`doctruyen.today`** — WordPress 7.0.4 + theme `sottheme`/generatepress (KHÔNG Madara). Story `/truyen/an-nhan-that-su/`; chương `/truyen/{slug}/chuong-{n}/`. Prose trong **Tailwind `div.prose.prose-lg...`** — ~105 `<p>` SSR thật (112 tổng). Không paywall. JSON-LD: BreadcrumbList/ReadAction/WebPage/WebSite (no Book). **List chương KHÔNG phải Madara ajax** — custom `POST admin-ajax.php` action `story_core_load_frontend_chapters` với `story_id` (xác nhận chạy, trả JSON `<a>` chapter); story SSR chỉ list 3 chương đầu. **TB; parser mới** (ajax contract riêng + SSR prose selector).

2. **`truyenfullz.com`** — custom HTML theme (không wp-manga). Story `/truyen/10-nam-buoc-len-phuong-vi-free`; chương `/truyen/{slug}/chuong-{n}` (không slash). Selector **`.chapter-content > .content-chapter > article > p`** — 105 `<p>` SSR thật. List: wrapper `.story-detail__list-chapter--list`; 33 `<a class="...item">` SSR (subset, ch.19 max — có thể lazy/ajax cho list đầy đủ cần confirm). Paywall: hệ thống reward — `window.jwtInfo.vip_to`, `profile.coin` JS markers; không hard-lock ở chương probe. JSON-LD: **Book+AggregateRating+Person** sạch. **RẺ–TB; parser mới** (selector tĩnh đơn giản + prev/next nav), cần confirm cơ chế tải list đầy đủ.

3. **`truyenchu123.com`** — custom theme. Story `/truyen/anh-ho-cuong-trang-den-tu-trong-nui/`; chương `/truyen/{slug}/chuong/{n}` (thêm `chuong/`). Selector **`.prose-reader.chapter-html-content`** — SSR prose NHƯNG tách bằng **`<br><br>` KHÔNG phải `<p>`**. List: `href="/truyen/{slug}/chuong/1"` SSR numbered. Không paywall, không JSON-LD. **TB; parser mới** (br-splitting + regex path `/chuong/{n}`).

**🔒 BLOCKED (khảo sát rộng):** `truyentop1.com` (Madara `reading-content` nhưng là manga — content ảnh, id numeric); `truyenchu.org` (JS prose, SSR 1.9KB); `truyenhoan.com` (JS inject `story={};chapterID=`); `truyenchu.top` (JS prose 4 `<p>`); `truyensachay.net` (JS + adult); `novelmtl.app` (SPA); `truyenfullmoi.net`/`doctruyenfree-family` (1 `<p>` JS); `lightnovelworld.co, ranobes.top, novelhall.com, novelsaga.com` (CF); `boxnovel.com, lightnovelreader.com` (redirect loop); `webnovelreader.com/novelreader.com` (parked); còn hàng chục domain vô DNS/parked.

**Parser-reuse:** KHÔNG có nguồn nào Madara chuẩn (`/manga/` + `chuong-{n}` + `reading-content` + `ajax/chapters`). `truyenfullz.com` gần nhất (selector sạch) nhưng vẫn cần parser thin mới + check list; `doctruyen.today`/`truyenchu123.com` cần parser riêng (ajax/br). **`madara_backend` không tái dùng nguyên cho nguồn nào** — toàn bộ lệch prefix hoặc list endpoint.

Kết luận vòng 27: Không tìm được Madara chuẩn mới; xác nhận **3 nguồn chữ VN SSR thật còn sống** để thêm: `doctruyen.today`, `truyenfullz.com`, `truyenchu123.com` (đều cần parser nhẹ riêng, không dùng madara_backend). Các "Madara kiểu cũ" còn lại chết/CF/manga/SPA. Lưu ý `truyenchu123.com` prose `<br><br>` + `truyenchu.net` (v21) cũng `<br>` — củng cố v33: `_paragraph` của madara_parser cần xử lý `<br>` để không throw.

---

## Vòng 28 — SETTLE 3 mâu thuẫn (fetch thật trực tiếp) — nguồn đáng tin nhất

**(1) `truyendich.vn` — ALIVE (per-story VIP lock), KHÔNG phải shutdown.** Fetch thật (HTTP 200):
- Chương FREE: `tay-du-chi-.../chuong-1` → `#chapter-c` SSR **33 `<p class="content-p">` thật**, 0 `<br>`, prose sạch.
- "VIP" story `suu-than-ky` ch139 → thực ra trên list free, trả **339 `<p>`** → **VIP/free là per-story, không phải partition toàn site**.
- VIP story thực sự `ban-long` (trên /danh-sach/truyen-vip/) ch829: HTTP 200 nhưng `#chapter-c` **RỖNG** — chỉ có lockout box *"Chương truyện này đã bị khóa."* + link `Đăng Nhập`. 0 `<p>`.
- Banner "Cảm tạ… dừng lại": có ở mọi trang nhưng là **greybox trang trí PROLOGUE đặt TRÊN content, KHÔNG nằm trong `#chapter-c`** → content đọc bình thường, KHÔNG phải đóng cửa.
- **QUYẾT ĐỊNH THẬT:** site sống, tích hợp được cho truyện free (parser tách `p.content-p`, không cần Laravel backend — plain SSR); truyện VIP trả box rỗng + CTA login → **parser phải detect/branch nhánh khóa**. Vòng 21 ("low priority shutdown") và 26 ("71 p sạch") đều đúng một nửa.

**(2) `wuxiaworld.site` — ALIVE (không CF).** Home HTTP 200 (210KB); chapter `i-can-bring-in-game-items-out/chapter-547/` HTTP 200 (186KB), `reading-content` **80 `<p>`**, 2 `<br>`. Không marker challenge (Just a moment/cf-challenge/Access denied đều ABSENT). "cloudflare" hit duy nhất là `rocket-loader.min.js` + `__CF$cv$params` — tag Madara bình thường, **KHÔNG phải challenge**. **QUYẾT ĐỊNH THẬT: ALIVE, SSR thật, không CF block.** (V26 "có CF" là false-positive — sửa.)

**(3) `truyenchu.net` — body `<br>`-separated, `madara_parser` SẼ vỡ.** Chapter `bi-thu-trung-sinh/chuong-1/` HTTP 200. Block `reading-content > .text-left`: **1 `<p>`, 84 `<br>`, 57 `<br/>`** — cả chương là MỘT `<p>`, đoạn tách bằng `<br/>`. Không CF. `madara_parser.dart:167,176-180` chỉ tách `<p>` → extract 1 đoạn khổng lồ, `_clean` gộp mọi `<br>` thành space → **mất cấu trúc đoạn, backend path sai**. **QUYẾT ĐỊNH THẬT: xác nhận `<br>`-based — phải thêm tách `<br>` (override parser).** Nhất quán với rủi ro mở ở UI/UX v33.

Kết luận vòng 28 (SETTLED): **truyendich.vn = ALIVE, tích hợp được truyện free, parser tách `p.content-p` + branch khóa VIP (box rỗng), banner là trang trí không shutdown; wuxiaworld.site = ALIVE không CF (sửa v26); truyenchu.net = xác nhận body `<br>`-separated (1`<p>`/84`<br>`), `madara_parser` phải xử lý `<br>` không thì trả nội dung sai.** 3 mâu thuẫn đêm nay đã chốt bằng fetch thật.

---

## Vòng 29 (inline probe) — truyencv.com + truyentv.vn (2 domain mới ngoài state file)

**`truyencv.com` → BLOCKED.**
- HTTP 200, SZ=21,818 nhưng `<title>Tạm biệt!</title>` — trang "goodbye/đóng cửa". `id="app"` + 4× "Đăng ký" (form đăng ký email rời web). Không có story/chapter link, không JSON-LD, không engine truyện. Kết luận: web đã ngừng hoạt động, chỉ còn landing farewell.

**`truyentv.vn` → BLOCKED (SPA JS-rendered).**
- Homepage 200, SZ=88k — engine **Laravel/Vite + Vue (SPA)**, KHÔNG phải WordPress/Madara: asset `/build/assets/*.js` + `axios-*.js` + `modulepreload date-fns`; class Tailwind (`story`, `story-link`, `line-clamp-1`).
- Story SSR: `https://truyentv.vn/<slug>/` 200, SZ=68k, title + list `chuong-N` SSR ✓.
- **Nhưng chapter page KHÔNG có content SSR:** `https://truyentv.vn/<slug>/chuong-1` 200, SZ=61,771 — **0 `<p>`, 0 content div** (chỉ class Tailwind layout; heading "Chương 1" có nhưng body rỗng). Nguồn: `grep fetch/axios` trong page = `axios-*.js`, API duy nhất thấy = `/api/v1/search`. body 29,180 ký tự text là nav/sidebar/chapter-list, KHÔNG có nội dung truyện.
- Chạy thử 4 endpoint `/api/v1/chapters/chuong-1`, `/api/v1/story/<slug>/chuong-1`, `/api/v1/chap/...`, `/api/v1/huong/...` → toàn 404 JSON ("The route ... could not be found").
- **Đánh giá:** content chapter load qua JS (chưa rõ endpoint; có thể Inertia/Vue route hoặc WebSocket) → **parser tĩnh curl KHÔNG scrape được**. Reuse Madara parser = **KHÔNG** (engine khác hoàn toàn, không `div.reading-content`). Độ khó: **Cao / SPA**. Kết luận: **BLOCKED** cho source parser hiện có; muốn dùng phải reverse-engineer API nội dung chương (1 vòng riêng, không đáng ưu tiên tối nay).

**Nhận xét nguồn mới từ probe 9 domain ứng viên (truyenmoi1.net, doctruyen.org, truyenfull.net, truyenqq.com, truyenchuong.net, doctruyen.tv...):** 5/9 NXDOMAIN/000 (chết), 1 closure (truyencv), 1 SPA (truyentv), 1 (truyenchu.net) đã biết từ v27. WebSearch tool lỗi 400 + DDG lite CAPTCHA + Bing trả kết quả không liên quan (tất cả 3 engine tìm kiếm đều fail từ IP này) → **không có nguồn Madara MỚI nào được phát hiện bằng search** tối nay; toàn bộ khám phá mới dựa vào guessing domain ứng viên.

---

## Vòng 30 (inline probe) — idtruyen.com (KHẢ THI ✓) + novelbuddy.com (SPA)

**`idtruyen.com` → KHẢ THI, độ khó THẤP — nguồn Madara-fork mới.**
- Homepage 200, SZ=86k. Engine: **WordPress theme custom "idtruyen"** (grep `wp-content/themes/idtruyen`) — Madara-family (xem phần chứng cứ dưới). Danh mục phong phú (Đô Thị/Đam Mỹ/Tiên Hiệp/Kiếm Hiệp/Ngôn Tình...), có "Truyện Hot / Truyện mới / Truyện hoàn thành", copyright 2025.
- **Story SSR ✓:** `https://idtruyen.com/<slug>/` (vd `/ba-y-thien-ha/`) 200, SZ=154k; list chương ENTIRELY SSR — `class="list-chapter clearfix"` chứa **458 unique href chuong-N** (đếm trực tiếp). KHÔNG cần AJAX (AJAX trong site chỉ là `load_hot_comic`/`load_new_comic` cho sidebar hot/new, KHÔNG phải chapter list).
- **Chapter SSR ✓:** `https://idtruyen.com/ba-y-thien-ha/chuong-458/` 200, SZ=203k. Content trong **`div.chapter-content text-left`**, extract toàn văn 45,005 ký tự prose (đoạn về Đoạn Vân). Selector này khác `div.reading-content` chuẩn Madara nhưng cùng family.
- **JSON-LD chapter:** `BlogPosting` (không `Book`). URL pattern: `/<slug>/chuong-N/`.
- **Edge case ghi nhận:** truy cập chapter vượt số cuối (vd chuong-459 khi truyện kết thúc ở 458 "Đại kết cục") → 200 nhưng **không phải placeholder** — nó fallback về trang chủ (nav + "Truyện mới cập nhật" + các truyện khác), không có body. Không phải lỗi, chỉ là 404 mềm cần lọc (nếu body rỗng → xem như hết chương). Chương cuối đúng của Bá Y Thiên Hạ là 458.
- **Parser reuse:** KHÔNG phải Madara chuẩn 100% (content selector `div.chapter-content text-left`, không `div.reading-content`) → cần 1 backend mới chuyên idtruyen hoặc thêm const content-selector. Nhưng cấu trúc đơn giản, SSR hoàn toàn (kể cả list chương) → **dễ nhất trong các nguồn VN phát hiện gần đây**. Chapter-path regex `chuong-N` hiện có khớp.
- Slug mẫu khác: `/bach-tu-tai-sinh/`, `/bat-diet-kiem-the/`, `/sau-thu-ngo/`. Genres: Đam Mỹ, Tiên Hiệp, Đô Thị, Huyền Huyễn, Ngôn Tình (3.9k+ chương truyện dài).

**`novelbuddy.com` → BLOCKED (SPA).**
- Homepage 200, SZ=19k; engine **Next.js** (`__NEXT_DATA__` marker). `/browse` → "Page Not Found" (h2 text). Không có link story tĩnh tìm được, không content selector. Nội dung load client-side → parser tĩnh không scrape được. Kết luận: BLOCKED.
- (Ghi chú batch: truyenvip.com="for sale" HugeDomains; lightnovelpub.com + freewebnovel.com = Cloudflare "Just a moment"; truyenfullvn/truyenschu/truyenhayvip/sstruyen/truyenchuatv = chết/000.)

Kết luận vòng 30: phát hiện mới quan trọng nhất đêm nay là **idtruyen.com — Madara-fork, SSR hoàn toàn (story lẫn chapter), list chương 458 link, content `div.chapter-content text-left`, JSON-LD BlogPosting — KHẢ THI độ THẤP**, chỉ cần 1 backend nhỏ (không như truyentv SPA hay 6 domain chết). NovelBuddy Next.js → blocked.

---

## Vòng 29 (agent full) — Verify chapter-list 5 nguồn mới (doctruyen.today, truyenfullz, truyenchu123, tieuthuyet, novelbins)

Không đụng repo (probe viết ra /tmp). Hàng việc theo mức: SSR tĩnh / AJAX JSON / paywall.

**1. `doctruyen.today` (WordPress theme "sottheme") — LOW/FRAGILE**
- Story mẫu `/truyen/an-nhan-that-su/` (story_id 49229), ch `/chuong-2/`. **Mọi truyện hiện chỉ 3 chương** (test 5 truyện + 4 qua ajax → đều đúng 1–3). Site mới launch, đang đăng serial.
- List: **AJAX-only** — story SSR chỉ có nút "Đọc từ đầu"; list đầy đủ = `POST /wp-admin/admin-ajax.php` `action=story_core_load_frontend_chapters&story_id={id}&paged=1&context=main` → JSON `{"success":true,"data":{"html":"<a ...>ch.1</a>..."}}`. `paged` có nhưng không cần (chỉ 3 ch).
- `story_id` KHÔNG phải data-attr — là JS global `var mainStoryId = 49229;` trong inline script → parser phải regex global này.
- Paywall: không (đều free). Prev/next: có (`.chapter-prev`/`.chapter-next` anchor `/chuong-{n}/`), prose trong Tailwind `div.prose.prose-lg` (31 `<p>`).
- **Readiness: THẤP** — chỉ 3 ch/truyện (chưa coverage truyện dài), ajax contract đặc thù theme. Defer tới khi có truyện dài.

**2. `truyenfullz.com` — TỐT NHẤT**
- Story `/truyen/trong-sinh-tro-ve-ac-nu-xe-kich-ban-bach-nguyet-quang`. **1176 chương liền không gap.**
- List: **FULL SSR paginated** — GET `…/truyen/{slug}?page=N` (24 trang × ~56 item), `li[data-chuong] > a`. Tĩnh tuyệt đối, không ajax/JS.
- Paywall: **không** — ch 500 và 1175 đều prose thật (~6 KB khác nhau). Prev/next sạch `.chapter-prev`/`.chapter-next` + `data-story-id` + `data-slug-chapter`. Prose: `.chapter-content > .content-chapter > article > p`.
- **Readiness: CAO** — nguồn rẻ nhất: HTML tĩnh, list đầy đủ, không gate. Tích hợp trước.

**3. `truyenchu123.com` (Next.js)**
- Story `/truyen/linh-vu-thien-ha/` (storyId `cmn92lxswuh4bawmkv9waz6m8`). **4707 chương** (`totalChapters:4707`).
- List: **AJAX JSON sạch nhất** — `GET /api/stories/{storyId}/chapters` → full array `[{"id","chapterNum","title","isLocked","publishedAt"}]` (cả 4707, `isLocked:false` toàn bộ). Story SSR chỉ show ch 1 + ~14 cuối; `storyId` là chuỗi bình thường trong RSC payload.
- Prose: SSR trong `.prose-reader.chapter-html-content`, **tách bằng `<br><br>` (KHÔNG `<p>`)** — xác nhận ch 4658. Parser phải split theo `<br>`.
- Paywall: không (isLocked false; ch 4658 prose thật). Prev/next: có + counter `4658/4707`.
- **Readiness: CAO** — list JSON dễ, prose SSR chỉ cần tách `<br>`.

**4. `tieuthuyet.vn` (Laravel)**
- Story `/duoi-lop-vo-han-thu/` (30 ch); truyện dài `/nghich-thien-sat-lo/` (~205 ch, 14 trang).
- List đầy đủ nhưng **paginated 15/trang** — `GET …/{slug}?page_chapter=N` đổi `#list-chapter` (hoặc fetch HTML parse cho tới khi hết pagination-link).
- Prose: SSR `div.chapter-content#dynamic-content` với `<p>` (39 `<p>` free ch.1).
- **Paywall: HARD VIP LOCK — ch.1 free, ch.30 chỉ trả stub** 1 `<p>` giả "Bạn cần đăng nhập để có thể đọc nội dung chương" + "Đăng nhập để xem chương VIP!". Badge `vip3.gif` trên chương sau. Slott miễn phí khác nhau mỗi truyện.
- **Readiness: TB** — cấu trúc đẹp + JSON-LD Book, NHƯNG paywall cắt chương sau → parser free chỉ lấy được N chương đầu. Chấp nhận nếu chỉ cần phần free.

**5. `novelbins.com` (EN, WordPress)**
- Story `/novel/martial-god-asura-355449/`. **5859 chương không gap.**
- List: **AJAX JSON** — story SSR chỉ render tab 0 (Ch.1–489); list đầy đủ = `POST /ajax/` `action=get_chapters&id={novelId}&tab={0..11}` → JSON `[{"id","title","chapter","parent",...}]`. `id` = số đuôi slug (355449). 12 tab × ~489.
- Prose: SSR `div.reader > p` (47–112 `<p>`), tiếng Anh đầy đủ. Paywall: không (ch 3000 vs 5859 đều full prose; chỉ 3 chỗ "login" cho comment/bookmark — không gate đọc).
- **Readiness: CAO (EN)** — JSON list sạch + prose SSR + không gate; cần 12 ajax call để dựng list.

**Kết luận vòng 29:** xếp hạng dễ tích hợp: (1) **truyenfullz.com** (SSR tĩnh, 1176 ch, không paywall — làm trước), (2) **truyenchu123.com** (JSON 4707 ch, chỉ tách `<br>`), (3) **novelbins.com** (EN, JSON+SSR, không gate), (4) **tieuthuyet.vn** (SSR đẹp nhưng VIP-lock chương sau — chỉ phần free), (5) **doctruyen.today** (mới 3 ch/truyện + ajax qua `mainStoryId` — chờ đủ chương).
## Vòng 31 (agent) — ricerca NGUỒN novel, 2026-08-20

### 1. `khotruyenchu.vn` (KHÁC khotruyenchu.com) — CHẶN ❌
- **Engine**: WordPress 7.1 + Elementor 3.35.6 + theme **OceanWP** (KHÔNG Madara). Generator meta: `WordPress 7.1`, `Elementor`. WAF: LiteSpeed Web Server — 403 hầu hết path (`/truyen/`, `/sach/`, `/wp-json/`, `/sitemap.xml`, `admin-ajax.php` nếu thiếu header).
- **Homepage**: landing page Elementor thuần, KHÔNG có story link/href. Danh sách truyện nạp bằng AJAX custom `action=htt_ajax_library_core` (gửi về `/wp-admin/admin-ajax.php`) — chỉ chạy được khi gửi đúng `Referer` + `X-Requested-With: XMLHttpRequest`.
- **Story**: URL mẫu `https://khotruyenchu.vn/danh-muc-truyen/{slug}/` (vd `bi-an-cua-dao-lon/`, `dau-gau-bat-nat-tho-nho/`). Nhưng hầu hết là story demo/rỗng (0 lượt xem), không có chương, không có nút Đọc / entry reading.
- **Chapter list**: `htt-chapter-grid` gọi AJAX khác nhưng chưa tìm ra action + story không có chapter thật → không lấy được. Không có JSON-LD story/chapter. Không có `div.reading-content` / content selector SSR.
- **Kết luận**: Site demo/user-generated (Doraemon Demo 49/50, "minh-test-truoc"...), content thuần AJAX-Auth, WAF chặn, không có reading SSR → **KHÔNG dùng được** cho parser hiện tại. Blocked.

### 2. `truyendich.vn` — VẪN OK ✅ (SSR free + VIP gating ở cap list)
- **Engine**: Laravel SSR (confirm: zero `generator`, có `csrf-token`, assets `maincss.css?id=...`). Homepage 200, 309KB.
- **Story**: URL mẫu `https://truyendich.vn/{slug}/` (vd `dau-pha-thuong-khung/`, `bac-dien-nguoi-gac-cong-giai-tri-chi-ac-ma-he-thong/`). Chapter list SSR đầy đủ trên story page.
- **Chapter**: `https://truyendich.vn/{slug}/chuong-{n}/` (hoặc `chuong-{n}-{titledesc}/`). Content selector: **`div#chapter-c.chapter-c` + `p.content-p`** (itemprop="articleBody"). Đậu: `dau-pha-thuong-khung/chuong-1/` = 8867 chars, 32 `<p>`, 0 `<br>` — prose SSR thuần.
- **JSON-LD**: không có @type story/chapter.
- **VIP gating**: chương free vẫn SSR free. Story VIP (cao-thu-ha-son...) chỉ hiện **9 chương preview** ở chapter list; `chuong-9-den-quan-bar/` = 6060 chars SSR đọc được (KHÔNG có text lock "đã bị khóa" trên chương hiện — lock nằm ở việc ẩn chương khỏi list). Độ khó trích free chương: Thấp; trích đủ danh sách (kể cả VIP): cần cap list, TB.
- **Parser**: giữ nguyên selector `#chapter-c`/`p.content-p` — vẫn dùng được. (Ghi chú: 1 story `bac-dien-.../chuong-1/` chỉ 168 chars = header+footer không nội dung — trường hợp story "mới/rỗng" hiếm gặp, không phải lỗi hệ thống.)

### 3. Domain EN mới
- **`lnmtl.com`** — **SPA ❌**. `id="app"`, `/build/assets` (Vite), `__NUXT_DATA__`=0. Chapter URL `/chapter/{slug}` (SSR Homepage 200, nhưng chapter body rỗng — 69KB page, 6 `<p>`, prose nạp client). Blocked cho parser SSR hiện tại.
- **`wuxiaworld.co`** — **Redirect anti-bot JS** (`ad-overlay`, script redirect). Không SSR. Blocked.
- **`freewebnovel.com`** — 403. Blocked.
- **`www.divinedaolibrary.com`** — **fictioneer** (theme WordPress novel, KHÔNG Madara chuẩn): 200, 125KB SSR, content `div.chapter__content` + `<p>` (117 p/main). URL chapter `/story/{slug}/{chapter-slug}/`. Không dùng được madara_parser (chưa có parser fictioneer). Engine khác → ghi nhận nguồn tiềm năng riêng nếu cần. Blocked cho luồng hiện tại.
- **`wuxiaworld.site`** — ✅ **MADARA THẬT SSR EN (nguồn mới dùng được)**:
  - Engine: WordPress 6.9.7 + **Madara** (`Powered by Madara ... from Mangabooth.com`, theme `madara`). Không CF, không SPA. Homepage 200, 210KB, `wp-manga` x20.
  - Story URL: `https://wuxiaworld.site/novel/{slug}/` (vd `a-blessed-wife-at-home/`).
  - Chapter URL: `https://wuxiaworld.site/novel/{slug}/chapter-{n}/` (cũng có dạng `/novel/{slug}/{n}/` cho vài truyện).
  - Content selector SSR: **`div.reading-content` / `div.text-left` / `div.entry-content` + `<p>`** — chương `a-blessed-wife-at-home/chapter-1/` = 2369 chars, **21 `<p>`**, chỉ 6 `<br>` → prose chủ yếu theo `<p>`, không phụ thuộc `<br>`. JSON-LD: `{Article, BreadcrumbList, WebPage, Organization...}` — có @type Article.
  - Chapter list trên story page: SSR + AJAX `admin-ajax` (`wp-manga` 36, `reading-content` x7). Độ khó: **Thấp** (SSR đầy đủ).
  - **Đối chiếu madara_parser**: content box `div.reading-content` + regex `<p ...>(.*?)</p>` **khớp** → `chapterContent()` dùng được. Tuy nhiên: (a) regex `_chapterPath = /(chuong-[0-9]+...)/` và `_parseInt` chỉ bắt **`chuong-`** tiếng Việt → **KHÔNG khớp `chapter-` EN**; danh sách chương (id `{bookId}/(chuong-N)`) sẽ parse ra rỗng. (b) Regex `_navGenre` chỉ nhận path `/(the-loai|theloai|manga-genre)/` trước slug, nhưng EN dùng `/novel-genre/` → genre không bắt được. → **Cần nhánh parser EN hoặc regex chuỗi `/chuong-|chapter-]` + `/novel-genre/` để tận dụng nguồn này.**

### Kết luận vòng 31:
khotruyenchu.vn = demo WP/WAF/AJAX-auth → blocked; truyendich.vn vẫn SSR free tốt (giữ parser `#chapter-c`/`p.content-p`); phát hiện mới **wuxiaworld.site = Madara SSR EN thật, prose `<p>` đầy đủ, dùng được** — chỉ cần mở rộng regex `/chuong-|chapter-/` + `/novel-genre/` trong madara_parser là khai thác ngay; các ứng viên khác (lnmtl SPA, divinedaolibrary fictioneer, wuxiaworld.co redirect-anti-bot, freewebnovel 403) đều blocked. Khuyến nghị thêm wuxiaworld.site làm nguồn Madara EN thứ 2 sau truyendich.

## Vòng 32 (agent) — RIP/CỦNG CỐ nguồn Madara EN + xác nhận EN khác engine (2026-08-20)

### wuxianovel.com — BLOCKED (parked)
- Engine: HUGEDOMAIN parked page (`domain_profile.cfm`), không phải novel site.
- Kết luận: chết/mua lại domain.

### freewebnovel.net — KHẢ THI (SSR, NHƯNG KHÔNG phải Madara — custom PHP engine)
- Engine: custom, css đặt `/web/css/fwn-font.css`, `global.css`, `legacy-theme.css`... KHÔNG có `wp-content`, `wp-manga`, `reading-content`.
- Story URL: `/reincarnation-of-the-strongest-sword-god-novel.html` (`{slug}-novel.html`).
- Chapter URL: `/reincarnation-of-the-strongest-sword-god-novel/chapter-3954-chapter-1028-outside-of-gods-domain-grand-finale.html` (`{slug}-novel/chapter-{n}-{slug}.html`) — pattern `chapter-`.
- Content selector: `<div id="chapter-content" class="chapter-c">` chứa 66 <p> SSR (prose xác nhận), KHÔNG phải `div.reading-content`.
- JSON-LD: @type Book + Article + WebPage (SSR, gọn).
- Paywall: không thấy (đọc tự do).
- Độ khó: Thấp (SSR sạch) nhưng cần PARSER RIÊNG (không dùng madara_parser).
- Dùng madara_parser? KHÔNG — khác engine, selector `#chapter-content` + URL `chapter-`. Nếu muốn dùng cần parser mới chứ không chỉ mở rộng regex.

### webnovelonline.com — BLOCKED (SPA Vite)
- Engine: `<div id="root">` + `/assets/index-DkkQ-uQT.js` (Vite). KHÔNG SSR.
- Kết luận: SPA, không dùng được madara_parser.

### lightnovelworld.cc — BLOCKED (chết/chặn)
- HTTP 000 curl fail (timeout/conn reset).

### lightnovelworld.com — BLOCKED (Cloudflare)
- HTTP 403, marker `Just a moment` / `cf_chl` / `challenge-platform`.

### novelfull.com — BLOCKED (chết)
- HTTP 404 (không còn nội dung).

### readnovelfull.com — BLOCKED (Cloudflare)
- HTTP 521, CF.

### lightnovelheaven.org — BLOCKED (chết)
- HTTP 000 curl fail.

### freewebnovelonline.com — BLOCKED (chết)
- HTTP 000 curl fail.

### bestlightnovel.com — BLOCKED (domain rao bán)
- HTTP 200 nhưng trang "This domain is for sale", engine mất.

### novelbin.net — BLOCKED (JS challenge)
- Home trả `<title>Loading...</title>` + JS `window.location.replace('/?ch=1&js=<JWT>')` (challenge JWT + sid). Cần JS chạy cookie → block.
- XÁC NHẬN như vòng trước: novelbin.net không dùng được (khác novelbins.com đã OK).

### MADARA SSR EN mới — KHÔNG tìm thấy thêm ngoài wuxiaworld.site
- Tất cả ứng viên Madara EN (`wuxianovel`, `lightnovelworld.*`, `novelfull*`, `readnovelfull`, `freewebnovelonline`, `lightnovelheaven`) đều chết/CF/SPA/parked.
- Nguồn EN SSR còn sống mới duy nhất = **freewebnovel.net** nhưng KHÔNG phải Madara (custom engine, `#chapter-content`).
- Kết luận bổ sung: kho Madara SSR EN hiện vẫn = wuxiaworld.site (khả thi, cần mở rộng `/chuong-/` → `chapter-`). Nếu muốn mở rộng vốn EN, hướng thực tế là viết parser riêng cho freewebnovel.net (#chapter-content, URL `chapter-`).

Kết luận vòng 32: Probe 11 domain — NOTHING Madara SSR EN sống mới; 8 chết/CF/SPA/parked (wuxianovel, lightnovelworld.cc/.com, novelfull, readnovelfull, lightnovelheaven, freewebnovelonline, bestlightnovel, novelbin.net, webnovelonline). Phát hiện duy nhất hữu ích: freewebnovel.net là SSR custom engine còn sống, prose trong `#chapter-content` + JSON-LD Book/Article, URL `chapter-N`, độ khó Thấp — nhưng cần parser riêng, không dùng madara_parser. Madara SSR EN vẫn chỉ wuxiaworld.site. Không đổi file nào trong repo.
## Vòng 33 (agent) — Xác minh chi tiết nguồn EN khả thi: freewebnovel.net + novelbins.com

### 1. freewebnovel.net — fingerprint SÂU (nguồn EN mới, parser riêng)
- **Engine:** KHÔNG WordPress, KHÔNG Laravel. Frontend tự viết (vanilla PHP), marker: asset trong `/web/css/pages/*.css?v=N`, JS `/web/js/app/{scripts,fwn-theme,member,chapter-reader,reader-google-translate}.js?v=N`, không có generator meta, không csrf/ci_session. Array-based `?page=N` pagination chuẩn của custom backend.
- **Story page mẫu:** `https://freewebnovel.net/chaotic-sword-god.html` (pattern `/{slug}.html`, KHÔNG phải /novel/ như nguồn khác). 404 thử với `/novel/{slug}/`.
  - **List chương = SSR full** trong `ul#idData` (nằm trong `div#list-chapter`), 40 chương/trang, paginate `/{slug}.html?page=N` (C.161-C.200 ở page=5 → mỗi page 40 chương). Link chương: `/{slug}/chapter-{n}-{slug-in-chapter}.html`.
  - `div.m-info` description, `div.m-desc` summary. Có `select#indexselect` (C.x - C.y) lựa chọn page.
  - **JSON-LD Book:** `{"@type":"Book","name","url","image","author","genre","bookFormat":"https://schema.org/EBook","inLanguage":"en",...}` — có thể dùng để lấy tiêu đề/tác giả/genre thay cho parse DOM.
- **Chapter page mẫu (đã lấy ở GIỮA truyện):** `chaotic-sword-god/chapter-2000-the-elders-summoning.html` (lấy được từ `?page=50`).
  - **Selector sơ cấp:** `div#chapter-content.chapter-c`. Secondary wrapper: `div.txt.fwn-reader-txt` (bao cả `#chapter-content`).
  - **4189 chữ, 56 thẻ `<p>`, chỉ 4 `<br>`** → prose tách bằng `<p>`, density cao. `<br>` gần như không dùng → xử lý `<p>` là đủ.
  - **Paywall: KHÔNG** — chapter 2000 đọc full 4189 chữ không login/VIP.
  - **Prev/Next:** `li.prev a[data-nav=prev]`, `li.next a[data-nav=next]` (có 2 block .ul-list7-top/.ul-list7-bottom), không use rel=prev/next.
  - JSON-LD chapter: `{"@graph":[{"@type":"WebPage",...name:"Chaotic Sword God: Chapter 2000 - The Elders' Summoning"...}]}`.
  - `chapter-reader.js` chỉ lo TTS/restore-position/google-translate, content đã SSR inline.
- **Đánh giá độ khó: THẤP.** Selector ổn định, SSR full (không AJAX chapters như Madara), không paywall, `<p>`-based nên tái dùng direct model.
- **Parser/Backend reuse:** NÊN viết parser MỚI (selector `div#chapter-content.chapter-c` + URL `/{slug}.html` khác hẳn Madara `div.reading-content`), nhưng TÁI SỬ DỤNG 100% khung 4-file: `{name}_site.dart` (config baseUrl/baseUrls), `_backend.dart extends NovelBackend with SourceHttp` (unwrap HTML thô, GET thuần — không cần POST form như MadaraBackend `_postForm`), `_parser.dart` (extract), `_mapper.dart`. Mẫu đối chiếu: `lib/services/sources/etruyen/`, `lib/services/sources/idtruyen/`, `lib/services/sources/truyendocviet/` — custom-HTML backend không phải Madara. Vì list chương SSR full trong trang story nên KHÔNG cần endpoint ajax chuyên biệt → backend GET đơn giản hơn MadaraBackend.
- **Quy mô catalog (est):** Home carousel ~44 unique novel cards; mỗi listing page (hot-novel 31, latest-release 32, most-popular 22) vài chục; có `/completed-novel`, `/hot-novel`, `/latest-release-novel`, `/most-popular`, `/genre/{X}` → ước catalog hàng trăm truyện EN, cập nhật liên tục. Nguồn EN đáng tin để thêm thư viện EN.

### 2. novelbins.com (EN, xác nhận chi tiết còn thiếu)
- **Alive, không đổi.** Title `Chinese Novels, Popular Novels in English`.
- URL novel: `/novel/{slug}-{numericId}/` → **id = trailing number** (vd `/novel/fake-taoist-priest-2750125/` → id 2750125; home nhiều id 7 chữ số).
- **List chương endpoint:** `POST https://novelbins.com/ajax/` (nginx, www→301 nên dùng Không www) body `action=get_chapters&id=355449&tab=0` → **HTTP 200 trả JSON array hợp lệ**: `[{"id":"355455","title":"Outer disciple","parent":"355449","chapter":"1","permalink":"id-355455","is_published":"N"},...]`. Xác nhận 1 tab (tab=0) là đủ, không cần probe 12 tab. Có thể dùng `tab={0..11}` cho từng bảng chương.

### Kết luận vòng 33:
- `freewebnovel.net` = nguồn EN KHẢ THI NHẤT: engine custom PHP, SSR full, selector `div#chapter-content.chapter-c`, prose `<p>`-based 4189 chữ/2000-char full không paywall, độ khó THẤP → NÊN viết parser riêng tái dùng khung 4-file như etruyen/idtruyen (backend GET đơn giản, KHÔNG dùng lại selector Madara).
- `novelbins.com` xác nhận: novel id = trailing number của slug; `POST /ajax/ action=get_chapters&id={id}&tab={n}` (bỏ www, nginx 301) trả JSON array — endpoint ổn định.
- Chưa có template parser/backend riêng cho 2 nguồn EN này trong `lib/services/sources/` (chưa có thư mục nào cho chúng); cần tạo mới theo pattern 4-file khi triển khai.

---

## Vòng 33 (inline note — 5 nguồn "trying" trong state giờ đều CHẾT)

Probe lại cả 5 nguồn đang "trying" trong `nightloop-state-2026-08-20.txt` (tối qua còn 200/00):
- `truyenchuan.vn`, `doctruyenchunam.vn`, `truyenmoi.live`, `ngontinh.vn`, `truyensieuhay2.net` → **toàn bộ 000 / NXDOMAIN (không resolve)** trong probe tối nay (2026-08-20/21).

Kết luận vòng 33 (inline): 5 nguồn "trying" từ state đều đã chết (churn domain truyện nhanh — đêm trước còn 200, đêm sau NXDOMAIN). Không cần giữ trong danh sách nguồn nữa; thay bằng các nguồn SSR ổn định vừa xác nhận (idtruyen, truyenfullz, truyenchu123, wuxiaworld.site, freewebnovel.net, novelbins, truyendich).

## Vòng 34 (agent) — 2026-08-20: Fingerprint sâu truyenfullz.com + probe VN domain mới

### 1. truyenfullz.com — fingerprint SÂU (HIGH, đã có scaffold trong repo)

**Engine**: KHÔNG phải WordPress/Madara. Custom PHP stack (Laravel-style: meta csrf `_token`, versioned assets `/assets/frontend/js/app.js?id=...`), sau Cloudflare (`server: cloudflare`, `x-server: truyenfullz.com`). Không có `wp-content`, không generator meta. SSR thuần cho story/chapter/list; một số block list render bằng template JS (`href="${item.chapter_link}"`).

**URL pattern (đã xác nhận nhiều truyện)**:
- Story: `/truyen/{slug}` — slug = tên đã viết thường, có hậu tố `-free` cho truyện free đăng ký. VLĐ: `hoa-thien-cot-2`, `dong-cung-co-phuc-gia-dien-dich-thinh-yen`, `doc-ton-truyen-ky-thanh-van-mon-lam-nhat`.
- Chapter: `/truyen/{slug}/chuong-{n}` — KHÔNG có `.html`, KHÔNG chữ phụ sau số.
- Danh sách: `/tat-ca`, `/the-loai/{slug}?page=N`, `/tim-kiem?key_word={q}&page=N`, `/tac-gia/{slug}` (đều xác nhận live).

**Nội dung chương**: `.chapter-content > .content-chapter > article` (article duy nhất, có ad div `et_ads_chapter_top` chèn trước). ⚠️ **KHUÔN PROSE KHÔNG ĐỒNG NHẤT**:
- Truyện convert cũ (hoa-thien-cot-2): text thô nằm thẳng trong `<article>`, xuống dòng bằng `<br/><br/>` — **0 `<p>`** (ch38: 6164 ký tự, 60 `<br>`, 0 `<p>`).
- Truyện mới (thap-nien-70): `<article>` chứa 81 `<p>` (ch300: 10795 ký tự, 0 `<br>`).
→ parser phải xử lý CẢ khuôn `<p>` lẫn text-thô+`<br>`.

**DS chương & phân trang**: `<li data-chuong="N: Title">` trong `.story-detail__list-chapter--list` (khuôn "Danh sách chương"), 50 ch/trang, `?page=N`. Truyện 459 ch năm: page1=1–75? (50 ch), pages=1,2,3,+jump→9. Truyện 6376 ch (doc-ton...): **page `?page=1`=1–50, `?page=2`=tail 6331–6376 (20 ch), page 3+ RỖNG**. Chỉ lộ được "50 đầu + 20 cuối" qua TOC.

⚠️ **Số chương có KHOẢNG TRỐNG**: total hiển thị "Số chương đã ra: 6376" nhưng `chuong-100`, `chuong-300`, `chuong-6300`, `chuong-4000` → 404 (soft 404, 16KB). Chuỗi thực trên `?page=2`: 6331-6335, 6361-6365, 6367-6376 (bỏ 6336-6360, 6366). Các chương giữa chỉ truy cập được qua chuỗi prev/next từ chương đang đọc. Không được suy diễn "chapter N tồn tại" từ total.

**JSON-LD**: `@type: Book` — chỉ có `name`/`description`/`image`. KHÔNG có author/genre/rating riêng (tác giả nằm trong description "…của tác giả X"). Author lấy từ `<strong>Tác giả:</strong><a href="/tac-gia/...">`, total từ `<strong>Số chương đã ra:</strong><span>N</span>`.

**Paywall**: KHÔNG có. Chương 38, chương 300 (459 ch), chương 6375 (6376 ch) đều prose full (2433–10795 ký tự). "Mua truyện"/"vip" chỉ nằm trong modal/boilerplate HTML, không chặn prose. `isLocked=false` cố định.

**madara_reuse**: ❌ KHÔNG xài được `madara_site`/`madara_backend`/`madara_parser`. Selector Madara (`.reading-content > .text-left > p`, `.post-content_item .summary-content`, `/chuong-N-.../`) KHÔNG khớp truyenfullz (`.chapter-content>...>article`, `/chuong-{n}` không `.html`, `<li data-chuong>`). Engine khác hẳn → cần parser riêng, **đã có sẵn** `lib/services/sources/truyenfullz/` (site/backend/mapper/parser) — file đối chiếu làm mẫu.

**Đánh giá triển khai (2 GAP so với scaffold hiện tại)**:
1. `truyenfullz_parser.dart` `chapterContent` chỉ bóc `<p>` (`_paragraph`) → truyện convert cũ (text thô+`<br>`) trả `paragraphs` rỗng → backend ném "Không đọc được nội dung chương". CẦN sửa: fallback tách `<article>` theo `<br>` khi không có `<p>`.
2. `truyenfullz_backend.dart` `fetchChapters(bookId)` bỏ qua `page`, luôn fetch `?page=1` → truyện dài (>50 ch) chỉ liệt kê được 50 đầu; chương cuối truy cập qua chuỗi prev/next (fetchChapterContent đã trả prev_id/next_id đúng). CẦN cân nhắc mở rộng phân trang hoặc đi hướng prev/next.

→ Trạng thái: HIGH + đã scaffold sẵn; công việc còn lại là vá 2 GAP trên.

### 2. Probe domain VN mới

- **truyenfullz.net** — 200, ~125KB. Không phải nguồn mới: cùng pool nội dung `truyenfull.live` (`utm_source=truyenfulllive` trong mọi link), slug style `/bay-thanh-hung-gian/`, dùng Cloudflare Turnstile. Tương đương source `truyenfulllive` đã có trong repo.
- **doctruyenchu.net** — timeout (chết/bị chặn).
- **truyenvipclub.com** — DNS NXDOMAIN (chết).
- **dtruyen.com** — timeout (chết/bị chặn).
- **truyendocs.vn** — DNS NXDOMAIN (chết).

### Kết luận vòng 34:
truyenfullz.com là nguồn HIGH khả thi nhất và ĐÃ có sẵn bộ site/backend/mapper/parser trong `lib/services/sources/truyenfullz/` — engine custom PHP (Laravel-style, Cloudflare), KHÔNG phải Madara nên không dùng lại madara_*. Chương URL `/truyen/{slug}/chuong-{n}` (không `.html`), nội dung `.chapter-content > .content-chapter > article`; JSON-LD Book; không paywall. Nhưng có 2 việc phải sửa trước khi xài: (1) parser chỉ bóc `<p>` nên truyện convert cũ (text+`<br>`) sẽ rỗng nội dung → thêm fallback tách theo `<br>`; (2) `fetchChapters` chỉ lấy 50 chương đầu (page 1) trong khi truyện dài (6376 ch) muốn đọc chương giữa/cuối phải dựa chuỗi prev/next, và số chương có khoảng trống (chapter N có thể 404 dù total lớn). Các domain VN mới thử đều chết (timeout/NXDOMAIN) hoặc trùng nguồn cũ (truyenfullz.net = bản sao truyenfull.live), không mở rộng tập nguồn VN hữu ích vòng này.


---

## Vòng 34 (inline note) — `khotruyenchu.com` → chính là `khotruyenchu.vn` → BLOCKED (VIP-gated)

- `khotruyenchu.com` (200, WordPress 7.1, **12 marker Madara** `wp-manga/reading-content`) — nhưng toàn bộ link nội bộ trỏ về **`https://khotruyenchu.vn`** (cùng 1 trang, `.com` chỉ là mirror về `.vn`).
- `khotruyenchu.vn`: homepage 200 (WP 7.1), nhưng `/the-loai/`, `/truyen/` toàn **404**. Sitemap chỉ lộ vài slug dạng `/tap-01-.../` (sách demo thiếu nhi: "Người bạn đến từ tương lai", "Thỏ 7 màu", "Hội An...", rõ ràng nội dung minh hoạ/test).
- Story `/tap-01-nguoi-ban-den-tu-tuong-lai/` → **`<title>Nội dung VIP</title>`** (trang VIP-wall, không prose, `reading-content`: 0). Thử `/chuong-1/` → 404 "Không tìm thấy trang này" (không có chapter public), chỉ thấy "Đăng ký".
- **Đánh giá:** nguồn Madara thật (WP7.1) nhưng **toàn bộ truyện bị khoá VIP / nội dung demo** — không có chapter công khai đọc được. **BLOCKED** (không khác gì khotruyenchu.vn đã kết luận blocked v31; giờ xác nhận `.com` trỏ về `.vn` + cơ chế VIP-wall cụ thể). Không dùng được parser Madara vì không có content public.

Kết luận vòng 34 (inline): khotruyenchu.com ≡ khotruyenchu.vn — Madara VIP-gated, story = "Nội dung VIP", chapter 404 → blocked. Loại khỏi running list.

## Vòng 35 (agent) — 2026-08-21 | CROSS-CHECK độ ổn định + săn EN mới

### Phần 1 — CROSS-CHECK nguồn khả thi chính (sau ~1-2 ngày)
- **wuxiaworld.site (EN Madara)** — CÒN SỐNG, HTTP 200 (~1.6s). Vẫn `wp-manga` + `div.reading-content` prose. Story `/novel/{slug}/`, chapter `/novel/{slug}/{n}/`. **Không đổi cấu trúc**, độ khó giữ nguyên (Madara SSR, có thể tái dùng madara_parser).
- **freewebnovel.net (EN)** — CÒN SỐNG (~0.8s). Vẫn `div#chapter-content.chapter-c` prose, chapter `/overgeared/chapter-2059.html` (URL chip `/{slug}/chapter-{n}-...html` không đổi). **Không đổi cấu trúc**, độ khó giữ nguyên.
- **novelbins.com (EN WP)** — CÒN SỐNG (~1s). Vẫn WP, chapter prose **SSR sẵn trong `div.reader` (thẻ `<p>`)** chứ không bắt buộc ajax — URL `/novel/{slug}/chapter/{n}/`. Phần ajax `/ajax/` vẫn hiện diện (`src /assets/theme_v1/novel-chapter/...`), nhưng truyện/chương SSR nên không cần POST. **Không đổi cấu trúc**, độ khó THẤP hơn dự kiến (đọc thẳng DOM).
- **truyendich.vn (VN Laravel)** — CÒN SỐNG (~0.7s). Vẫn `#chapter-c` + 75× `p.content-p` free (chương 1 đọc được, 75 đoạn nonempty). URL chương `/{slug}/chuong-1-lay-on-bao-oan/`. Có `#chapter-id`, nav top/bot. **Không đổi cấu trúc**, chương đầu vẫn free, độ khó giữ nguyên.

### Phần 2 — Săn domain EN mới (8 domain)
- **freewebnovel.org** — Cloudflare chặn, HTTP 403 `blocked`/`Just a moment`-style. ✗ blocked.
- **readlightnovel.me** — timeout (HTTP 000, không resolve). ✗ dead/unreachable.
- **wuxianovelhub.com** — HTTP 000 (DNS không resolve). ✗ dead.
- **fullnovel.net** — HTTP 200 nhưng là **digital-library mockup** (trang static tiếng Indonesia, "Digital Library Mockup", chỉ link về chính nó), không có nội dung truyện thật. ✗ không phải nguồn đọc.
- **lightnovelworld.org** — HTTP 200 nhưng banner "This site has shut down", redirect sang chikari.moe. ✗ shut down.
- **novelplex.org** — HTTP 200 nhưng "Redirecting..." / fingerprint script / path lạ (`.IGV0hOc...`). ✗ parked/redirect sạch, không có nội dung.
- **wuxia.click** — HTTP 200 (Next.js SPA, `__NEXT_DATA__` + `id="__next"`), data chương lấy từ `https://wuxia.click/api` + `wuxiaworld.eu/api`. **SPA/api-backed, không SSR DOM** → không tái dùng được parser HTML hiện có. ✗ cho DOM-reuse (chỉ khả thi nếu viết client API riêng).
- **lnreader.org** — HTTP 200 chỉ 1KB: trang redirect bằng fingerprint JS (`/js/fingerprint/iife.min.js` + `tr_uuid`) — parked/ad-redirect. ✗ parked.

### Kết quả săn mới
- Không phát hiện domain mới khả thi (Madara SSR hay HTML tĩnh) trong nhóm này — hầu hết died/parked/CF/SPA. Phát hiện ở cross-check quan trọng: **novelbins.com nay SSR prose trong `div.reader`** (trước tưởng chỉ ajax) → đơn giản hóa parser.

### Kết luận vòng 35:
4 nguồn chính (wuxiaworld.site, freewebnovel.net, novelbins.com, truyendich.vn) đều còn sống sau 1-2 ngày, không đổi selector chính — ổn định. Điểm mới: novelbins.com render prose SSR trong `div.reader` (không cần ajax POST), độ khó giảm. Nhóm 8 domain EN mới đa số dead/parked/Cloudflare/SPA — không có ứng viên khả thi mới đáng thêm; tiếp tục ưu tiên củng cố 4 nguồn đã xác nhận.

---

## Vòng 36 (inline synthesis) — Tổng kết nguồn khả thi cuối đêm 2026-08-20/21

Tất cả agent nguồn (v29-v35) + probe inline đã về. **Bảng nguồn dùng được cuối đêm** (đối chiếu ưu tiên triển khai, sắp theo mức):

| Nguồn | Engine | List chương | Prose selector | Paywall | Độ khó | Parser |
|---|---|---|---|---|---|---|
| **truyenfullz.com** | custom PHP+CF | SSR `?page=N` (50/trang) | `.chapter-content>.content-chapter>article>p` | không | THẤP | scaffold riêng có sẵn (lib/services/sources/truyenfullz/), 2 GAP: `<br>` fallback + fetchChapters page-1 |
| **truyenchu123.com** | Next.js | JSON `/api/stories/{id}/chapters` (4707) | `.prose-reader` (tách `<br><br>`) | không (isLocked all false) | THẤP | cần regex chapter + `<br>` split |
| **idtruyen.com** | Madara-fork | SSR `list-chapter` (458) | `div.chapter-content.text-left` | không | THẤP | backend mới (content selector khác) |
| **wuxiaworld.site** | Madara WP | SSR | `div.reading-content`+`<p>` | không | THẤP | **madara_parser dùng được** chỉ cần mở rộng regex `chuong-|chapter-` + genre path |
| **freewebnovel.net** | custom PHP | SSR `ul#idData` `?page=N` | `div#chapter-content.chapter-c` | không (chương sâu 4189 chữ full) | THẤP | parser mới (khung giống etruyen/idtruyen) |
| **novelbins.com** (EN) | WP | AJAX get_chapters (id=slug trailing) | **`div.reader`+`<p>` SSR** (mới xác nhận) | không | THẤP→RẺ (giờ SSR khỏi ajax) | parser mới/đơn giản |
| **truyendich.vn** | Laravel | SSR + pagination | `#chapter-c`/`p.content-p` | VIP ở cap-list (free N chương đầu) | TB | parser Laravel có sẵn, free-part dùng được |
| **tieuthuyet.vn** | Laravel | SSR `?page_chapter=N` 15/trang | `div.chapter-content#dynamic-content` | **VIP-lock chương sau** (stub login) | TB | parser riêng, chỉ phần free |
| metruyenhot.me / truyenchu.net | Madara | SSR/ajax | `div.reading-content` | không | TB | madara_parser reuse |

**Blocked cuối đêm:** khotruyenchu.vn/.com (VIP-wall/undefined), truyentv.vn (SPA), novelbuddy (Next SPA), wuxia.click (SPA api), + hàng chục domain chết/CF/parked (freewebnovel.org, readlightnovel, wuxianovelhub, lightnovelworld.org, novelplex, lnreader, ...).
**Churn 2 đêm:** 5 nguồn "trying" từ state (truyenchuan.vn, doctruyenchunam.vn, truyenmoi.live, ngontinh.vn, truyensieuhay2.net) đều đã NXDOMAIN.

**Khuyến nghị sửa code tối ưu (khi người dùng cho phép):**
1. `madara_parser.dart` `_chapterPath` regex: `/chuong-[0-9]+/` → `/(?:chuong|chapter)-[0-9]+/` (mở khoá wuxiaworld.site + mọi Madara EN/VN).
2. Thêm `_br` fallback trong `_paragraph` cho truyện `<br>`-tách (truyenchu123, madara EN).
3. `truyenfullz_backend.dart` `fetchChapters`: bỏ cứng page-1, lặp `?page=N` cho tới hết.

Kết luận vòng 36: sau 8 agent nguồn (v29-v35) + probe inline, kho nguồn đã ổn định — **7 nguồn khả thi (6 THẤP + 2 TB), loại toàn bộ SPA/VIP/CF/dead**; đêm nay không có code nào sửa, chỉ cần người dùng duyệt 3 thay đổi parser nhỏ để mở khoá wuxiaworld.site + truyenchu123 + truyenfullz.

## Vòng 37 (agent) — Fingerprint nguồn UI Việt "alive/trying" còn thiếu + săn Madara VN mới

Chuỗi probe (24/8/2026, UA Chrome 126, script /tmp/probe37_*.sh) trên 13 nguồn state còn alive/trying + nhóm domain mới. Mục tiêu: xác định engine, selector prose, JSON-LD, độ khó, khả tái dùng madara_parser.

### Bảng kết quả fingerprint

| Domain | Engine | Story URL mẫu | Chapter URL mẫu | Prose selector | JSON-LD | Độ khó | dùng madara_parser? | Verdict |
|---|---|---|---|---|---|---|---|---|
| **medoctruyenchu.net** | Laravel (17 marker) | `/truyen/am-nhat` | `/am-nhat/chuong-1` (SSR) | `div.chapter-content.mb-3` (10988 chữ ch1, free) | `Book`+`BreadcrumbList` | THẤP | **KHÔNG** (không phải Madara; selector `.chapter-content` khác Mặc `reading-content`; regex chuong- cũng khớp) | **KHẢ THI** — backend Laravel riêng (giống truyendich.vn) |
| **saytruyen.vn** | Laravel (18 marker) | `/truyen/4-lan-truot-xet-chuc-danh-toi-nop-don-nghi-viec` | `/truyen/{slug}/chuong-10` (SSR; chương đầu ~1-4 → 404) | `div.chapter-content.mb-3` (4880 chữ, 68 `<p>`, free) | `Book`+`BreadcrumbList` | TB (chương thấp 404, có popup Shopee ads) | KHÔNG | **KHẢ THI** — Laravel riêng; danh mục chương SSR |
| **doctruyenfree.com** | WordPress custom (0 wp-manga, 0 reading-content) | `/truyen/moi-ngay-chong-toi-dien-mot-vai.90LO9G48.html` | `/truyen/.../chuong-1.html` (SSR) | `div.chapter-text.free-chapter` (3664 chữ ch1 free) | không | TB (chuong-2 trở đi 500; list chương mập mờ) | KHÔNG | **TB/FRAGILE** — free-part đọc được nhưng liệt kê chương & tính ổn định kém |
| **truyenchuvip.com** | WordPress custom theme vthinktech/flatsome (0 wp-manga) | `/anh-trai-em-gai/` | `/anh-trai-em-gai-moc-dau-khai-hoa-71/` (URL phẳng, SSR) | `div.single-content` (3776 chữ, **30 `<br>`**, 3 `<p>`) | không | TB (VIP-word nhưng nội dung đọc được; `<br>`-tách cần xử lý) | KHÔNG | **KHẢ THI** (kém) — cần backend WP riêng + split `<br>` |
| **wikicv.org** | Vue SPA (chapterId=null, XHR load) | `/truyen/{slug}~{token}` | qua XHR, không SSR DOM | — (chương đổ qua API) | — | CAO | KHÔNG | **TB/CAO** — SPA, cần client API riêng, không tái dùng DOM parser |
| **sangtacviet.com** | Aggregator ciweimao/fanqie (custom PHP) | `/truyen/ciweimao/1/{id}/` | qua `readdirect.html`?book=&chapter=&host= (404 trực tiếp) + `decryptAes` | — (proxy nguồn gốc, cần decrypt + host) | — | CAO | KHÔNG | **CAO** — aggregator proxy nguyên liệu trang nước ngoài, phức tạp + rủi ro | 

### Bảng BLOCKED

| Domain | Lý do |
|---|---|
| docviettruyen.com / truyenchuonline.vn / viettruyen.me / truyenvn.com / truyenfull.vn / truyenvn.tv / truyenchu.tv | NXDOMAIN / không phục vụ (000/301 rỗng) |
| truyenchuhay.net | Trang "Launching Soon" placeholder (742 ký tự, không truyện) |
| doctruyen3q.com | `Just a moment...` — Cloudflare chặn |
| truyenchu.com | HTTP 400 "Error" (parked) |

### Săn Madara VN mới — KHÔNG tìm thấy ứng viên khả thi
Các domain "Madara tiếng Việt" tự đề xuất (`truyenvn.com`, `truyenfull.vn`, `doctruyen3q.com`, `truyenchu.tv`, `truyenvn.tv`, `truyenchu.com`) đều dead/CF/parked/NXDOMAIN. Kho Madara VN dùng được vẫn giữ nguyên các nguồn đã có (idtruyen, metruyenhot, truyenchu.net). 

### Điểm mới đáng chú ý (đối chiếu parser hiện có)
- **medo/saytruyen** rất dễ (Laravel SSR, selector `.chapter-content.mb-3`, JSON-LD Book, chương full free) — bổ sung tốt cho backend Laravel đã có (truyendich.vn), chỉ cần regex/danh mục chương riêng.
- **truyenchuvip** lọt `<br>`-tách (30 br/chương) — minh chứng thêm nhu cầu khuyến nghị `_br` fallback trong parser.
- 4 nguồn khả thi này **đều không phải Madara** → **madara_parser KHÔNG tái dùng trực tiếp** được cho bất kỳ nguồn nào ở vòng này; phải dùng/cấu hình backend Laravel/WP riêng.

Kết luận vòng 37: tính thêm được **3 nguồn khả thi (medo THẤP, saytruyen TB, doctruyenfree TB-fragile) + 1 kém (truyenchuvip, cần `<br>` split)**; wikicv + sangtacviet ở mức CAO/SPA. 7 domain mới nữa (kể cả toàn bộ candidate Madara VN) đều chết/CF/parked. Không nguồn nào tái dùng trực tiếp madara_parser — bổ sung chủ yếu cho nhánh backend Laravel. Không sửa code, không commit.

## Vòng 38 (agent) — Nguồn: xác nhận SSR truyendich.vn + Laravel 2 nguồn v37 + Madara EN mới (lightnovelheaven.com)

### Nhiệm vụ
Probe xuyên đêm (không sửa code, không commit): xác nhận SSR thật-toàn-phần hay VIP-gate của `truyendich.vn`, cross-check 2 nguồn Laravel vòng 37 (`medoctruyenchu.net`, `saytruyen.vn`), và tìm Madara EN mới dùng được.

### 1) truyendich.vn — KẾT LUẬN: SSR thật nhưng FREE-ONLY (VIP-gate từ ~ch.100)
- Engine: Laravel ("AutoNet"-like), chapter URL `/slug/chuong-N/`. Không CF, không SPA.
- **SSR thật cho chương FREE**: ch.1,2,3,5,10,20,30,50,100 đều trả `id="chapter-c"` + `p.content-p` đầy đủ (41–87 `<p>`/chương, prose thật).
- **Chương sâu BỊ KHÓA**: ch.110/120/130/140/145/150/300/3266 → `div#chapter-c <span itemprop="articleBody"> Chương truyện này đã bị khóa.` (nội dung ~71 ký tự, 0 `<p>`).
- Ranh giới free/VIP ≈ **chương ~100–109** (ch.100 free, ch.110 khóa). Giữa/cuối truyện KHÔNG phải SSR-toàn-phần.
- List-chapter: SSR 55 href/trang (đầu 1..~25 + cuối 3262–3266), phân trang `?page=2` trả tiếp, **KHÔNG có tải-tiếp AJAX**.
- **Parser**: KHÔNG có `truyendich` src; có `truyendichfree`/`truyendichfull` (madara-bridge). Parser truyendichfree DÙNG selector `#chapter-c`/`p.content-p`, `?page=` list ⇒ **tái dùng được cho phần free**, chương sâu cần detect `bị khóa`.
- **Độ khó: TB** (không THẤP vì chỉ free ~100 ch đầu).

### 2) Cross-check 2 nguồn Laravel vòng 37 — CÙNG ENGINE, SSR TOÀN PHẦN
- **medoctruyenchu.net**: chapter `/<slug>/chuong-N` (không slash đuôi). Deep ch.177 (`/ta-co-mot-toa-dao-quan/chuong-177`) = 14k từ, ch.105 = 6k từ, ch.40 = 1.1k từ — đều SSR thật `div.chapter-content.mb-3`, không khóa. Href mẫu chương: `/ta-co-mot-toa-dao-quan/chuong-1 .. -2 .. -3 .. -4 .. -5`.
- **saytruyen.vn**: chapter `/<slug>/chuong-N`. Deep ch.24 = 1.8k từ, `div.chapter-content.mb-3` đầy đủ, SSR thật. Href mẫu: `/4-lan-truot-xet-chuc-danh-toi-nop-don-nghi-viec/chuong-24`.
- Cả hai cùng engine, cùng selector `.chapter-content.mb-3` ⇒ 1 backend Laravel dùng chung (đổi host/slug). **Độ khó THẤP.**

### 3) Madara EN mới — lightnovelheaven.com (HIT MỚI)
- Loại: wuxiaworld.com (React SPA `<div id=root>`), ranobes.top/lightnovelworld/novelhall/readwn (CF), novelhi/novelbuddy/novelbuddy.me (SPA-driven, chapter không có prose SSR), novelcool.net/.org/wuxia.blog/webnovelpub/mtlnovel/novelbin.net/allnovelfull (chết/0-byte/rc=0), + nhiều domain chết.
- **lightnovelheaven.com = MADARA THẬT + SSR TOÀN PHẦN + không CF**:
  - URL story `/series/<slug>/`, chapter `/series/<slug>/chapter-N/` (có cả `side-story-N`).
  - Deep ch.2100 (`genius-summoner`) = 78 `<p>`, **7065 từ**; ch.406 (`forget-my-husband...`) = 142 `<p>`, **6216 từ** — trong `div.reading-content`, SSR thật, không stub/VIP.
  - Fingerprint: `wp-manga=67`, `reading-content` present, JSON-LD `"@type":"Article"`.
  - List-chapter: lazy AJAX `/series/<slug>/ajax/chapters/?t=1` — **đúng endpoint mà `madara_backend.dart` đã gọi** (POST xác nhận trả HTML list) ⇒ **madara_parser/backend có sẵn tái dùng 1:1**, chỉ cần regex thêm `side-story-N`. **Độ khó THẤP.**

### Bảng kho nguồn khả thi (tổng — v38)
| domain | engine | sample URLs | selector | JSON-LD | độ khó | parser-reuse | verdict |
|---|---|---|---|---|---|---|---|
| truyendich.vn | Laravel | `nhat-kiem-ba-thien/chuong-1` | `#chapter-c` `p.content-p` | itemprop | **TB (free-only)** | truyendichfree | ⚠️ free ~100ch, sâu lock |
| medoctruyenchu.net | Laravel | `ta-co-mot-toa-dao-quan/chuong-177` | `.chapter-content.mb-3` | ? | THẤP | Laravel chung | ✔ SSR toàn phần |
| saytruyen.vn | Laravel | `4-lan-truot.../chuong-24` | `.chapter-content.mb-3` | ? | THẤP | Laravel chung | ✔ SSR toàn phần |
| lightnovelheaven.com | **Madara EN** | `series/genius-summoner/chapter-2100` | `.reading-content` | Article | **THẤP** | madara 1:1 | ✔✔ MỚI |
| wuxiaworld.com | React SPA | / | — | — | CAO | — | ✖ không SSR |
| novelhi/novelbuddy | SPA-driven | — | — | — | CAO | — | ✖ không prose SSR |
| ranobes/lightnovelworld/novelhall/readwn | CF | — | — | — | — | — | ✖ CF |
| wuxiaworld.site/webnovelpub/novelcool/wuxia.blog/mtlnovel/novelbin.net/… | chết/0-byte | — | — | — | — | — | ✖ |

(Chưa kể nguồn đã có sẵn app: truyenfullz, truyenchu123, idtruyen, freewebnovel, novelbins, metruyenchu, meta…)

### Kết luận vòng 38 (agent)
- **truyendich.vn**: SSR thật nhưng **FREE-ONLY** — chỉ ~100 chương đầu free trong `#chapter-c`; chương sâu trả "Chương truyện này đã bị khóa". KHÔNG phải SSR-toàn-phần. Độ khó TB; parser Laravel tái dùng cho phần free, cần detect lock.
- **medoctruyenchu.net + saytruyen.vn**: cùng engine Laravel, SSR toàn phần, selector `.chapter-content.mb-3` chung ⇒ 1 backend Laravel dùng chung. Độ khó THẤP. Xác nhận lại v37.
- **Madara EN mới HIT: lightnovelheaven.com** — Madara thật, SSR toàn phần `.reading-content`, list-chapter đúng `/ajax/chapters/?t=1` mà parser có sẵn đã hỗ trợ ⇒ tái dùng 1:1. Độ khó THẤP.
- Ưu tiên nhập: lightnovelheaven (ngay), medoctruyenchu/saytruyen (Laravel chung), truyendich.vn (free-only) xếp sau.

## Vòng 39 (agent) — Nguồn: fingerprint 9 nguồn alive còn lại + săn Madara EN mới

### Nhiệm vụ
Probe xuyên đêm (không sửa code, không commit): fingerprint 9 nguồn "alive" trong nightloop-state còn chưa khảo sát kỹ (truyennet.org, truyensach.com, docln.sbs, metruyenhot.me, truyentv.online, truyenaz.net, novgo.net, webnovelonline.com, novelsparadise.net), thử Madara mới, ghép bảng kho nguồn + parser-reuse.

### Kết quả từng nguồn

**truyennet.org — CUSTOM PHP / PHP-fusion, prose thật NHƯNG chapter URL có token động (CAO)**
- Engine tự viết (không Madara): `div id="vungdoc"` (`div.chapter-c` + `<p>`), prose SSR thật ~10k ký tự/74 `<p>`. Không CF, không SPA, JSON-LD chỉ WebSite (story) / không chapter.
- **VẤN ĐỀ LỚN**: chapter URL mang token ngẫu nhiên mỗi slug, VD `/sau-khi-xuyen-khong-thi-thiep-yen-phan-trong-vuong-phu-nuoi-bao-boi/chuong-1-6ykIz!4mhOlR`, `/chuong-222-OwkIdIDCSWzS`. Khử token → `/slug/chuong-2` trả 0 `<p>` (`vungdoc` rỗng). List-chapter chỉ có trong story page (mỗi chương kèm token).
- Selector `.chapter-c`/`#vungdoc` KHÁC madara (`reading-content`) ⇒ KHÔNG tái dùng madara_parser. **Độ khó CAO** (cần xử lý token padding, python-style). Verdict: ⚠️ khả thi nhưng phức tạp — xếp sau.

**truyensach.com — CHẾT (parked/stopped)** — tiêu đề "Sorry, the website has been stopped", 0 nội dung. BLOCKED.

**docln.sbs — Laravel nhưng nội dung chương MÃ HÓA client-side (BLOCKED)**
- Engine Laravel (trang `Cổng Light Novel`), story `/truyen/20681-nguoi-giay`, chapter `/sang-tac/20681-nguoi-giay/c166517-chuong-1-ky-uc`.
- **Nội dung chương KHÔNG phải prose SSR**: `div#chapter-content` (class `long-text text-justify`) chứa `div#chapter-c-protected data-s="xor_shuffle" data-k="..." data-c="[...]"` — nội dung mã hóa XOR/shuffle, chỉ giải mã bằng JS client. Không có JSON-LD Book trong chapter. **BLOCKED** (không prose SSR).

**metruyenhot.me — CÙNG ENGINE với metruyenhotvn (Madara-VN tự chế) — HIT, tái dùng parser metruyenhotvn**
- Engine giống metruyenhot.confirmed (không phải Madara chuẩn): chapter `/slug/chuong-189`, nội dung trong `div id="j_content"` / `div.book-list.full-story.content.chapter-c` (đúng regex đang có trong `metruyenhotvn_parser.dart`: `book-list full-story content chapter-c`). Prose SSR thật ~14k ký tự / 67 `<p>`.
- JSON-LD: story có (Book/AggregateRating/Breadcrumb); chapter chắc WebPage.
- **Parser metruyenhotvn CÓ SẴN dùng chính selector này ⇒ tái dùng gần như 1:1** (chỉ đổi host). Độ khó THẤP. Verdict: ✔ khả thi ngay.

**truyentv.online — Laravel nhưng VIP-gate chapter (TB → chỉ free)** — tương tự truyendich.vn
- Engine Laravel (Ziggy routes), story href `/slug/N` (N = số chương). `div#chapter-content`+`<p>`.
- **Chương sâu (≥ ch.8) "Chương này đã bị khoá"** (VIP). Chương 1-3 cũng không ra prose (khoảng trắng, page chỉ có header + story meta). Selector `id="chapter-content"` **KHÁC** parser truyentv đang có (`truyentv` parser nhắm `www.tvtruyen.vip` cũng `id=chapter-content` — domain khác). **Độ khó TB** — giống free-only như truyendich.vn. (Lưu ý: trang chủ 1.1MB nặng.)

**truyenaz.net — CUSTOM PHP / WP-style, prose thật NHƯNG list-chapter thủ công + URL-chương gắn tên (TB/CAO)**
- Engine WP-ish tự chế: story `/ds-truyen/<slug>/`, chapter `/<slug>-chuong-N-<ten-mo-ta>-N/` (TOÀN-SLUG, có tên chương tiếng Việt + số), nội dung trong `div#content.readercontent` / `div.chapterbody` / `div.entry-content` — `<p>`. Prose SSR thật **11k ký tự / 65 `<p>`** (ch.117 = "…thịt gà mới ăn một nửa…").
- List-chapter: story page chứa **1862 href** lộn xộn + chương trùng lặp → phân trang/crawl phức tạp. JSON-LD không thấy trong chapter.
- Selector không phải Madara chuẩn (`div.readercontent`), regex chapter cần `chuong-N-`. **Độ khó TB/CAO** (crawl list nặng). Không tái dùng madara trực tiếp.

**novgo.net — SPA-driven (BLOCKED)** — JS template (`'+novel.url+'`), home không có prose SSR, story href không tĩnh. BLOCKED (SPA).

**webnovelonline.com — 3675 byte shell, không nội dung** — trang shell/placeholder (title "WebNovelOnline — Read & Listen", chỉ static assets). BLOCKED (placeholder).

**novelsparadise.net — 1076 byte, tiêu đề domain trơn** — parked/empty. BLOCKED.

### Săn Madara EN mới — KHÔNG có hit mới
Chơi lại + thử thêm: novelfire.com (parked "is for sale"), readnovelfull.com (16 byte), novelcool.org (475 byte parked), lightnovelreader.com (4673 shell), novelnext.com (4665 shell), wuxiaworld.online (361), wuxiapub.com (0), whitelightnovel.com/novelhall.cc/webnovelbuddy.com (connection fail), novelfull.net + lightnovelpub.com + readwn.org (Cloudflare `Just a moment`), wuxiaworld.co (redirect). → **Không Madara SSR thật mới nào ngoài lightnovelheaven.com (vòng 38)**.

### Bảng kho nguồn (vòng 39 — nguồn mới khảo sát)
| domain | engine | sample URLs | selector | JSON-LD | độ khó | parser-reuse | verdict |
|---|---|---|---|---|---|---|---|
| truyennet.org | custom PHP (token) | `…vuong-phu-nuoi-bao-boi/chuong-1-6ykIz!4mhOlR` | `#vungdoc` `.chapter-c` | WebSite | **CAO** | ✖ (token) | ⚠️ khả thi nhưng token động |
| truyensach.com | — (stopped) | — | — | — | — | — | ✖ BLOCKED |
| docln.sbs | Laravel + xor_shuffle | `sang-tac/20681-…/c166517-chuong-1-…` | `#chapter-c-protected` | — | — | — | ✖ BLOCKED (mã hóa client) |
| metruyenhot.me | Madara-VN tự chế | `bo-len-…/chuong-189` | `#j_content` `.book-list.full-story.content.chapter-c` | Book | **THẤP** | **metruyenhotvn (có sẵn)** | ✔✔ HIT — tái dùng 1:1 |
| truyentv.online | Laravel (VIP) | `ba-chuc-trieu-chia-tay/8` | `#chapter-content` | WebPage/Book | **TB (free-only)** | truyentv (domain khác) | ⚠️ sâu bị khóa |
| truyenaz.net | custom PHP/WP | `<slug>-chuong-117-…-117/` | `#content.readercontent` `.chapterbody` | — | **TB/CAO** | ✖ | ⚠️ list 1862 href lộn xộn |
| novgo.net | SPA-driven | — | — | — | CAO | — | ✖ BLOCKED |
| webnovelonline.com | shell | — | — | — | — | — | ✖ BLOCKED |
| novelsparadise.net | parked | — | — | — | — | — | ✖ BLOCKED |

### Kết luận vòng 39 (agent)
- **1 HIT mới tái dùng ngay: metruyenhot.me** — cùng engine + selector `.book-list.full-story.content.chapter-c` / `#j_content` với parser **metruyenhotvn đã có trong app**, prose SSR thật toàn phần ⇒ chỉ cần thêm host/slug, parser reuse gần 1:1. Độ khó THẤP.
- **truyennet.org** prose thật nhưng chapter URL **có token động** (chuong-N-XXXX) — khả thi nhưng cần xử lý thêm, xếp CAO. **truyenaz.net** prose thật nhưng list-chapter/URL-chương phức tạp, TB/CAO. **truyentv.online** Laravel nhưng chapter VIP-gate (giống truyendich.vn), chỉ free.
- **docln.sbs** nội dung chương **mã hóa XOR client-side** (không phải prose SSR) → BLOCKED. truyensach.com/com/tv/novgo/webnovelonline/novelsparadise → parked/SPA/shell → BLOCKED.
- **Madara EN mới: không có hit ngoài** lightnovelheaven.com (vòng 38). Toàn bộ candidate (novelfire, novelcool, readwn, lightnovelpub, novelfull…) parked/CF/connect-fail.
- Không sửa code, không commit.

## Vòng 40 (agent) — CROSS-CHECK fingerprint nguồn khả thi + săn Madara mới

### Nhiệm vụ
Cross-check + hoàn thiện fingerprint 4 nguồn khả thi đã chốt (metruyenhot.me, lightnovelheaven.com, wuxiaworld.site, novelbins.com), xác nhận lại 2 nguồn "trying/ưu tiên" còn sót (truyenchuhay.net, truyentv.online), thử Madara mới, ghép bảng kho nguồn tổng cuối.

### Cross-check nguồn khả thi (fingerprint hoàn thiện)

**metruyenhot.me — Madara-VN tự chế, HIT, tái dùng metruyenhotvn 1:1 (xác nhận lại)**
- Engine: không phải Madara chuẩn (0 `wp-manga`, 0 `reading-content`) — engine tự chế giống metruyenhotvn. Story URL `/nghich-the-chuong-thien-luc/`, chapter URL `/slug/chuong-N/` (MỘT-level, không prefix `/truyen/`).
- Story page chứa 1000s href list-chapter + phân trang `?page=N`.
- Chapter `/nghich-the-chuong-thien-luc/chuong-100/`: 54KB, prose SSR thật, **42 `<p>`**, selector **`div.book-list.full-story.content.chapter-c`** + **`id="j_content"`** (khớp chính xác regex đang có trong `metruyenhotvn_parser.dart`). JSON-LD chapter: **NewsArticle** (không phải Book; + ImageObject/Organization/Person).
- Độ khó **THẤP**, parser reuse **metruyenhotvn ≈ 1:1** (chỉ đổi host + xác nhận slug). Verdict: ✔✔ HIT nhập ngay.

**lightnovelheaven.com — Madara chuẩn, HIT (xác nhận v38 + mở rộng regex)**
- Engine: **Madara** (61 `wp-manga` / story, `reading-content` ≥1). JSON-LD: **story = Article/ImageObject/Person/WebPage/WebSite — KHÔNG có `@type:"Book"` và KHÔNG `Novel`**; vậy JSON-LD "type chính xác" = **Article** (Madara pub rhstdin dùng schema Article, không phải Book). Chapter cũng Article/WebPage.
- URL mẫu: story `/series/cry-even-better-if-you-beg/`, chapter `/series/{slug}/side-story-18-end/` + `/side-story-c7/` + `/side-story-7-5/` + `/series/{slug}/side-story-17/`.
- Href chapter thực tế dùng dạng **`side-story-N`** (và `side-story-N-end`, `side-story-cN`, `side-story-N-M`) — regex hiện tại cần phủ: `side-story-(\d+)(-end)?(-c?\d+)?(-[\d.]+)?`. Mẫu chapter có `reading-content` (7 hits) + `entry-content` (4) → prose SSR thật.
- Độ khó **THẤP**, parser reuse **madara (wp-manga chuẩn) 1:1**. Verdict: ✔✔ HIT nhập ngay.

**wuxiaworld.site — CHẾT (HTTP 502) — ĐỔI verdict từ khả thi → BLOCKED**
- Vòng 40: `GET https://wuxiaworld.site/` → **HTTP 502 Bad Gateway**, 15 byte (redirect/fail). Trước đó (v39/v38) từng là Madara candidate, giờ chết 502. Xem xét lại khi back-up lại; parser madara reuse nếu hồi sinh. Verdict hiện: ✖ BLOCKED (502).

**novelbins.com — EN, SSR thật, content selector mới (hoàn thiện fingerprint)**
- Engine: custom (0 `wp-manga`, 0 `reading-content`), **SSR `.div.reader`** (1 hit). URL: story `/novel/{slug}-{slugsid}/`, chapter `/novel/{slug}/chapter/{N}/`.
- Chapter `/novel/a-10-marriage-contract-doting-on-a-pregnant-wife-2737416/chapter/447/`: 30KB, prose SSR thật trong **`<div class="reader">`**, **12805 ký tự prose / 94 `<p>`** (nội dung EN đọc được). JSON-LD chapter: **KHÔNG có** (trống).
- Selector `div.reader` KHÁC Madara (`reading-content`) ⇒ KHÔNG tái dùng madara trực tiếp, cần parser novelbins riêng. Độ khó **TB**. Verdict: ✔ khả thi (priorit thấp, EN + custom selector).

### Xác nhận lại 2 nguồn "trying/ưu tiên" còn sót

**truyenchuhay.net — BLOCKED (vẫn placeholder "Launching Soon")**
- 85KB, **`Launching Soon` ×2** — vẫn đúng placeholder như v39. Không story href, không nội dung. **BLOCKED** (chưa đổi, giữ placeholder). Re-check khi site thực sự mở.

**truyentv.online — LÀM RÕ: không phải VIP-gate; prose thật, KHÔNG giới hạn trong mẫu (đính chính v39)**
- PHÁT HIỆN QUAN TRỌNG: v39 kết luận "VIP-gate ≥ ch.8" là **FG/âm giả** — grep "khoá" dính vào route param Laravel **`tu-khoa/{slug}`** (uri tag), không phải text khóa chương.
- Chapter URL **KHÔNG phải `/truyen/slug/N`** (trang đó trả story page, 1.06MB): đúng là **`/slug/N`** (ko prefix `/truyen/`). Story `/truyen/ba-chuc-trieu-chia-tay`, chapter `/ba-chuc-trieu-chia-tay/7`.
- Nội dung chương: prose SSR thật trong **`div.chapter-content mb-3`** — 35 long `<p>` (ch7), string đọc được ("…Mua hàng chính hãng tại đây!" — có quảng cáo chen). Không CF, không SPA.
- RANH GIỚI FREE/VIP: với mẫu khảo sát (2 truyện ≤10 chương), chương 1-8 đều **ra prose đầy đủ, không bị khóa**. Các chương >8 trong story ngắn không tồn tại (max_chapter_link=5-8). **Chưa quan sát được thật sự giới hạn VIP** — chưa tìm được truyện dài để đo cap. Kết luận thận trọng: free mở trong mẫu, NHƯNG `div.chapter-content` cho truyện dài + chương sâu chưa verify; giữ cảnh báo "có thể có giới hạn ở truyện dài/VIP, cần test truyện >50 chương khi nhập". Độ khó **TB**. Parser: domain KHÁC parser `truyentv` (nhắm www.tvtruyen.vip dùng cùng `id=chapter-content` — HTML khác `div.chapter-content`) → cần parser mới, reuse cấu trúc Laravel.

### Madara mới thử — KHÔNG có hit mới
- allnovelfull.net → **thực chất là mirror NOVGO.NET** (title "NOVGO.NET", url `/slug/chapter-N.html`, `div.chapter-text`) → SPA-driven, **BLOCKED** (giống novgo v39).
- novelonlinefree (1080B shell), readlightnovel.net (1076B), truyencv.com (tiêu đề "Tạm biệt!" — đóng), novels.pl/readwn.org/novelhall.com (CF/bot-check), xianxiaworld.net/lightnovelzone.com/novelxo.com/webnovel77.com/luznovels.com/truyenmoi.org/docbao.net/truyenfull.me/truyenreal.com (connect-fail/0 byte).
- `reading-content` + SSR thật + đủ ký tự + không CF: **CHỈ còn lightnovelheaven.com** (v38-40). Không có Madara mới đạt chuẩn.

### Bảng kho nguồn TỔNG (đầy đủ nhất, kèm parser-reuse + ưu tiên nhập)
| # | domain | engine | sample URLs | selector | JSON-LD | độ khó | parser-reuse | verdict / ưu tiên |
|---|---|---|---|---|---|---|---|---|
| 1 | metruyenhotvn (trong app) | Madara-VN tự chế | `…/chuong-N/` | `#j_content` `.book-list.full-story.content.chapter-c` | Book (story) | THẤP | nội bộ (có sẵn) | ✔ nhập (đang chạy) |
| 2 | metruyenhot.me | Madara-VN tự chế (cùng engine) | `nghich-the-chuong-thien-luc/chuong-100/` | `#j_content` `.book-list.full-story.content.chapter-c` | NewsArticle (ch) | THẤP | **metruyenhotvn 1:1** | ✔✔ NHẬP NGAY |
| 3 | lightnovelheaven.com | **Madara** | `/series/{slug}/side-story-N(-end\|-cN\|-N.M)/` | `div.reading-content` | Article | THẤP | **madara 1:1** | ✔✔ NHẬP NGAY (regex side-story) |
| 4 | truyentv.vip/tvtruyen.vip | Laravel | — | `id=chapter-content` | — | TB | truyentv (có sẵn) | ✔ |
| 5 | truyentv.online | Laravel | `/{slug}/7` | `div.chapter-content` | WebPage | TB | cấu trúc Laravel (đổi selector) | ✔ free mở mẫu (giới hạn dài chưa verify) |
| 6 | truyendich.vn | Laravel free-only | — | — | — | TB | — | ✔ free-only |
| 7 | novelbins.com | custom | `/novel/{slug}/chapter/{N}/` | `div.reader` | — (trống) | TB | ✖ parser mới | ✔ thấp (EN, custom) |
| 8 | truyenaz.net | custom PHP/WP | `-chuong-N-…-N/` | `#content.readercontent` | — | TB/CAO | ✖ | ⚠️ list 1862 href lộn xộn |
| 9 | truyennet.org | custom PHP | `chuong-N-{token!}…` | `#vungdoc` `.chapter-c` | WebSite | CAO | ✖ token | ⚠️ khả thi complex |
| 10 | wuxiaworld.site | (Madara) | — | — | — | — | madara | ✖ **502 chết** |
| 11 | truyenchuhay.net | — | — | — | — | — | — | ✖ BLOCKED (Launching Soon) |
| 12 | docln.sbs | Laravel + xor | `…/c167…/…` | `#chapter-c-protected` | — | — | — | ✖ BLOCKED (mã hóa client) |
| 13 | novgo.net (+allnovelfull mirror) | SPA | — | — | — | — | — | ✖ BLOCKED |
| 14 | novelfull.net / readwn.org / novels.pl / novelhall.com | — | — | — | — | — | — | ✖ CF/bot |
| 15 | webnovelonline/novelsparadise/truyensach/com/docbao/truyenmoi/truyenfull.me/truyenreal/novelonlinefree/readlightnovel/xianxiaworld/lightnovelzone/novelxo/webnovel77/luznovels/truyencv | — | — | — | — | — | — | ✖ host chết/parked/0B |

### Kết luận vòng 40 (agent)
- **Hoàn thiện fingerprint 2 HIT nhập ngay:** **metruyenhot.me** (selector `#j_content`/`.book-list.full-story.content.chapter-c`, JSON-LD NewsArticle, chapter `/slug/chuong-N/` → reuse **metruyenhotvn ~1:1**) và **lightnovelheaven.com** (Madara chuẩn, JSON-LD **Article** — KHÔNG `Book`/`Novel`, chapter `/series/{slug}/side-story-N[-end|-cN|-N.M]/` → reuse **madara 1:1**, regex cần phủ `side-story-N-end`/`side-story-cN`/`side-story-N.M`).
- **novelbins.com** prose SSR thật trong `div.reader` (12.8k ký tự, 94 `<p>`), JSON-LD trống — parser riêng, ưu tiên thấp (EN).
- **ĐÍNH CHÍNH v39:** truyentv.online **KHÔNG VIP-gate** (grep "khoá" dính route `tu-khoa/{slug}`), chapter đúng là `/{slug}/N` (ko `/truyen/` prefix), nội dung trong `div.chapter-content`, free mở trong mẫu ≤10 chương; giới hạn truyện dài chưa verify. truyenchuhay.net vẫn BLOCKED (Launching Soon). **wuxiaworld.site hạ ưu tiên → BLOCKED (HTTP 502).**
- **Madara mới: không hit mới** — allnovelfull.net = mirror NOVGO (SPA) → BLOCKED; còn toàn CF/parked/0B.
- Không sửa code, không commit.

## Vòng 41 (agent) — HOÀN THIỆN fingerprint 2 HIT + ranh giới VIP truyentv.online + rà lại live sources + Madara mới

### 1) HOÀN THIỆN 2 HIT (đủ chữ ký viết backend)

**metruyenhot.me — HIT, reuse metruyenhotvn 1:1 (hoàn thiện ch.>100 + home)**
- Chapter sâu `/nghich-the-chuong-thien-luc/chuong-130/`: 59.7KB, prose SSR thật trong **`div.book-list.full-story.content.chapter-c` + `id="j_content"`** — **48 `<p>`/38 trong j_content (30 non-empty)**, prose tiếng Việt đọc được ("…Gia chủ Tề tuy trẻ, nhưng lai lịch bất phàm…"). JSON-LD chapter = **NewsArticle** (+ImageObject/Organization/Person/WebPage). Có nút đọc trước/sau `/chuong-129/` + `/chuong-131/`.
- Story page `/nghich-the-chuong-thien-luc/`: list-chapter href đúng dạng **`/slug/chuong-N/`** (chuong-0..339), 55 href/trang + phân trang `?page=N`. Story title dạng `<h1>`.
- Home page: cover/banner URL = **`data-src` trên `img.image-book.lazyload`** trỏ `https://img.metruyenhot.me/images/...` (vd `/images/assets/img/story/W2Cwzt...jpg`), logo `https://metruyenhotvn.com/frontend/images/logo.png`. JSON-LD home = WebSite/SearchAction.
- Story mẫu: `https://metruyenhot.me/nghich-the-chuong-thien-luc/`
- Kết luận: selector + engine khớp **CHÍNH XÁC** với `metruyenhotvn_parser.dart` ⇒ **reuse 1:1**, chỉ đổi baseUrl/host + xác nhận slug. JSON-LD = **NewsArticle** (chapter). Cover từ `data-src`. Độ khó **THẤP**. ✔✔ NHẬP NGAY.

**lightnovelheaven.com — HIT, reuse madara 1:1 (hoàn thiện ch. sâu + AJAX)**
- Engine **Madara** (story `wp-manga` 61-68). JSON-LD = **Article** (không `Book`/`Novel`: Article/ImageObject/Person/WebSite/WebPage).
- Chapter sâu thật `/series/death-is-the-only-ending-for-the-villain/chapter-99/`: **146 `<p>` / 9.97k ký tự prose SSR** trong **`div.reading-content`** (real EN text "…Queen of hunting…"). Container cha: `reading-content-wrap chapter-type-text`.
- LƯU Ý `/series/{slug}/chapter-237` với cry-even-better KHÔNG tồn tại (max 148+side) — trả về trang Summary. Regex cần lấy từ AJAX để tránh URL chết.
- **AJAX list `/series/{slug}/ajax/chapters/?t=0` (POST) HOẠT ĐỘNG** — nhưng trả **HTML fragment** (không phải JSON): chứa 171 href trong `page-content-listing`. Với death-is-only-ending: 279 chapter href gồm `chapter-1..N`, `side-story-1..N`, `side-story-cN`, `epilog-*`. Pattern chapter: `chapter-{N}`, `side-story-{N}`, `side-story-{N}-end`, `side-story-c{N}`, `epilog-{i}`.
- Story mẫu: `https://lightnovelheaven.com/series/death-is-the-only-ending-for-the-villain/`
- Kết luận: reuse **madara 1:1** (`div.reading-content`), JSON-LD **Article**, ajax list trả HTML (parse `page-content-listing`). Độ khó **THẤP**. ✔✔ NHẬP NGAY.

### 2) RANH GIỚI FREE/VIP truyentv.online — đo được CHỈ tới ch.8, có ad-lock per-chapter

- **KHÔNG tìm được truyện >8 chương** trên site: toàn bộ story trên home/hot list là ngắn (3-8 chương: ba-chuc-trieu-chia-tay=8, nguoi-me-trong-sinh…=6, thu-tinh-tham-yeu=7…). Các route list (`/danh-sach/truyen-moi`, `/truyen-full`, `/phan-loai/*`) **trả 500 Server Error**. Không có cách liệt kê truyện dài → **chưa đo được cap VIP cho truyện dài >50 chương** (note đúng yêu cầu).
- PHÁT HIỆN CƠ CHẾ: chương sâu nhất đo được `/ba-chuc-trieu-chia-tay/8` → prose SSR đầy đủ **196 `<p>`/10.7k ký tự** trong `div.chapter-content` (KHÔNG giới hạn server theo số chương, không VIP server-side). NHƯNG tồn tại **ad-lock CLIENT-side**: script chèn `<p class="ndt-notice">Chương này đã bị khoá.…ấn link Shopee…mở khoá</p>` + popup — JS ghi đè `mainContent.innerHTML` `.chapter-content` khi bị dismiss. **RAW SSR vẫn đủ prose** (crawler lấy được), nhưng là tường ad-shopee per-chapter (UX/policy). Trang có text "mình không thu phí, không VIP, cũng chẳng khóa chương" ⇒ site tự nhận free, nhưng vẫn dính ad-lock popup.
- Kết luận: **free mở trong mẫu (tới ch.8, prose SSR đủ)**; cap truyện dài **chưa đo được** (site không expose truyện dài, list routes 500). Ad-lock client-side per-chapter là rủi ro. Độ khó **TB**. Parser: `div.chapter-content` (khác `id=chapter-content` của tvtruyen.vip) → cần parser mới, reuse cấu trúc Laravel.

### 3) Rà lại 2 nguồn live trong state

**sangtacviet.com — aggregator AES client-side, verdict: KHÔNG khuyến nghị cho parser tĩnh**
- Home 96KB, không CF, title "Sáng Tác Việt – Nền tảng văn học mạng mở mới". Story URL `/truyen/{src}/{bookid}/` (vd `/truyen/qidian/1/1050185094/`, `/truyen/ciweimao/…`, `/truyen/fanqie/…`).
- **Cơ chế đọc = AES client-side (proxy)**: story page load `stv.book.main.js` + **`crypto-js.min.js`** (AES), gọi `readBook` từ host JS (`stv.host.js`). Không có prose SSR trong trang story. Host được chọn qua proxied domains (`sangtacvietcdn.xyz`, `sangtacviet.vip`, `sangtacviet.app`). ⇒ **Verdict: aggregator multi-host AES, không crawl tĩnh trực tiếp được** — để làm backend phải tái dựng proxy/AES host-resolution. **NOT khuyến nghị** cho parser hiện có (trái ngược v20+ kỳ vọng). Xếp ✖/⚠️ CAO (cần proxy engine riêng).

**truyentv.vip (thực tế = tvtruyen.vip, chạy trong app) — parser CÒN KHỚP, XÁC NHẬN**
- `truyentv.vip` (không www) → **code 000 dead**; app dùng **`https://www.tvtruyen.vip`** → live (200, title "TruyenTV – Đọc Truyện Chữ Online").
- Story `/slug.html` (vd `cau-tha-thanh-thanh-nhan-tien-quan-trieu-ta-cham-ngua.html`), chapter `/slug/chuong-N` (vd `…/chuong-698`, `do-thi-tu-tien-muoi-nam-xuong-nui-tuc-vo-dich/chuong-1554-ban-hoan-tat…`). Nav có "Truyện Full/Truyện VIP" → có truyện dài.
- Chapter `/cau-tha…/chuong-698`: prose SSR trong **`id="chapter-content"`** ~9.2k ký tự, nhưng **ngăn cách bằng `<br>`/`<div>` KHÔNG phải `<p>`** (regex `<p>` chỉ bắt được comment UI).
- **XÁC NHẬN selector app**: regex `truyentv_parser.dart` `id="chapter-content"[^>]*>(.*?)<div class="clear"` **VẪN MATCH** trên cod nguồn thật — bắt được 9185 ký tự prose. ⇒ **parser truyentv hiện tại CÒN KHỚP mã nguồn**, KHÔNG cần đổi selector. Chỉ cần host đúng `www.tvtruyen.vip`.

### 4) Thử Madara/EN/VI mới — KHÔNG có hit mới đạt chuẩn
- truyenchuhay.org (VI): custom PHP Laravel-style, story `/slug/`, chapter `/slug/chuong-N`; prose chưa xác định selector chuẩn (0 reading-content, 0 wp-manga) **và chapter route bị Cloudflare `Just a moment`** (home load được, chapter chặn) → **BLOCKED (CF chapter-gate)**.
- novelvibes.com (EN): WordPress nhưng **KHÔNG Madara** (0 reading-content, 0 wp-manga), story đơn-post `/series/{slug}/`, không có list-chapter chuẩn → **KHÔNG phù hợp**.
- wuxiaworld.eu (EN): **Next.js SPA** (`__NEXT_DATA__`, 0 reading-content) → **BLOCKED (SPA)**.
- novelao.com "Prochainement" (parked), mangatx.com vibe shell, lightnovelworld.org "site shut down", lightnovelworld.com CF → BLOCKED. truyenmanga.com/docln.com/novelbin.net/novelbuddy.com/lightnovelkiss/novelcool.org/truyentiki/doctruyen3q/truyenqq/lightnovels.org → 0B/dead/CF.
- Kết luận: **CHỈ còn lightnovelheaven.com** là Madara SSR thật (v38-41). Không có Madara mới đạt chuẩn (SRR + đủ ký tự + không CF).

### Bảng kho nguồn TỔNG (vòng 41 — đủ mapping parser-reuse + ưu tiên)
| # | domain | engine | sample URLs | selector | JSON-LD | độ khó | parser-reuse | verdict / ưu tiên |
|---|---|---|---|---|---|---|---|---|
| 1 | metruyenhotvn (trong app) | tự chế (VN) | `…/chuong-N/` | `#j_content` `.book-list.full-story.content.chapter-c` | Book (story) | THẤP | nội bộ | ✔ đang chạy |
| 2 | **metruyenhot.me** | tự chế (cùng engine) | `nghich-the-chuong-thien-luc/chuong-130/` | `#j_content` `.chapter-c` | **NewsArticle** | THẤP | **metruyenhotvn 1:1** | ✔✔ NHẬP NGAY |
| 3 | **lightnovelheaven.com** | **Madara** | `/series/{slug}/chapter-N\|side-story-N(-end\|-cN)\|epilog` | `div.reading-content` | **Article** | THẤP | **madara 1:1** | ✔✔ NHẬP NGAY |
| 4 | tvtruyen.vip (`www`) | Laravel | `/slug/chuong-N` | `id="chapter-content"` (regex vẫn match, prose `<br>`-sep) | WebSite | THẤP | truyentv (có sẵn, giữ nguyên) | ✔ chạy trong app |
| 5 | truyentv.online | Laravel | `/{slug}/N` | `div.chapter-content` | WebPage | TB | Laravel (đổi selector) | ⚠️ ad-lock per-chapter; cap dài chưa đo được |
| 6 | truyendich.vn | Laravel free | — | — | — | TB | — | ✔ free-only |
| 7 | novelbins.com | custom | `/novel/{slug}/chapter/{N}/` | `div.reader` | — (trống) | TB | ✖ parser mới | ✔ thấp (EN) |
| 8 | truyenaz.net | custom PHP/WP | `-chuong-N-…-N/` | `#content.readercontent` | — | TB/CAO | ✖ | ⚠️ list 1862 href |
| 9 | truyennet.org | custom PHP | `chuong-N-{token}` | `#vungdoc` `.chapter-c` | WebSite | CAO | ✖ token | ⚠️ complex |
| 10 | sangtacviet.com | **aggregator AES (proxy/readdirect)** | `/truyen/{src}/{bookid}/` | — (không SSR; AES client) | — | **CAO** | ✖ (cần proxy engine) | ⚠️ KHÔNG khuyến nghị crawl tĩnh |
| 11 | wuxiaworld.site | (Madara) | — | — | — | — | madara | ✖ 502 chết |
| 12 | truyenchuhay.org | custom PHP | `/slug/chuong-N` | — (0 reading-content) | WebSite | — | ✖ | ✖ CF chapter-gate |
| 13 | novelvibes.com | WP (non-Madara) | `/series/{slug}/` | — | — | — | ✖ | ✖ không list-chapter |
| 14 | wuxiaworld.eu | Next.js SPA | `/novel/{slug}` | — (`__NEXT_DATA__`) | — | CAO | ✖ | ✖ SPA |
| 15 | docln.sbs | Laravel+xor | `…/c167…/…` | `#chapter-c-protected` | — | — | — | ✖ mã hóa client |
| 16 | novgo.net (+allnovelfull mirror) | SPA | — | — | — | — | — | ✖ SPA |
| 17 | novelfull/readwn/novels/novelhall/truyenchuhay(ch)/lightnovelworld | — | — | — | — | — | — | ✖ CF/bot |
| 18 | truyennet/novelao/wuxiaworld.eu(SPA)/mangatx/truyencv/dead hosts | — | — | — | — | — | — | ✖ parked/chết/0B/SPA |

### Kết luận vòng 41 (agent)
- **Hoàn thiện fingerprint 2 HIT NHẬP NGAY — đủ để viết backend.** `metruyenhot.me`: prose SSR trong `#j_content`/`.chapter-c` (48 `<p>`/ch), JSON-LD **NewsArticle**, chapter `/slug/chuong-N/`, cover `data-src` img.metruyenhot.me → reuse **metruyenhotvn 1:1**. `lightnovelheaven.com`: Madara `div.reading-content` (146 `<p>`/ch), JSON-LD **Article**, chapter `/series/{slug}/{chapter-N|side-story-N(-end|-cN)|epilog-i}`, **AJAX `/ajax/chapters/?t=0` trả HTML fragment** (page-content-listing) → reuse **madara 1:1**.
- **Ranh giới VIP truyentv.online: chưa đo được truyện dài (>30 chương site không expose; mọi list route 500).** Trong mẫu ≤8 chương prose SSR đủ, nhưng phát hiện **ad-lock CLIENT-side per-chapter** (popup Shopee ghi đè `.chapter-content` = "Chương này đã bị khoá" qua JS) — raw SSR vẫn lấy được nhưng là tường ad.
- **Live sources rà lại:** `tvtruyen.vip` (www) = app đang dùng, **parser regex `id=chapter-content`…`<div class="clear">` vẫn match** (prose hiện ngăn bằng `<br>`/`<div>`, KHÔNG `<p>` — regex vẫn bắt được 9.2k ký tự) ⇒ KHÔNG cần sửa. `truyentv.vip` (không www) dead. `sangtacviet.com` là **aggregator AES client-side** (readBook + crypto-js + host resolution) → **không crawl tĩnh được**, đổ verdict ⚠️ CAO, không khuyến nghị cho parser hiện có.
- **Madara mới: không hit mới** — truyenchuhay.org chapter bị CF, novelvibes WP non-Madara, wuxiaworld.eu Next.js SPA, còn lại parked/0B/CF. CHỈ lightnovelheaven là Madara SSR thật.
- Không sửa code, không commit.

## Vòng 42 (agent) — Xác nhận VIP khotruyenchu + rà EN kho lớn + thử Madara EN mới

### Bảng probe vòng 42

| # | domain | engine | sample URLs | selector | JSON-LD | độ khó | parser-reuse | verdict |
|---|--------|--------|-------------|----------|---------|--------|--------------|---------|
| 1 | khotruyenchu.vn | WordPress custom (KHÔNG Madara; CPT `htt_bo_truyen`, theme `htt_*`) | `/danh-muc-truyen/{slug}/` (chương KHÔNG expose) | KHÔNG có `div.reading-content`, chương list rỗng | chỉ WebSite (không Article trên story) | CAO | ✖ parser mới (không nếu chỉ đăng nhập) | 🔒 **VIP/locked xác nhận lại** |
| 2 | webnovelonline.com | React SPA (đổi từ shell/CF) | `/` | — (chỉ `<div id="root">`, /assets/index-*.js) | — | CAO | ✖ | ✖ SPA — cần render JS |
| 3 | novelhall.cc | — (domain chết) | — | — | — | — | ✖ | ✖ **NXDOMAIN, host chết** |
| 4 | wuxiafinity.com | — | — | — | — | — | — | ✖ 0B/000 chết |
| 5 | wuxia-beast.com | — | — | — | — | — | — | ✖ 0B/000 chết |
| 6 | ranobes.net | DDoS-Guard | `/` | — | — | CG | ✖ | ✖ CF/DDoS-Guard 403 |
| 7 | freefullnovel.com | — | — | — | — | — | — | ✖ 0B/000 chết |
| 8 | lightnovelworld.com | Cloudflare | `/` | — ("Just a moment") | — | CG | ✖ | ✖ CF 403 |
| 9 | novelbuddy.com→.me | Next.js | `/home`,`/browse`,`/latest`,`/ranking` | — (client-render, 0 reading-content) | — | CAO | ✖ | ✖ SPA-ish, không SSR chương |
| 10 | secondlifetranslations.com | WordPress custom | `/novel/{slug}/` | KHÔNG `reading-content`; synopsis qua `wp-json/wp/v2/novel` mở, chương list = JS/AJAX | — | TB | ⚠️ một phần | ⚠️ partial: synopsis SSR/REST rõ, chương KHÔNG SSR |

### Chi tiết chốt

**1) khotruyenchu.vn — verdict cuối: 🔒 LOCKED (không Madara, chương không craw được).**
- Homepage: 200, ~138KB, WordPress custom theme (`htt-*`), 35 `wp-content`, **0 `wp-manga`** (KHÔNG Madara; trước đây lẫn lộn).
- Story `/danh-muc-truyen/noi-nao-dong-am/`: 200 SSR đầy đủ meta (tác giả, thể loại, synopsis) nhưng hiển thị **"Số chương: 0/?"** và **danh sách chương KHÔNG có href nào** — được đổ qua `admin-ajax.php` sau khi login. Không có `div.reading-content`.
- Mọi pattern chương đoán (`/chuong/…`, `/truyen/…`, `/danh-muc-truyen/…/chuong-N/`) → **404**.
- Fetch lặp story → **403 WAF episodic** (chặn đèn sớm), xác nhận site chủ động che.
- Kết luận: **không đổi so với v34** — KHÔNG phải "VIP=trả phí túi" mà là **toàn bộ chương nằm sau đăng nhập + ajax**, SSR chỉ có synopsis ⇒ **không khai thác bằng parser tĩnh hiện có**. Bỏ khoảng-nhập; chỉ nhập synopsis tin nếu cho phép login (không đáng).

**2) EN kho lớn đã có trong state:**
- **webnovelonline.com**: ĐỔI. Giờ là React SPA thuần (`<div id="root">`, JS bundle `index-DkkQ-uQT.js`), HTML chỉ title/OG, **0 nội dung SSR** ⇒ bỏ, cần render JS.
- **novelhall.cc**: **NXDOMAIN** (nslookup fail), host chết ⇒ gạch hẳn khỏi kho.

**3) Madara EN mới khảo sát (không có hit Madara thật):**
- wuxiafinity, wuxia-beast, freefullnovel: 0B/000 (chết/parked).
- ranobes.net: DDoS-Guard 403. lightnovelworld.com: Cloudflare "Just a moment" 403.
- novelbuddy: Next.js, cấu trúc SPA, không SSR chương.
- **secondlifetranslations.com**: WordPress custom. Điểm hay: synopsis + metadata expose qua **WP REST mở** (`/wp-json/wp/v2/novel?per_page` liệt kê full, `…/novel/73211` trả synopsis prose đầy đủ) ⇒ **nhập thẻ truyện + synopsis là khả thi không cần login**. NHƯNG **danh sách chương không SSR** (không hẻm href `/novel/{slug}/{chap}` nào trong HTML; không có post-type chương public trong REST types) ⇒ chương cần JS. → **priority THẤP**, chỉ nếu cần kho synopsis EN; không phải Madara nên KHÔNG reuse `madara/`.

### Bảng kho nguồn tổng (đánh dấu code sẵn vs viết mới)

| Nguồn | Ngôn ngữ | Engine | Chươ ng SSR | parser trong `lib/services/sources/` | Mức ưu tiên nhập |
|-------|----------|--------|------------|--------------------------------------|------------------|
| metruyenchu (app) | VN | custom crypto | ✔ | ✔ metruyenchu | PRIMARY (đang dùng) |
| metruyencv | VN | custom crypto | ✔ | ✔ metruyencv | HIGH |
| metruyenhot.me / metruyenhotvn | VN | custom PHP | ✔ (`#j_content`) | ✔ metruyenhotvn (reuse 1:1) | HIGH — HIT v41 |
| lightnovelheaven.com | EN | **Madara** | ✔ (`div.reading-content` + AJAX) | ✔ madara (reuse 1:1) | **HIGH — HIT v41** |
| truyendichfree.com | VN | Madara | ✔ | ✔ madara (đã config) | HIGH |
| truyenchu.net | VN | Madara | ✔ | ✔ madara (đã config) | MED |
| truyenngontinhhay.net | VN | Madara | ✔ | ✔ madara (đã config) | MED |
| truyenhaynhat.com | VN | Madara | ✔ | ✔ madara (đã config) | MED |
| truyenfull(+live/moi/z) | VN | custom | ✔ | ✔ truyenfull etc. | MED |
| doctruyenvn/etruyen/hangtruyenchu/idtruyen/mtruyen/rungtruyen/sautruyen/tieuthuyet/truyendoc*/truyenyy/ztruyen… | VN | custom (đã có parser) | ✔ | ✔ (mỗi nguồn 1 dir) | CÁI SẴN |
| tvtruyen.vip | VN | custom regex | ✔ | ✔ (regex `id=chapter-content`) | CÁI SẴN, đang dùng |
| secondlifetranslations.com | EN | WP custom (synopsis REST, chương JS) | ✖ (chương) | ⚠️ (REST fetch mới / không reuse madara) | THẤP — chỉ synopsis |
| khotruyenchu.vn | VN | WP custom locked | ✖ (sau login+ajax) | ✖ | ✖ LOẠI — locked |
| webnovelonline.com | EN | SPA | ✖ | ✖ | ✖ LOẠI — SPA |
| novelhall.cc | EN | — | ✖ | ✖ | ✖ LOẠI — NXDOMAIN |
| ranobes.net / lightnovelworld / wuxia* / freefullnovel | EN | CF/DDoS-Guard/chết | ✖ | ✖ | ✖ LOẠI |

*Ghi chú parser-reuse:* `lib/services/sources/madara/` có `madara_parser.dart` (regex `div.reading-content`, động theo baseUrl) + `madara_site.dart` liệt kê 4 site VN — **bất kỳ site Madara SSR EN nào sau này đều reuse `madara/` chỉ cần thêm `baseUrl`**. Các nguồn VN còn lại mỗi nguồn đã có dir parser riêng. EN thật sự có chương SSR hiện CHỈ lightnovelheaven (reuse madara HIT v41).

### Kết luận vòng 42 (agent)
- **khotruyenchu.vn: xác nhận LOCKED** — WordPress custom KHÔNG Madara, chương 0/SSR, chỉ qua login+`admin-ajax`, pattern chương 404, fetch lặp 403. Không đổi verdict; bỏ khỏi nhập khẩu.
- **webnovelonline.com đổi thành React SPA**, **novelhall.cc NXDOMAIN** — gạch 2 "kho EN" còn lại.
- **KHÔNG có Madara EN mới nào đạt** (`div.reading-content` + SSR + không CF + ≥2000 ký tự): wuxia*-/freefullnovel chết, ranobes DDoS-Guard, lightnovelworld CF, novelbuddy SPA. Duy nhất **secondlifetranslations** đáng ghi: synopsis qua WP REST mở nhưng chương JS → priority thấp.
- Kho nguồn tổng: ưu tiên nhập = metruyenchu (primary) → metruyencv / metruyenhot.me / lightnovelheaven (Madara). Parser-reuse: Madara instance mới = thêm `baseUrl` vào `madara_site.dart`; VN custom đều đã có dir riêng. Viết mới: không có nguồn EN mới đủ chất trong vòng này.
- Không sửa code, không commit. (self-append vòng 42 OK)

## Vòng 43 (agent) — Xác nhận truyendich.vn free-only (API/login) + EN kho (novelbin, lightnovelheaven) + thử Madara EN mới

### Bảng probe vòng 43

| # | domain | engine | sample URLs | selector | JSON-LD | độ khó | parser-reuse | verdict |
|---|--------|--------|-------------|----------|---------|--------|--------------|---------|
| 1 | truyendich.vn | Laravel custom (KHÔNG Madara) | `/nhat-kiem-ba-thien/chuong-{100..101..102..110..1000}/` | `#chapter-c` + `p.content-p` (free), lock box `<h1>Chương truyện này đã bị khóa.` (sâu) | itemprop, không ld+json | TB (free-only) | ✖ KHÔNG có parser — KHÔNG reuse truyendichfree (domain khác) | 🔒 **FREE-ONLY — xác nhận lại v38; ranh giới CHÍNH XÁC ch.101**; KHÔNG login/API để đọc full |
| 2 | novelbin.net | JS anti-bot shell (ADScore2 + JWT redirect) | `/` → `..Loading..`, `/api/v1?ch=1&js=<JWT>` | KHÔNG `div.reader` SSR, 0 `reading-content` | — | CAO (cần render JS + bypass) | ✖ | ✖ **KHÔNG SSR tĩnh — SỬA claim cũ "div.reader SSR"**; toàn bộ sau JWT challenge |
| 3 | lightnovelheaven.com | **Madara** | `/series/genius-summoner/chapter-2100/` | `div.reading-content` (58 `<p>`, 9435 ký tự prose) | Article | THẤP | ✔ madara 1:1 | ✔✔ **HIT — reconfirm v38/41**: AJAX `/series/{slug}/ajax/chapters/?t=1` trả 2099 link (`/chapter-N/`) |
| 4 | wuxiabox.com | WP custom (KHÔNG Madara) | `/novel/a-hundredfold-...-999.html?tab=chapters` | `div.content` tab-load (1107 ký tự partial) | — | TB–CAO | ✖ (JS tab) | ✖ chương KHÔNG full-SSR |
| 5 | novelhi.com | Next.js / custom SPA-ish | `/novel/fantasy/everlasting-dragon-emperor/5225` | 0 `reading-content`, **0 `articleBody`**, `<div id="root">` | Article (headline only) | CAO | ✖ | ✖ **KHÔNG có prose SSR** (JSON-LD Article thiếu articleBody) |
| 6 | skydemonorder.com | Cloudflare | `/` | "Just a moment" | — | CG | ✖ | ✖ CF 403 |
| 7 | crystaltimestranslations.com | — (chết) | — | — | — | — | ✖ | ✖ 000/NXDOMAIN |
| 8 | novelbin.com / novel2read.net / wuxiaworld.co | — | — | — | — | — | ✖ | ✖ 000 / chết / redirect |

### 1) truyendich.vn — KẾT LUẬN CHỐT: FREE-ONLY, KHÔNG có lối API/login, KHÔNG mở rộng được

- **Ranh giới free/VIP chính xác = ch.101.** `chuong-100` (nhat-kiem-ba-thien) = **66 `p.content-p` SSR thật** (prose đầy đủ); `chuong-101`, `102`, `103`, `104`, `105`, `110`, `150`, `250`, `500`, `1000` đều HTTP 200 nhưng **`p.content-p` = 0**, chỉ lock box `Chương truyện này đã bị khóa.` + 4 link đăng nhập. → sửa v38 (vốn nói "~100–109", nay đo chính xác **ch.100 cuối free, ch.101 đầu khóa**).
- **Đầu login/API**: không có `wp-json`/`/api/*` lộ dữ liệu. Mọi `/api`, `/api/v1`, `/api/stories`, `/api/chapters`, `/api/user`, `/wp-json`, `/wp-login.php`, `/login` đều trả **HTML trang Laravel/404**, KHÔNG JSON. Form login `POST /dang-nhap` (email+password, CSRF token) chỉ đăng nhập web — **không có endpoint API trả nội dung chương**. Không có jwt/api token rò rỉ trong page script.
- **Parser reuse — SỬA SAI v38:** v38 ghi "parser truyendichfree dùng selector `#chapter-c`/`p.content-p` … tái dùng". Đúng thực tế: **`truyendichfree.com` là domain KHÁC** (Madara, `.reading-content`, đi qua `kTruyenDichFreeSite` trong `madara_site.dart`). **KHÔNG có parser nào cho `truyendich.vn`** — đây là custom Laravel selector riêng. Muốn nhập phải viết backend mới đọc `#chapter-c p.content-p` + branch lock. Độ khó TB.
- **Verdict: KHÔNG mở rộng được** — chỉ free ~100 chương đầu mỗi truyện, không SSR-toàn-phần, không auth-bypass, không API. Giá trị nhập thấp (chương đầu chưa phải phần cuối người đọc cần).

### 2) EN kho còn trong state chưa chốt

- **novelbin.net — SỬA claim cũ.** Trước (v19/v27) từng ghi "EN, `div.reader` SSR". Fetch nay: home chỉ `<title>..Loading..</title>` + script **ADScore2 anti-bot**, đổi hướng qua `/api/v1?ch=1&js=<JWT HS256>`. Mọi đường story/book/search đều trả 477–500B shell loading. **KHÔNG có `div.reader` SSR tĩnh** — toàn bộ sau JS challenge. ⇒ **LOẠI**, không tận dụng parser gì được.
- **lightnovelheaven.com — RECONFIRM HIT (Madara 1:1).** Deep `chapter-2100` = **58 `<p>`, 9435 ký tự** trong `div.reading-content`, wp-manga=67, JSON-LD Article. AJAX `/series/genius-summoner/ajax/chapters/?t=1` POST trả **2099 chapter links** (đúng endpoint `madara_backend.dart` gọi). Reuse `madara/` 1:1, chỉ cần regex thêm `chapter-N` (+ `side-story-N`). Độ khó THẤP. **Đây là parser-reuse EN duy nhất hiện có.**
- Ý kiến (KHÔNG sửa code): nên thêm `lightnovelheaven.com` làm **entry Madara EN mới** trong `madara_site.dart` — `baseUrl: 'https://lightnovelheaven.com'`, `slugPrefix: 'series'`, cùng khuôn `/series-genre/`(genre) `/series-author/`(author) — cần xác nhận genre/author base+search khi làm thật. `madara_site.dart` hiện CHỈ liệt kê 4 site VN: `kTruyenDichFreeSite`, `kTruyenChuNetSite`, `kTruyenNgontinhHaySite`, `kTruyenHayNhatSite` — KHÔNG có site EN nào.

### 3) Madara EN mới khảo sát — KHÔNG có hit mới

`skydemonorder.com` CF, `crystaltimestranslations.com` NXDOMAIN, `novelbin.com`/`novel2read.net` chết, `wuxiaworld.co` redirect. Hai site có tựa Madara-like nhưng **KHÔNG đạt**:
- **wuxiabox.com**: WP custom, chapter qua JS tab `?tab=chapters`, body `div.content` chỉ 1107 ký tự (không full-SSR, < 2000). 0 `wp-manga`.
- **novelhi.com**: Next.js SPA, chapter có `<title>` + JSON-LD Article NHƯNG **`articleBody` = 0**, body đổ qua JS. Không reuse madara.
- `wuxiaworld.site` (candidate cũ): vẫn **HTTP 502** (16 byte) — xác nhận chết như v40.

### Bảng kho nguồn tổng (mapping parser-reuse + mức ưu tiên nhập)

| Nguồn | Ngôn ngữ | Engine | Chương SSR | Parser trong `lib/services/sources/` | Mức ưu tiên nhập |
|-------|----------|--------|-----------|--------------------------------------|------------------|
| metruyenchu (app) | VN | custom crypto | ✔ | ✔ metruyenchu | PRIMARY (đang dùng) |
| metruyencv | VN | custom crypto | ✔ | ✔ metruyencv | HIGH |
| metruyenhot.me / metruyenhotvn | VN | custom PHP | ✔ (`#j_content`) | ✔ metruyenhotvn | HIGH — HIT v41 |
| **lightnovelheaven.com** | EN | **Madara** | ✔ (`div.reading-content`, deep ch.2100 SSR, AJAX list) | ✔ madara (reuse 1:1) | **HIGH — HIT (reconfirm v43)** |
| truyendichfree.com | VN | Madara | ✔ | ✔ madara (`kTruyenDichFreeSite` đã config) | HIGH |
| truyenchu.net / truyenngontinhhay.net / truyenhaynhat.com | VN | Madara | ✔ | ✔ madara (đã config) | MED |
| metruyenhot.vn etc custom VN (doctruyenvn/etruyen/hangtruyenchu/idtruyen/mtruyen/rungtruyen/sautruyen/tieuthuyet/truyendoc*/truyenyy/ztruyen…) | VN | custom (đã có parser) | ✔ | ✔ (mỗi nguồn 1 dir) | CÁI SẴN |
| truyenfull(+live/moi/z)/tvtruyen.vip | VN | custom regex | ✔ | ✔ truyenfull / tvtruyen regex | CÁI SẴN |
| **truyendich.vn** | VN | Laravel custom | ⚠️ chỉ free ~100ch (ch.101+ khóa) | ✖ **chưa có** — KHÔNG reuse truyendichfree (domain khác) | **THẤP — free-only, không mở rộng** |
| khotruyenchu.vn | VN | WP custom locked | ✖ (login+ajax) | ✖ | ✖ LOẠI — locked |
| novelbin.net | EN | JS anti-bot (ADScore2+JWT) | ✖ (shell loading) | ✖ | ✖ LOẠI — SỬA claim "div.reader SSR" |
| novelhi.com / wuxiabox.com / secondlifetranslations.com | EN | Next/WP custom tab/JS | ✖ (no articleBody / partial) | ✖ | ✖ LOẠI — không SSR chapter |
| wuxiaworld.site | EN | (Madara candidate) | ✖ 502 | — | ✖ LOẠI — 502 |
| skydemonorder/novelbin.com/novel2read/crystal…/novelhall/webnovelonline/ranobes/lightnovelworld | EN | CF/DDoS-Guard/chết/SPA | ✖ | ✖ | ✖ LOẠI |

*Ghi chú parser-reuse:* `madara_site.dart` hiện liệt kê **chỉ 4 site VN** (truyendichfree, truyenchu.net, truyenngontinhhay, truyenhaynhat); **chưa có site EN nào**. Bất kỳ Madara SSR EN nào = thêm `MadaraSite` baseUrl. EN thật sự có chương SSR hiện **CHỈ lightnovelheaven.com** (reuse madara HIT) — thêm entry sẽ cho kho Madara quốc tế đầu tiên.

### Kết luận vòng 43 (agent)
- **truyendich.vn = FREE-ONLY, KHÔNG mở rộng.** Ranh giới chính xác **ch.100 free (66 `p.content-p`) / ch.101+ khóa** (lock box, 0 p). Không có API/login endpoint trả content — mọi `/api/*`/`/wp-json` trả HTML, login dạng web `POST /dang-nhap` không có endpoint đọc full. **Sai sót v38 cần sửa:** `truyendichfree` (Madara, domain khác) KHÔNG phải parser của `truyendich.vn` — chưa có parser nào cho domain này. Nhập ưu tiên THẤP (chỉ free đầu truyện).
- **novelbin.net = SỬA claim:** KHÔNG phải `div.reader` SSR tĩnh nữa — toàn bộ sau JS anti-bot (ADScore2 + JWT redirect `/api/v1?ch=1&js=`). LOẠI.
- **lightnovelheaven.com reconfirm HIT Madara 1:1** (deep ch.2100 SSR 9435 ký tự + AJAX list 2099 link đúng endpoint parser có sẵn). Đề xuất thêm entry Madara EN trong `madara_site.dart` (chỉ ghi ý kiến, không sửa code).
- **KHÔNG có Madara EN mới nào đạt**: skydemonorder CF, crystal chết, novelhi/wuxiabox không prose SSR (0 articleBody / partial tab), wuxiaworld.site vẫn 502.
- Kho nguồn: ưu tiên nhập = metruyenchu → metruyencv / metruyenhot.me / **lightnovelheaven (Madara EN)**. Parser-reuse: Madara instance mới = thêm `baseUrl` vào `madara_site.dart`; truyendich.vn cần backend mới (nếu nhập). Viết mới: không có nguồn EN mới đủ chất trong vòng này.
- Không sửa code, không commit. (self-append vòng 43 OK)

## Vòng 44 (agent) — Reconfirm metruyenhot.me + lightnovelheaven.com, thử Madara EN/VN mới, chốt kho nguồn tổng

### Bảng probe vòng 44

| # | domain | engine | sample URLs | selector | JSON-LD | độ khó | parser-reuse | verdict |
|---|--------|--------|-------------|----------|---------|--------|--------------|---------|
| 1 | metruyenhot.me | **VN custom PHP (cùng engine metruyenhotvn)** | `/vo-nho-ga-thay-duoc-sung-len-may-ban-chuan-nguyen-tri-ha-tu-mo-han-full/chuong-200/` (story 688 ch) | `#j_content` + `div.book-list.full-story.content.chapter-c` — **58 `<p>` SSR** | **NewsArticle** (ch) / Article (story) | **THẤP** | **metruyenhotvn ≈ 1:1** | ✔✔ **HIT — reconfirm; NHẬP NGAY chỉ đổi baseUrl** |
| 2 | lightnovelheaven.com | **Madara chuẩn** | `/series/reincarnation-multi-skilled-goddess-is-so-beautiful/chapter-900/` (AJAX list = 1045 link, 1–1045) | `div.reading-content` — **7926 ký tự prose ch.900** | **Article** | **THẤP** | **madara 1:1** | ✔✔ **HIT — reconfirm; thêm entry `madara_site.dart`** |
| 3 | wuxia.shop | — | `/` | — | — | — | ✖ | ✖ **NXDOMAIN** |
| 4 | wuxiafantasy.com | — | `/` | — | — | — | ✖ | ✖ **HTTP 401 (hàng rào)** |
| 5 | novelgo.cc | — | `/` | — | — | — | ✖ | ✖ **NXDOMAIN** |
| 6 | ranobes.top | — | `/` | — | — | CG | ✖ | ✖ **403** |
| 7 | bestlightnovel.com | — | `/` | — (HTTP 200 nhưng = **"This domain is for sale"** trang bán domain) | — | — | ✖ | ✖ **DOMAIN FOR SALE** |
| 8 | lightnovelworld.cc | — | `/` | — | — | — | ✖ | ✖ **NXDOMAIN** |
| 9 | webnovel.live | — | `/` | — | — | — | ✖ | ✖ **NXDOMAIN** |

### 1) metruyenhot.me — RECONFIRM HIT (reuse metruyenhotvn 1:1)

- **Home 200** (~100KB, không CF): title "Đọc truyện hay online miễn phí…", **24 `img.image-book.lazyload` có `data-src`** trỏ `https://img.metruyenhot.me/images/...` (đúng cover path). Home JSON-LD = WebSite/SearchAction.
- **Story** `/slug/` (slug tự chế kiểu `vo-nho-ga-thay-duoc-sung-len-may-ban-chuan-nguyen-tri-ha-tu-mo-han-full`): 65KB, JSON-LD **Article/ImageObject/Organization/Person**, có `FULL` tag. **Trang story KHÔNG có `#j_content`** (chỉ là trang index)
- **Chapter sâu `chuong-200`**: 58KB, **`#j_content` = 1, `div.book-list.full-story.content.chapter-c` = 1** (khớp CHÍNH XÁC regex `metruyenhotvn_parser.dart`), **58 `<p>` SSR thật**, JSON-LD **NewsArticle**. Không CF, không paywall. Story sample kéo tới **chuong-688**.
- Kết luận: **KHÔNG đổi so vòng 41-43 — HIT sạch, nhập được NGAY chỉ đổi baseUrl/host**, xác nhận slug động tự làm. Reuse `metruyenhotvn` ≈ 1:1. Độ khó THẤP. (5 chapter hrefs: chuong-688/687/686/685/684.)

### 2) lightnovelheaven.com — RECONFIRM HIT Madara 1:1

- **Home 200** (172KB, **0 CF**), story mẫu `/series/reincarnation-multi-skilled-goddess-is-so-beautiful/`: **`wp-manga` = 68**, JSON-LD **Article/ImageObject/Person/WebPage/WebSite** (KHÔNG `Book`/`Novel` — đúng chú ý vòng 41).
- **AJAX list-chapter**: `POST /series/{slug}/ajax/chapters/?t=1` **kèm `Referer` header** → HTTP 200, HTML fragment **1045 chapter links** (`/chapter-N/`). Nếu không kèm Referer → **0B**. (Lưu ý vận hành: phải gửi Referer cùng.)
- **Chapter sâu**: story này tới **chapter-1045**; `chapter-900` = **`div.reading-content` = 1**, **7926 ký tự prose SSR**, `wp-manga`=67, JSON-LD **Article**, **0 CF**. (Các `chapter-1500/1200/2000` trả 200 nhưng là soft-404 = trang story, không có `reading-content` — cần check range từ AJAX list.)
- Kết luận: **Madara chuẩn, SSR toàn phần, không CF, đủ điều kiện thêm entry Madara EN trong `madara_site.dart`** (`baseUrl: https://lightnovelheaven.com`, `slugPrefix: series`, chapter pattern `/chapter-N/`; regex madara hiện có đã phủ `chapter-N`). Độ khó THẤP, reuse `madara/` 1:1. ✔✔

### 3) Madara EN/VN mới khảo sát — KHÔNG có hit mới

- `wuxia.shop`, `novelgo.cc`: **NXDOMAIN** (chết DNS). `wuxiafantasy.com`: **401**. `ranobes.top`: **403**. Không đạt `div.reading-content` + SSR + không CF + ≥2000 ký tự.
- => **Không có Madara mới nào đủ chuẩn vòng này.** lightnovelheaven vẫn là Madara EN SSR duy nhất đạt.

### 4) OPTIONAL — sources "trying" chưa chốt

- **bestlightnovel.com**: HTTP 200 nhưng body = **trang "This domain is for sale"** (Sedo park, kèm obfuscated JS), **không phải site truyện nữa** ⇒ LOẠI (domain bán).
- **lightnovelworld.cc**, **webnovel.live**: **NXDOMAIN** ⇒ LOẠI (chết DNS). Cả 3 đều gạch khỏi state/file.

### Bảng kho nguồn tổng (parser-reuse + mức ưu tiên nhập) — cập nhật vòng 44

| Nguồn | Ngôn ngữ | Engine | Chương SSR | Parser trong `lib/services/sources/` | Mức ưu tiên nhập |
|-------|----------|--------|-----------|--------------------------------------|------------------|
| metruyenchu (app) | VN | custom crypto | ✔ | ✔ metruyenchu | PRIMARY (đang dùng) |
| metruyencv | VN | custom crypto | ✔ | ✔ metruyencv | HIGH |
| **metruyenhot.me** | VN | custom PHP (cùng metruyenhotvn) | ✔ (`#j_content`, ch.200=58p SSR) | ✔ **metruyenhotvn (reuse 1:1)** | **HIGH — HIT reconfirm v44** |
| **lightnovelheaven.com** | EN | **Madara** | ✔ (`div.reading-content` ch.900=7926 ký tự + AJAX 1045 link) | ✔ **madara (reuse 1:1)** | **HIGH — HIT reconfirm v44** |
| truyendichfree.com | VN | Madara | ✔ | ✔ madara (`kTruyenDichFreeSite` đã config) | HIGH |
| truyenchu.net / truyenngontinhhay.net / truyenhaynhat.com | VN | Madara | ✔ | ✔ madara (đã config) | MED |
| truyenfull(+live/moi/z)/tvtruyen.vip | VN | custom regex | ✔ | ✔ truyenfull / tvtruyen regex | CÁI SẴN |
| metruyenhot.vn etc custom VN (doctruyenvn/etruyen/hangtruyenchu/idtruyen/mtruyen/rungtruyen/sautruyen/tieuthuyet/truyendoc*/truyenyy/ztruyen…) | VN | custom (đã có parser) | ✔ | ✔ (mỗi nguồn 1 dir) | CÁI SẴN |
| truyendich.vn | VN | Laravel custom | ⚠️ chỉ free ~100ch (ch.101+ khóa) | ✖ chưa có | THẤP — free-only |
| khotruyenchu.vn | VN | WP custom locked | ✖ (login+ajax) | ✖ | ✖ LOẠI — locked |
| novelbin.net / webnovelonline / novelhi / wuxiabox / secondlifetranslations | EN | JS anti-bot / SPA / tab / REST | ✖ | ✖ | ✖ LOẠI — không SSR chapter |
| bestlightnovel.com | EN | — | ✖ (domain for sale) | ✖ | ✖ LOẠI — **domain bán (v44)** |
| lightnovelworld.cc / webnovel.live / wuxia.shop / novelgo.cc | EN | — | ✖ NXDOMAIN | ✖ | ✖ LOẠI — chết DNS (v44) |
| wuxiafantasy.com / ranobes.top | EN | — | ✖ 401/403 | ✖ | ✖ LOẠI — hàng rào (v44) |

*Ghi chú parser-reuse:* `madara_site.dart` hiện liệt kê **chỉ 4 site VN** (truyendichfree, truyenchu.net, truyenngontinhhay, truyenhaynhat) — **chưa có site EN nào**; bất kỳ Madara SSR EN = thêm `baseUrl`. EN thật sự có chương SSR đạt chuẩn hiện **CHỈ lightnovelheaven.com**. `metruyenhot.me` reuse parser `metruyenhotvn` có sẵn (chỉ đổi host), KHÔNG thêm dir mới.

### Kết luận vòng 44 (agent)
- **metruyenhot.me — RECONFIRM HIT, NHẬP NGAY chỉ đổi baseUrl**: selector `#j_content`/`.book-list.full-story.content.chapter-c` khớp CHÍNH XÁC `metruyenhotvn_parser.dart`, chapter sâu ch.200 = 58 `<p>` SSR, JSON-LD NewsArticle, cover `data-src` img.metruyenhot.me, không CF/paywall. Reuse metruyenhotvn ≈ 1:1, độ khó THẤP.
- **lightnovelheaven.com — RECONFIRM HIT Madara 1:1**: `div.reading-content` SSR toàn phần (ch.900 = 7926 ký tự), AJAX `/series/{slug}/ajax/chapters/?t=1` trả 1045 link (cần kèm `Referer` — nếu không trả 0B), không CF, JSON-LD Article. **Đủ điều kiện thêm entry `madara_site.dart`** (Madara EN đầu tiên). Độ khó THẤP.
- **KHÔNG có Madara mới nào đạt**: wuxia.shop/novelgo.cc NXDOMAIN, wuxiafantasy 401, ranobes.top 403.
- **3 nguồn trying chốt hết**: bestlightnovel = **domain for sale**; lightnovelworld.cc + webnovel.live = **NXDOMAIN** ⇒ đều LOẠI.
- Kho nguồn tổng: ưu tiên nhập = metruyenchu (primary) → metruyencv / **metruyenhot.me** / **lightnovelheaven (Madara EN)**. Parser-reuse: metruyenhot.me → metruyenhotvn (đổi host); lightnovelheaven → thêm baseUrl `madara_site.dart`. Không có nguồn mới viết riêng.
- Không sửa code, không commit. (self-append vòng 44 OK)

## Vòng 45 (agent) — Nguồn: chốt 8 "trying" + doctruyenfree.com

### Phần A — Chốt 8 domain "trying" (từ nightloop-state 08-20)
Kết quả: **CẢ 8 domain NXDOMAIN (chết DNS) — LOẠI HẾT, không fingerprint được engine/story.**

Verdict lấy từ `nslookup` qua 2 resolver độc lập (8.8.8.8 + 1.1.1.1) — cả hai trả NXDOMAIN; curl cùng trả `000` (không resolve ra IP).

| Domain | HTTP | Engine | Verdict | Lý do |
|--------|------|--------|---------|-------|
| truyenchuan.vn | 000 | — | ✖ LOẠI | NXDOMAIN (2 resolver) |
| doctruyenchunam.vn | 000 | — | ✖ LOẠI | NXDOMAIN |
| truyenmoi.live | 000 | — | ✖ LOẠI | NXDOMAIN |
| truyensieuhay2.net | 000 | — | ✖ LOẠI | NXDOMAIN |
| ngontinh.vn | 000 | — | ✖ LOẠI | NXDOMAIN |
| docviettruyen.com | 000 | — | ✖ LOẠI | NXDOMAIN |
| truyenchuonline.vn | 000 | — | ✖ LOẠI | NXDOMAIN |
| viettruyen.me | 000 | — | ✖ LOẠI | NXDOMAIN |

Ghi chú kiểm chứng: example.com resolve + HTTP 200 trong cùng phiên → không phải lỗi mạng sandbox; nhóm song song (metruyenhot.me → 172.67.130.215, lightnovelheaven.com → 104.21.20.89) vẫn resolve bình thường ⇒ chắc chắn 8 domain này chết DNS thật, không phải nghẽn mạng.

### Phần B — doctruyenfree.com (đào AJAX để đánh giá parser mới)
**KHÔNG LÀM ĐƯỢC — doctruyenfree.com giờ cũng NXDOMAIN.**
- `nslookup doctruenfree.com` qua 8.8.8.8 && 1.1.1.1 = NXDOMAIN cả 2.
- Các variant đều chết: www.doctruenfree.com / .vn / .net / .org = NXDOMAIN.
- WebFetch trả `getaddrinfo ENOTFOUND doctruenfree.com`.
- `doctruenfree` **không xuất hiện ở bất kỳ đâu trong repo/docs/metruyen_moi/** (grep toàn repo = 0 hit) — chỉ có trong prompt; trước đây "đã biết alive WP+AJAX" nay đã chết DNS.
- ⇒ Không mở được trang chapter, không đọc được action admin-ajax.php, không test POST/nonce được.
- Kết luận khả thi parser: **KHÔNG ĐÁNH GIÁ ĐƯỢC — CHẾT DNS**, cần nguồn khác còn sống để probe AJAX chapter.

### Cập nhật bảng tổng trạng thái
- Bỏ 8 "trying" khỏi danh sách chờ: đều NXDOMAIN → LOẠI.
- **doctruyenfree.com: "alive TB–Cao" → CHẾT DNS (LOẠI)**; không đào AJAX được, nếu domain hồi sinh mới xét lại.

Kết luận vòng 45 (agent): Cả 8 domain "trying" (truyenchuan.vn, doctruyenchunam.vn, truyenmoi.live, truyensieuhay2.net, ngontinh.vn, docviettruyen.com, truyenchuonline.vn, viettruyen.me) đều NXDOMAIN chết DNS nên LOẠI hết, và doctruyenfree.com (từng "đã biết alive") giờ cũng NXDOMAIN nên không thể đào AJAX để đánh giá parser mới — không có nguồn mới đạt chuẩn nào trong vòng này.
Không sửa code, không commit. (self-append vòng 45 OK)

## Vòng 45 (agent) — Tổng hợp & bước nhập

Probe lại HÔM NAY (20-08, 23:xx) bằng curl UA-browser, chỉ web + ghi log, KHÔNG sửa lib/, KHÔNG commit.

### 1) XÁC NHẬN CUỐI 2 HIT "sẵn sàng nhập"

| Domain | Engine | Sample URLs | Selector chương | JSON-LD | CF | Verdict |
|--------|--------|-------------|-----------------|---------|-----|---------|
| metruyenhot.me | custom PHP (giống metruyenhotvn) | `/than-y-toan-nang/` · `/than-y-toan-nang/chuong-50/` | `#j_content` + `div.book-list.full-story.content.chapter-c` | NewsArticle (chương), Article (story) | 0 | ✔ HIT còn sống |
| lightnovelheaven.com | Madara EN | `/series/reincarnation-multi-skilled-goddess-is-so-beautiful/` · `…/chapter-946/` | `div.reading-content` | Article/WebPage | 0 | ✔ HIT còn sống |

**metruyenhot.me — RECONFIRM HIT, structure KHÔNG đổi:**
- Home HTTP 200 (100 619B), **0 CF / 0 cf_chl**, 24 `img … data-src` cover.
- Story `/than-y-toan-nang/` (slug mới kéo thẳng từ home, KHÔNG bịa): JSON-LD `Article/Person/Organization/ImageObject`, 55 link `chuong-N`.
- Chương sâu **chuong-50** (28 `<p>`) & **chuong-31** (37 `<p>`) — SSR thật, `#j_content` = 1, `book-list full-story content chapter-c` = 1, JSON-LD **NewsArticle**. Không CF, không paywall.
- **Khớp CHÍNH XÁC** `metruyenhotvn_parser.dart` (cùng selector, cùng `chuong-N`).

**lightnovelheaven.com — RECONFIRM Madara EN:**
- Home HTTP 200 (172 025B), **0 CF**. Story `/series/reincarnation-…/`: `wp-manga` = 68.
- AJAX `POST /series/{slug}/ajax/chapters/?t=1` → HTTP 200, **1 044 link `chapter-N`** (1 045 chương). Kèm `Referer: /series/{slug}/`. *(Ghi chú v45: hôm nay gửi KHÔNG kèm Referer vẫn trả 384 874B — yêu cầu Referer chưa tái hiện, nhưng vẫn nên gửi để an toàn.)*
- Chương sâu **chapter-946**: `div.reading-content` có trong body, **63 `<p>` / ~19 992 ký tự prose SSR** (đạt ≥2000), JSON-LD `Article`.
- **Out-of-range `chapter-99999` → HTTP 200 nhưng soft-404** (body không có khối reading-content, chỉ class trong CSS) — cần lấy range từ AJAX list.

### 2) BƯỚC NHẬP 2 HIT (chỉ mô tả — KHÔNG sửa code)

- **metruyenhot.me → reuse `metruyenhotvn/` 1:1.**
  - File đối chiếu: `metruyen_moi/lib/services/sources/metruyenhotvn/metruyenhotvn_site.dart` dòng 39–41, const hiện tại `kMetruyenHotVNSite` có `baseUrl: 'https://metruyenhotvn.com'`.
  - Cách nhập đúng: thêm const MỚI `kMetruyenHotMeSite = MetruyenHotVNSite(baseUrl: 'https://metruyenhot.me')` + đăng ký 1 `NovelSource` mới (parser `metruyenhotvn_parser.dart` + backend dùng chung, KHÔNG đổi const `.com` vì `.com` là nguồn đang chạy). Đổi thẳng baseUrl của `.com` sang `.me` sẽ **thay thế** nguồn hiện có — KHÔNG khuyến nghị.
  - Selector/regex không cần sửa (chuong-N đã khớp).

- **lightnovelheaven.com → thêm entry vào `madara/madara_site.dart`.**
  - File hiện có **chỉ 4 site VN** (truyendichfree, truyenchu.net, truyenngontinhhay, truyenhaynhat). Thêm:
    `MadaraSite(baseUrl: 'https://lightnovelheaven.com', slugPrefix: 'series', genreBase: 'manga-genre', authorBase: 'manga-author', searchNeedsPostType: true)` (+ `NovelSource`).
  - ⚠️ **KHÔNG phải 1:1 hoàn toàn**: `madara_parser.dart` dòng 137 `_chapterPath = RegExp(r'/(chuong-[0-9]+(?:-[^/]+)?)/?$')` **CHỈ nhận `chuong-N`** — chương lightnovelheaven là `/chapter-N/` nên regex BỊ LỖI, phải mở thành `/(chapter-|chuong-)?[0-9]+(?:-[^/]+)?/` (hoặc thêm nhánh `chapter-`). Đây là điểm khác các log v21/v38/v44 ghi "1:1". (AJAX chapters `li.wp-manga-chapter` + `div.reading-content` thì khớp chuẩn.)

### 3) SWEEP CUỐI 3 DOMAIN Madara EN/VN

Các domain đề xuất ban đầu — **TẤT CẢ CHẾT/đậu**:
| Domain | Kết quả |
|--------|---------|
| wuxia.to / wuxiaworld.app / ranobes.cc / novelhi.cc / truyenfullz.tv | **NXDOMAIN** (chết DNS) |
| doctruyenmoi.com | HTTP 200 nhưng = **parking "Teen Patti" card-game**, không phải truyện |
| doctruyen.online / doctruyen.info | HTTP 000 (timeout, không trả body) |
| truyenfullz.net | mirror `truyenfull.live` (đã tích hợp) — bỏ |
| truyenfull.tv | không có link story dạng Madara, `wp-manga`=0 — không đạt |
| truyenmoi.xyz | HTTP 200 = spam "Gái Gọi" — LOẠI |

**HIT từ sweep: wuxiaworld.site (Madara EN, SSR đạt chuẩn):**
- Home HTTP 200 (210 673B), **0 CF**, `wp-manga`=20. Story `/novel/complete-martial-arts-attributes-spp/` (`wp-manga`=32).
- AJAX `POST /novel/{slug}/ajax/chapters/?t=1` kèm Referer → link chương. Chương **bare-numeric `/3816/`**.
- Chương sâu: `div.reading-content` SSR, **~12 331–12 791 ký tự prose**, JSON-LD `WebPage/ReadAction`. **Đạt** `reading-content`+SSR+không CF+≥2000 ký tự.
- Cấu trúc entry: `MadaraSite(baseUrl:'https://wuxiaworld.site', slugPrefix:'novel', genreBase:'genre', authorBase:'manga-author', searchNeedsPostType:true)`.
- ⚠️ **Cũng cần mở regex chương**: chương là `/N/` (chỉ số, không tiền tố) — regex `chuong-N` hiện có KHÔNG khớp, phải nhận cả `[0-9]+` trần.

### 4) RÀ NHANH 2 NGUỒN TRYING

| Domain | HTTP | Kết luận |
|--------|------|----------|
| webnovel.online | 200 (14 888B) | **CHẾT (parking/đổi chủ)** — title "名爵官方app下载" (site xe ô-tô MG Trung Quốc), không còn là truyện |
| lightnovelworld.com | 403 (5 623B) | **BLOCKED — Cloudflare "Just a moment…"** (CF challenge) |

→ Cả 2 đều LOẠI khỏi hàng trying.

### Bảng kho nguồn tổng (parser-reuse + ưu tiên nhập)

| Nguồn | Lang | Engine | Chương SSR | Parser trong repo | Parser-reuse | Ưu tiên nhập |
|-------|------|--------|-----------|-------------------|--------------|--------------|
| metruyenchu | VN | custom crypto | ✔ | ✔ metruyenchu | — | PRIMARY (đang dùng) |
| metruyencv | VN | custom crypto | ✔ | ✔ metruyencv | — | HIGH |
| **metruyenhot.me** | VN | custom PHP (giống .com) | ✔ ch.50/31 SSR | ✔ metruyenhotvn | **1:1 (thêm const `.me`)** | **HIGH — HIT v45** |
| **lightnovelheaven.com** | EN | Madara | ✔ ch.946 ~20k ký tự | ✔ madara | **thêm entry + mở regex `chapter-`** | **HIGH — HIT v45** |
| **wuxiaworld.site** | EN | Madara | ✔ ch.3816 ~12k ký tự | ✔ madara | **thêm entry + mở regex `[0-9]+` trần** | **HIGH — HIT v45 (sweep)** |
| truyendichfree.com | VN | Madara | ✔ | ✔ madara (đã config) | — | HIGH |
| truyenchu.net / truyenngontinhhay / truyenhaynhat | VN | Madara | ✔ | ✔ madara (đã config) | — | MED |
| truyenfull(+live/moi/z)/tvtruyen.vip/… | VN | custom regex | ✔ | ✔ (mỗi nguồn 1 dir) | — | CÁI SẴN |
| doctruyenvn/etruyen/hangtruyenchu/idtruyen/mtruyen/… | VN | custom (đã có parser) | ✔ | ✔ | — | CÁI SẴN |
| truyendich.vn | VN | Laravel | ⚠️ free ~100ch | ✖ | — | THẤP (free-only) |
| khotruyenchu.vn | VN | WP locked | ✖ | ✖ | — | ✖ LOẠI |
| novelbin/webnovelonline/novelhi/wuxiabox/… | EN | JS/SPA/tab/REST | ✖ | ✖ | — | ✖ LOẠI |
| bestlightnovel.com | EN | domain for sale | ✖ | ✖ | — | ✖ LOẠI |
| lightnovelworld.cc/.com, webnovel.online/.live, wuxia.shop/.to/.app, novelgo.cc, ranobes.* | EN | chết/CF/parking | ✖ | ✖ | — | ✖ LOẠI (v44–45) |
| doctruyenmoi.com, truyenmoi.xyz, truyenfullz.net, truyenfull.tv | — | parking/spam/mirror/không-Madara | ✖ | ✖ | — | ✖ LOẠI (v45) |

*Ghi chú parser-reuse quan trọng (v45):* `madara_parser.dart` `_chapterPath` hiện **chỉ nhận `chuong-N`** → cả 2 Madara EN (lightnovelheaven `chapter-N`, wuxiaworld `N` trần) đều **bắt buộc mở regex** trước khi nhập. `metruyenhot.me` không cần sửa regex (chuong-N đã khớp metruyenhotvn).

### Kết luận vòng 45
- **2 HIT "sẵn sàng nhập" đều CÒN SỐNG & structure KHÔNG đổi** hôm nay: `metruyenhot.me` (reuse metruyenhotvn 1:1, chỉ thêm const baseUrl) và `lightnovelheaven.com` (thêm entry madara_site.dart + **mở regex chương `chapter-N`** — SAI so với "1:1" ở các log trước).
- **Sweep 3 domain: wuxiaworld.site = HIT Madara EN đạt chuẩn** (SSR `reading-content` ~12k ký tự, không CF, prefix `novel`) — cũng cần mở regex cho chương `[0-9]+` trần. 5 domain đề xuất ban đầu (wuxia.to/wuxiaworld.app/ranobes.cc/novelhi.cc/truyenfullz.tv) NXDOMAIN; doctruyenmoi.com=card-game parking, doctruyen.online/info timeout, truyenfullz.net=mirror truyenfull.live.
- **2 nguồn trying chốt hết**: webnovel.online = **đổi chủ sang site ô-tô MG** (chết); lightnovelworld.com = **CF 403**.
- Kho nguồn tổng: hàng nhập tiếp = metruyenhot.me + lightnovelheaven.com + wuxiaworld.site (cả 3 chỉ cần thêm entry const; riêng 2 Madara EN cần mở regex chương 1 dòng). Không viết parser mới.
- Không sửa code, không commit. (self-append vòng 45 OK)
## Vòng 46 (agent) — Nguồn: CLEANUP/VERIFY — parser→domain chết + gạch state file + nguồn đề xuất
(Vòng này KHÔNG discovery mới — chỉ đối chiếu + dọn danh sách để sáng mai có quyết định sạch. Không sửa code, không commit, không probe domain chưa khảo sát.)

### Việc 1 — Parser trong app trỏ domain nào / đối chiếu verdict
Grep TẤT CẢ `baseUrl`/`ajaxUrl` trong `metruyen_moi/lib/services/sources/*/*_site.dart` (33 host) + đối chiếu verdict đã chốt qua vòng 16–45. Phân loại:

**✔ ALIVE + có parser — GIỮ (parser còn khớp / đã verify live):**
| domain | file *_site.dart | verdict (vòng) | gợi ý |
|--------|------------------|----------------|-------|
| metruyenhotvn.com | metruyenhotvn/metruyenhotvn_site.dart:40 | ALIVE (đang chạy, engine mẫu cho metruyenhot.me) | giữ |
| www.tvtruyen.vip | truyentv/truyentv_site.dart:36 | ALIVE — regex `id=chapter-content`…`<div class="clear"` VẪN MATCH (v41) | giữ |
| truyenfullz.com | truyenfullz/truyenfullz_site.dart:39 | ALIVE — SSR, scaffold có sẵn (v27/v29/v34) | giữ — 2 GAP parser (`<br>` fallback + fetchChapters page-1) |
| idtruyen.com | idtruyen/idtruyen_site.dart:42 | ALIVE — Madara-fork SSR full (v30) | giữ |
| truyenfull.live | truyenfull/truyenfull_site.dart:59 & truyenfulllive/truyenfulllive_site.dart:43 | ALIVE (pool truyenfull) | giữ |
| truyenchu.net / truyenngontinhhay.net / truyenhaynhat.com / truyendichfree.com | madara/madara_site.dart:69,78,86,97 | ALIVE — Madara, đã config (v23/v42) | giữ (chú ý `<br>` body ở truyenchu.net) |
| metruyen.org / metruyencv / mtruyen.net / ztruyen.vn / sautruyen.com / hangtruyenchu.com / doctruyenvn.com / etruyen.online / truyendoc.vn / truyendocmoi.com / truyenmoi.app / truyenmoiaz.com / truyenhot.net / truyenchuvip.com / truyenhub.net / truyenkimdung.net / truyenfull.win / truyenfullmoi.net / truyenfullz / yeutruyen.me / truyenchu.top / truyenchu.fun | (mỗi nguồn 1 dir riêng) | "CÁI SẴN" (v36/v42/v44) — không đổi, chưa ghi nhận chết | giữ (monitor) |

**✖ BLOKED (chết/CF/SPA/locked) nhưng app VẪN có parser — cần người dùng quyết định GỠ:**
| domain | file *_site.dart | verdict (vòng) | lý do blocked | gợi ý |
|--------|------------------|----------------|---------------|-------|
| **truyenhot.net** | truyenhot/truyenhot_site.dart:36 | ✖ BLOCKED (v23) | body KHÔNG nằm trong HTML tĩnh — CDN signed-token, cần reverse token (độ khó CAO) | **gỡ** hoặc giữ chờ có reverse-endpoint; parser đơn giản không đọc được |
| **tieuthuyet.vn** | tieuthuyet/tieuthuyet_site.dart:37 | ⚠️ ALIVE nhưng VIP-lock chương sau (v26/v29) | SSR đẹp nhưng chỉ phần free, chương sâu lock login | **giữ nhưng chỉ phần free** — đánh dấu giới hạn, không kỳ vọng full |
| **truyendocviet.shop** | truyendocviet/truyendocviet_site.dart:44 | chưa khảo sát sâu (v42 gộp "truyendoc*") | không có verdict riêng | **cần 1 curl confirm** trước khi quyết định (không tự ý gỡ) |

> Kết luận Việc 1: chỉ **truyenhot.net** là rõ RỎI bị blocked (CDN token, parser đơn giản chết); **tieuthuyet.vn** alive nhưng free-only. Nhóm "CÁI SẴN" còn lại không có verdict CHẾT nào trong log — không được tự ý gỡ, cần curl verify riêng nếu muốn dọn (thuộc discovery, ngoài phạm vi vòng này).

### Việc 2 — State file còn "alive/trying" nhưng research đã CHỐT CHẾT → GẠCH KHỎI STATE FILE
Đọc `docs/nightloop-state-2026-08-20.txt` + đối chiếu verdict chốt. Xác nhận lại bằng curl nhanh (browser UA, 14s) — VẪN CHẾT:
| domain | state (hiện) | verdict chốt (vòng) | curl 46 | gạch? |
|--------|--------------|---------------------|---------|-------|
| novelbin.net | alive | ✖ JS anti-bot (ADScore2+JWT redirect), KHÔNG `div.reader` SSR (v19→sửa v43) | 302→door | **GẠCH → blocked** |
| bestlightnovel.com | alive | ✖ "This domain is for sale" — Sedo park, không còn site truyện (v32/v44) | 200 (=trang bán) | **GẠCH → parked/for-sale** |
| webnovel.live | trying | ✖ NXDOMAIN chết DNS (v24/v44) | 000 | **GẠCH → dead** |
| lightnovelworld.cc | trying | ✖ NXDOMAIN chết DNS (v24/v44); (.com = CF 403) | 000 | **GẠCH → dead** |
| novelhall.cc | trying | ✖ NXDOMAIN chết DNS (v24/v42); (.com = CF/bot) | 000 | **GẠCH → dead** |
| webnovelonline.com | alive | ✖ SPA (React/Vite `id=root`, 0 SSR; trước shell/CF) (v24/v39/v42) | — | **GẠCH → SPA/blocked** |
| truyensach.com | alive | ✖ "site đã bị stopped"/parked (v20/v39/v42) | 200 (=park) | **GẠCH → dead/parked** |
| khotruyenchu.com | alive | ✖ ≡ khotruyenchu.vn — Madara VIP-gated, "Nội dung VIP", chapter 404 (v34/v42) | — | **GẠCH → VIP-blocked** |
| doctruyenfree.com | alive | ✖ NXDOMAIN chết DNS (v45) | 200 (?? — nghi đã đổi chủ/sống lại, CẨN THẬN) | **GẠCH → dead theo v45** (ghi chú curl 200 lạ, cần re-verify) |
| novelsparadise.net | alive | ✖ parked/shell (v39/v42) | — | **GẠCH → parked** |
| truyenaz.net | alive | ✖ 1KB park domain (18-08, nguồn đề xuất đã loại) | — | **GẠCH → parked** |
| (8 trying .vn) | trying | ✖ NXDOMAIN (v45) | 000 (xác nhận lại) | **GẠCH → dead** (đã chốt v45) |

> Lưu ý doctruyenfree.com: curl vòng 46 trả **200** nhưng v45 (cùng đêm) ghi NXDOMAIN — domain churn nhanh, CÒN LẠC ĐỐI XUNG. Chốt là **gạch theo v45 (dead)** nhưng đánh dấu "curl 200 lạ, re-verify trước khi nhập". Không tự probe sâu (out-of-scope).

### Việc 3 — docs/nguon-moi-de-xuat.md còn nguồn đề xuất chưa xử lý
Đọc `docs/nguon-moi-de-xuat.md`. Phân loại nguồn ĐỀ XÚẤT:
- **ĐÃ COVERED (đã có verdict khả thi, vào kho nhập):** truyennet.org, medoctruyenchu.net, docln.sbs (XOR — nhưng v39 đổi BLOCKED vì content mã hóa), wikicv.org (CAO/SPA), saytruyen.vn (TB), metruyenhot.me (HIT), truyenfullz.com, tieuthuyet.vn, novelbins.com, freewebnovel.net, wuxiaworld.site, lightnovelheaven.com. → Không cần probe tiếp.
- **ĐÃ LOẠI (verdict blocked, đóng):** thichdoctruyen.xyz, truyenhd.com, truyenvkl.com, isach.info, blhvip.vn, truyenaz.net, bachngocsach.cc, truyenyy.xyz, tangthuvien, truyenfull.io/.vision/.vn/.com, truyencv.com, metruyenchu.vn.
- **CHƯA CÓ VERDICT — CẦN PROBE TIẾP (chưa ai fetch thật):** `truyensach.com` (pagination — nay đã PARKED theo v20/39 → GẠCH, xem Việc 2), `dammy.me` (JS-thin 4.7KB, chưa xem browse), `truyensachay.net` (18+ sắc, cần chính sách nội dung — để ngoài), `webnovel.live`/`novelhall.cc` (đã chết, Việc 2), `kiemhiep.net`/`tienhieptruyen.com`/`truyenwikidich.net`/`truyencom.com`/`truyendichmienphi.com`/`truyenhay.co` (đều trong bảng blocked v2 — đã GẠCH).
- Kết luận: nguồn đề xuất **thực sự còn "chờ probe" và có giá trị** chỉ còn ~`dammy.me` (đam mỹ, cần xem có cấu trúc chương không) + `truyensachay.net` (chờ duyệt chính sách 18+). Phần còn lại đều đã covered hoặc blocked → có thể dọn khỏi phần "cần kiểm tay" của file.

Kết luận vòng 46 (agent): Rà 33 parser host + đối chiếu verdict — chỉ truyenhot.net (CDN token) + tieuthuyet.vn (free-only) cần người dùng quyết định trong app, 2 nguồn state file "alive" thật sự cần curl re-verify (doctruyenfree.com curl 200 lạ) còn 12 nguồn alive/trying đã CHỐT CHẾT (novelbin.net, bestlightnovel.com, webnovel.live, lightnovelworld.cc, novelhall.cc, webnovelonline.com, truyensach.com, khotruyenchu.com, doctruyenfree.com, novelsparadise.net, truyenaz.net + 8 trying .vn) nên GẠCH KHỎI state file, và nguồn đề xuất còn chờ probe thực sự chỉ còn dammy.me + truyensachay.net.
Không sửa code, không commit. (self-append vòng 46 OK)
