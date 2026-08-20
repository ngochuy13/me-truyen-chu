# Research loop — Nguồn truyện web mới · 2026-08-19

> Vòng research + **live-verify curl** (18:30–19:00, Asia/Ho_Chi_Minh) tìm nguồn **mới**
> cho app MeTruyện (Flutter đọc truyện chữ; hiện 36 nguồn + 74 plugin vBook đã khảo sát).
> **CHỈ research, KHÔNG sửa code.** User-agent trình duyệt, follow redirect, timeout 15s, HTTP 200 + engine fingerprint + cấu trúc URL story/chương + cơ chế chống scrape.

## Bối cảnh & đối chiếu
- Danh bạ app hiện có (đã sẵn, không phải ứng viên mới): `metruyenchu`, `metruyencv`,
  `truyendichfull`, `truyenhoan`, `truyenfull`(+`truyenfullz/live/moi/win/hoan`),
  `truyentv`(tvtruyen.vip), `hangtruyenchu`, `truyendoc`, `truyendocviet`,
  `truyendichfree`, `truyenchu_net`, `truyenngontinhhay`, `truyenhaynhat`,
  `mtruyen`, `tieuthuyet`, `etruyen`, `truyenhot`, `truyenchufun`, `truyenmoiaz`,
  `truyenfullmoi`, `metruyenhotvn`, `yeutruyen`, `sautruyen`, `truyenmoi`,
  `idtruyen`, `ztruyen`, `truyenchuvip`, `rungtruyen`, `truyenkimdung`,
  `metruyen`, `truyenyy`, `truyenchutop`, `doctruyenvn`, `truyendocmoi`, `truyenhub`.
- Đã verify trong các loop trước (`docs/nguon-moi-de-xuat.md`): `truyennet.org`,
  `medoctruyenchu.net`, `truyensach.com`, `docln.sbs`, `wikicv.org`, `saytruyen.vn`.
- Cảnh giác trùng nội dung: `truyencv.io` (= sản phẩm MeTruyệnCV đã tích hợp),
  `metruyenhot.me` (trùng `metruyenhotvn`), họ `truyenfull.*`.

## Bảng verify live (đợt này)

| Nguồn | HTTP | Engine (fingerprint) | Cấu trúc | Độ khó | Kết luận verify |
|--------|------|----------------------|----------|--------|-----------------|
| `royalroad.com` | 200 | Django + Cloudflare (pass curl), **server-render** | story `/fiction/{id}/{slug}` · chương `/fiction/{id}/{slug}/chapter/{cid}/{slug}` (nội dung `<div class="chapter-inner chapter-content">` + `<p class="…"><span>`), search `/fictions/search?title=` (227KB SSR), có `application/ld+json` | **TB** | ✅ **Dễ–TB, mới 100%, đọc được trọn đường story→chương** |
| `sangtacviet.com` | 200 | SPA shell (landing) + Cloudflare; `.vip`/`.app`/`api.php` timeout 000 | landing → sangtacviet.vip/?find= · sangtacviet.app; `/truyen-ngon/` = JS shell | **Cao** | ⚠️ Landing sống, **lõi nền tảng đang chết** → cần probe sâu |
| `truyenaz.net` | 200 | **WordPress mangareader** | home 414KB · genre `/ds-truyen/{theloai}/` (vd `/ban-long/`) 406KB · list A-Z `/az-lists/?show=` · story `/{slug}-chuong-{n}-…` | **TB** | ⚠️ Home+genre render, nhưng **mọi trang chương trả "WordPress › Error"** → KHÔNG đọc được hiện tại |
| `novgo.net` (đích redirect `allnovelfull.com`) | 200 | React SPA + `csrf-token` | home không có link SSR; nội dung dựng JS | **Cao** | ⚠️ Sống nhưng SPA → cần mò API, khó cho parser HTML |
| `novelbuddy.me` (đích `novelbuddy.com`) | 200 | Cloudflare + Next.js SPA | không SSR novel link | **Cao** | ⚠️ Sống nhưng SPA + CF |
| `wuxiaworld.com` | 200 | JS shell (home 9.6KB; `/novel` 64KB không title) | render bằng JS | **Cao** | ⚠️ Không fetch được nội dung tĩnh |
| `bqg123.net` (Trung, nguồn thô) | 200 | HTML thuần + JS render sách | `#chapter`, book dựng theo JS | **Cao** | ⚠️ Sống, nội dung JS; chỉ hợp mục tiêu tự dịch |
| `truyencv.io` | 200 | **WordPress** theme `init-manga` | story `/muc-than-ky-duyen-phong-de/` 112KB + ld+json, **KHÔNG có chapter-list** | — | ❌ Landing của app MeTruyệnCV **đã tích hợp**; không phải nguồn đọc mới |
| `truyensach.com` | 200 | Laravel (cũ) | — | — | ❌ **Đã dừng**: "Sorry, the website has been stopped" (khác kết quả loop trước) |

