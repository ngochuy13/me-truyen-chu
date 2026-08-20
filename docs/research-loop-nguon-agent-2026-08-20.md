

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