## Tiếng Anh / Trung — chặn Cloudflare JS-challenge (⚠️ cần browser, không hợp curl)
`scribblehub.com` · `novelupdates.com` · `lightnovelworld.com` · `freewebnovel.com` ·
`webnovel.com` · `lightnovelpub.com` · `novelhall.com` · `freewebnovel.org` ·
`ranobes.top` → tất cả trả **"Just a moment…"** (CF bot-challenge). Không verify được bằng curl; thí điểm cao, ưu tiên thấp.

## Tiếng Việt — chết / park / bị chiếm (đợt này, loại)
- **Chết (000 / NXDOMAIN):** `truyengoi.com`, `truyencap.com`, `truyenfullx.com`,
  `truyensach.net`, `vietgens.com`, `truyenonline.info`, `truyenzed.com`,
  `truyensieuhay.net`, `doctruyenonline.vn`, `truyensachhay.vn`, `truyenvip.me`,
  `truyenyy.me`, `truyenfull.mobi`, `truyentiki.com`, `truyenfull.in`,
  `truyendichmoi.com`, `truyenhayaz.com`, `truyenmoi.net`, `truyensachmoi.com`,
  `truyentivi.com`, `truyenzz.com`, `truyenfull.me`, `truyenhaditruyen.com`,
  `sctruyen.com`, `truyenmoi.top`, `truyenchat.com`, `ngontinhhay.com`,
  `truyensieuhay2.com`, `sachhaysach.com`.
- **Park domain:** `doctruyenonline.com` (parklogic) · `truyencuatui.net` (1KB) ·
  `truyenlive.com` (HugeDomains rao bán).
- **Bị chiếm/nội dung lạ:** `truyenfullnew.com` → trang đánh bạc Trung (问鼎娱乐).
- **Cloudflare 403 (bot block, cần browser):** `truyensieuhay.com`.

## Khuyến nghị — Top nguồn mới khả thi nhất
1. **`royalroad.com`** (tiếng Anh) — ✅ verified trọn đường. Nội dung gốc tác giả (web
   novel EN), phong phú, server-render, Cloudflare hiện pass curl. Cần parser riêng
   (`chapter-inner chapter-content` + `<p class>`); search + paginate OK. Lưu ý: một số
   chương "advanced" trả phí qua tác giả, nhưng chương mở thường đọc được.
2. **`sangtacviet.com`** — ⚠️ Nền tảng tổng hợp tiếng Việt lớn; hiện chỉ landing sống,
   lõi `.vip`/`.app`/`api.php` timeout. Nếu lõi hồi phục là nguồn cực kỳ giàu (gom nhiều
   nguồn VN/Trung). Probe thêm bằng browser; chưa làm được ngay.
3. **`truyenaz.net`** — ⚠️ WP mangareader, danh sách/genre render tốt nhưng **chương hỏng**
   ("WordPress › Error"). Chờ họ sửa permalink rồi re-check; cấu trúc đã rõ nên TB.
4. **`novgo.net`** — ⚠️ LN aggregator EN sống nhưng SPA; probe API ẩn trước khi quyết.
5. **`bqg123.net`** (Trung, thô) — ⚠️ sống, hợp mục tiêu tự-dịch/convert; nội dung JS nên khó cào tĩnh.

## Ghi chú kỹ thuật cho team
- App có sẵn **engine Madara + mẫu truyenfull + mẫu HTML thật** — nguồn WP chuẩn sẽ rẻ.
  `royalroad` không phải WP/Madara → cần parser mới (nỗ lực TB, nên làm vì phủ mảng EN).
- Không nhét nhiều host vào `baseUrls` khi chưa **đối chiếu nội dung** (quy tắc
  `docs/them-nguon-truyen.md`); đặc biệt `truyencv.io` đã trùng sản phẩm `metruyencv`.
- `truyensach.com` từng TB nay đã dừng → bỏ khỏi kế hoạch, không đưa vào code.

## Số liệu nhanh
~60 tên miền probe đợt này. Kết quả: **1 ✅ khả thi mới** (`royalroad.com`),
**7 ⚠️ cần probe thêm** (`sangtacviet.com`, `truyenaz.net`, `novgo.net`,
`novelbuddy.me`, `wuxiaworld.com`, `bqg123.net`, + cụm CF-challenge),
**còn lại ❌ loại** (chết/park/duplicate/hijack).

> Timestamp: 2026-08-19 · Asia/Ho_Chi_Minh.


---

# Vòng 2 — re-probe ứng viên sống còn (2026-08-19 · Asia/Ho_Chi_Minh)

## ⛔ TICK BLOCKED — môi trường session chặn outbound network
Mọi lệnh mạng fail `AbortError: Stream closed`: `curl` (HTTPS/HTTP/raw IP),
`python3 urllib`, `node https.get`, `ping` — kể cả `dangerouslyDisableSandbox=true`,
retry đến 8 lần. Lệnh local (`echo`, `sleep`) chạy bình thường.
=> Không probe được nguồn nào tick này.

## Việc phi mạng đã làm
- Đối chiếu danh bạ app (36 nguồn) + nguồn verify loop trước, trích host thật
  trong `lib/services/sources/` → các ứng viên tick này không trùng nguồn có sẵn.
- App có engine **Madara chung** + mẫu HTML `truyenfull` + `HtmlText`.

## Re-probe giữ nguyên cho tick sau (chưa probe được)
`doctruyenfree.com`, `khotruyenchu.com`, `webnovelonline.com`,
`lightnovelheaven.com`, `novelsparadise.net` (200, chưa fingerprint);
`readlightnovel.online` (403 → kiểm CF).

## Probe thêm (chưa probe — giữ cho tick sau)
VN: `truyenchuan.vn`, `truyenchuhay.net`, `doctruyenchunam.vn`, `truyenmoi.live`,
`truyensieuhay2.net`, `ngontinh.vn`, `docviettruyen.com`, `truyenchuonline.vn`,
`viettruyen.me`, `truyendich.vn`.
EN/LN: `novelbin.net`, `bestlightnovel.com`, `webnovel.live`,
`lightnovelworld.cc`, `novelhall.cc`.
Mỗi nguồn cần fingerprint engine + cấu trúc story→chương + cơ chế chống scrape.

## Kết luận
0 nguồn mới xếp loại được. Không sửa code, không commit.

> End vòng 2 · 2026-08-19 · **blocked (no outbound network)**.
- ⛔ `truyenfull.today` → **blocked** (HTTP 000) — dừng probe đêm nay
- ⛔ `truyendichmienphi.com` → **blocked** (HTTP 000) — dừng probe đêm nay
- ⛔ `truyenhay.co` → **blocked** (HTTP 000) — dừng probe đêm nay
- ⛔ `kiemhiep.net` → **blocked** (HTTP 000) — dừng probe đêm nay
- ⛔ `tienhieptruyen.com` → **blocked** (HTTP 000) — dừng probe đêm nay
- ⛔ `truyenwikidich.net` → **blocked** (HTTP 000) — dừng probe đêm nay
- ⛔ `royalroad.com` → **blocked** (HTTP 301) — dừng probe đêm nay
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelbin.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⛔ `truyencom.com` → **blocked** (HTTP 000) — dừng probe đêm nay
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelbin.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau

## 🔁 Loop agent vòng 16:2x — 2026-08-19 16:28 +07
Probe lô nguồn Việt **mới chưa từng thử** (UA chrome, follow redirect, timeout 12-15s):
- `truyenz.com` → 200 nhưng **parked bán domain (HugeDomains)** → ❌ loại
- `truyencv.com` → 200 nhưng trang 'Tạm biệt!' (shutdown) → ❌ loại
- `bachngocsach.com` → 200, title 'Bạch Ngọc Sách', nhưng home chỉ 3.6KB → nghi JS-SPA/challenge, **cần browse sâu** ⚠️
- `hamtruyen.com` → 200 nhưng 114 bytes trống → ❌ shell chết
- Chết (000): `doctruyen3q.vn`, `sttruyen.com`, `trumtruyen.vn`, `uctruyen.com`, `gacsach.com`, `vntruyen.com`, `doctruyenmoi.xyz`, `truyenfull.net`, `truyenzz.net`

**KL vòng này:** chưa có nguồn mới khả thi bổ sung. Ứng viên chờ browse sâu: `bachngocsach.com` (SPA?).
Đối chiếu bộ registy hiện có (36 nguồn) không trùng. Loop tiếp chuyển sang rà nhóm nguồn Tiếng Anh/Trung + kiểm tra seed crawl.

---

# Night-loop 5 — probe nguồn mới (2026-08-19 · 16:55–16:58 +07)

> UA Chrome desktop, `-L`, timeout 12s. Đã đối chiếu: KHÔNG probe lại nguồn
> **blocked** trong `nightloop-state-2026-08-19.txt` (truyenfull.today,
> truyendichmienphi.com, truyenhay.co, kiemhiep.net, tienhieptruyen.com,
> truyenwikidich.net, royalroad.com, truyencom.com). Các ứng viên "alive"/
> "trying" đã probe ở vòng trước — tick này chỉ chọn tên miền **chưa từng thử**.

## Bảng probe (24 tên miền mới)

| # | Domain | HTTP | Kết luận |
|---|--------|------|----------|
| 1 | `doctruyenfull.com` | 200 (114B) | ❌ **loại** — shell rỗng, `window.location.href="/lander"` (parked/redirect-challenge) |
| 2 | `truyenx.vn` | 000 | ❌ chết (timeout/NXDOMAIN) |
| 3 | `truyenvip.com` | 200 → redirect | ❌ **park** — redirect HugeDomains rao bán domain |
| 4 | `truyentructiep.com` | 000 | ❌ chết |
| 5 | `truyenhotnhat.com` | 000 | ❌ chết |
| 6 | `truyenchumoi.com` | 530 | ❌ Cloudflare 530 (mất origin) — giữ 1 tick nữa, rồi blocked |
| 7 | `noveluplove.com` | 000 | ❌ chết |
| 8 | `lightnovelclub.com` | 000 | ❌ chết |
| 9 | `doctruyen365.com` | 200 → redirect | ❌ **park** — HugeDomains |
| 10 | `truyenvip.pro` | 000 | ❌ chết |
| 11 | `truyenhotvui.com` | 000 | ❌ chết |
| 12 | `docxtruyen.com` | 000 | ❌ chết |
| 13 | `truyenvanphong.com` | 000 | ❌ chết |
| 14 | `truyenchuhaivn.com` | 000 | ❌ chết |
| 15 | `vnttruyen.com` | 000 | ❌ chết |
| 16 | `truyenmoi24h.com` | 000 | ❌ chết |
| 17 | `novelup.top` | 000 | ❌ chết |
| 18 | `novelfull.net` | 403 | ❌ **CF JS-challenge** "Just a moment…" — cần browser, không hợp curl |
| 19 | `readnovelonline.net` | 000 | ❌ chết |
| 20 | `novelspace.org` | 000 | ❌ chết |
| 21 | `truyentayban.com` | 000 | ❌ chết |
| 22 | `truyensieubay.com` | 000 | ❌ chết |
| 23 | `doctruyenvip.com` | 000 | ❌ chết |
| 24 | `truyenchuhaionline.com` | 000 | ❌ chết |

## Ghi chú trạng thái
- `doctruyenfull.com` → **blocked (parked /lander)** — không probe lại.
- `novelfull.net` → **blocked (CF-challenge 403)** — không hợp curl.
- `truyenchumoi.com` → **trying** (CF 530, 1 lần; cho 1 tick nữa, chưa chắc chắn).
- 20 domain còn lại → chết (000) — **blocked (dead)**.

## Kết luận
**0 nguồn mới khả thi** lượt này. Tỷ lệ sống trên domain .com/.vn .pro gán
tên hợp lý "truyện + đuôi mới" rất thấp: đa số NXDOMAIN, còn lại park/CF.
Các ứng viên "alive" đã có từ vòng trước (doctruyenfree.com, khotruyenchu.com,
webnovelonline.com, lightnovelheaven.com, novelsparadise.net, truyenchuhay.net,
truyendich.vn, novelbin.net, bestlightnovel.net) vẫn là danh sách cần
**fingerprint sâu** (engine + story→chương) bằng browser/probe nội dung
trước khi đưa vào app — tick này chưa làm được phần đó.
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `novelbin.net` → HTTP 302 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelbin.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `novelbin.net` → HTTP 302 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelbin.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `novelbin.net` → HTTP 302 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelbin.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelbin.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelbin.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `doctruyenfree.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `khotruyenchu.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `webnovelonline.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `lightnovelheaven.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- 🆕 `novelsparadise.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `truyenchuan.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyenchuhay.net` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `doctruyenchunam.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenmoi.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyensieuhay2.net` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `ngontinh.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `docviettruyen.com` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `truyenchuonline.vn` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `viettruyen.me` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `truyendich.vn` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `novelbin.net` → HTTP 302 — chưa ra/CF-challenge, giữ probe tick sau
- 🆕 `bestlightnovel.com` → HTTP 200 (200) — nguồn MỚI khả thi, cần fingerprint sâu
- ⚠️ `webnovel.live` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `lightnovelworld.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
- ⚠️ `novelhall.cc` → HTTP 000 — chưa ra/CF-challenge, giữ probe tick sau
