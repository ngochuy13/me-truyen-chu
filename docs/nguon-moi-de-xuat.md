# Nguồn truyện mới — Đề xuất cho MeTruyen

> Ngày: 2026-08-18 · Verify live `curl` (18-08) + khảo sát nội bộ `docs/nguon-vbook.md` (đo 10-08) + 36 nguồn hiện tại.

## 🔍 Kết quả verify live 18-08 (curl)

| Domain | HTTP | Engine (fingerprint) | Kết luận |
|--------|------|----------------------|----------|
| `truyennet.org` | 200 | HTML thuần + `itemprop` author/image/name, chương `/linh-kiem-ton/chuong-1-sQ12bQzLF43p` | ✅ **Site truyện chữ thật, dễ — mẫu truyenfull** |
| `medoctruyenchu.net` | 200 | **Laravel** (`app.css?id=`, `csrf`), categories `/the-loai/...`, `phan-loai-theo-chuong` | ✅ Truyện chữ Laravel — cần probe thêm URL story/chapter; trung bình |
| `isach.info` | 200 | HTML thuần/EPUB, tiêu đề "Thư viện online - download sách/mobi/PDF" | ⚠️ Nghiêng về **thư viện tải sách** hơn là site truyện chương. Cần kiểm có đọc chương online không |
| `blhvip.vn` | 200 | Next.js (`__next`, `csrf-token`) — route thử 404 hết | ⚠️ Site truyện mới lạ, copy/mở thật cần JS; ước trung bình–cao |
| `docln.sbs` | 200 | **Laravel Hako-style** (`csrf-token`) | ✅ Light novel phong phú — engine riêng, cao |
| `wikicv.org` | 200 | HTML thuần, tiêu đề "Tự Dịch Truyện/Wiki Dịch Tiếng Hoa" | ⚠️ Dịch truyện Hoa — cần kiểm cấu trúc chương; trung bình–cao |
| `thichdoctruyen.xyz` | 200* | **JS-challenge** (`window.location='/lander'`) | ❌ **Cổng quảng cáo — loại** |
| `truyenhd.com` | 200* | **JS-challenge** (`/lander`) | ❌ **Cổng quảng cáo — loại** |
| `truyenvkl.com` | 200 | WordPress nhưng **WooCommerce bán sách** (`wc/store`, "Sách Hay") | ❌ **Không phải site truyện chữ — loại** |

> Cảnh báo: `thichdoctruyen.xyz`/`truyenhd.com` trả 200 khi tải nhưng tự redirect `/lander` — đúng kiểu cổng ad/park đã thấy ở `truyenyy.xyz`. `truyenvkl.com` có wp-json nhưng là **nội dung bán sách**, không phải truyện chương.

## Bối cảnh kỹ thuật (quan trọng)
App đã có **engine Madara dùng chung** (`lib/services/sources/madara/madara_backend.dart` + parser + site).
→ Thêm một site WordPress-Madara chuẩn ≈ chỉ khai `MadaraSite` + 1 `NovelSource` + 1 dòng trong `source_registry.dart`. **Chi phí rất thấp.** Hợp đồng đầy đủ: `docs/them-nguon-truyen.md`.

## Ưu tiên (theo kết quả verify live 18-08)

| # | Domain | Engine (đã verify) | Cấu trúc | Độ khó | Khuyến nghị |
|---|--------|--------------------|----------|--------|-------------|
| 1 | `truyennet.org` | HTML thuần + `itemprop` (author/image/name) | story `/{slug}`, chương `/{slug}/chuong-{n}-{hash}` | **Thấp** | Áp mẫu `truyenfull` — làm ngay, rẻ nhất |
| 2 | `medoctruyenchu.net` | **Laravel** + `application/ld+json` (Book) | story **`/truyen/{slug}`** (vd `/truyen/cua-nham-ban-trai-duoc-chong-nhu-y` 177KB; ⚠️ `/{slug}` trực tiếp = 404, sửa 19-08), chương `/{slug}/chuong-{N}` (100KB, server-rendered, `<div class="chapter-content mb-3">` + `<p>`), categories `/the-loai/...`, lọc `/phan-loai-theo-chuong`; meta đọc từ JSON-LD `Book` (name/image/description/author) | **TB–thấp** | Verify 18–19-08 đủ selector | Làm sau `truyennet.org` |
| 3 | `docln.sbs` | **Laravel Hako / Kho Light Novel** | `/truyen/{id}-{slug}`; danh sách chương **server-render** `ol.list-volume` → `/c{cid}-chuong-{n}-{slug}`; nội dung chương **mã hóa** XOR+base64 `#chapter-c-protected` (data-s/data-k/data-c) | **TB** (de-risk 19-08, chạy thử decrypt OK) | Kho LN lớn nhất; list+meta OK, cần Dart-decryptor nội dung (đã rút ma-trận) |
| 4 | `wikicv.org` | **HTML server-render** | chương `/truyen/{slug}/chuong-{n}-...-{suffix}` (80KB/120`<p>`, đọc được, **không mã hóa**); khám phá `/chuong-moi` **paginate `?start=N`** (20/trang, moi sâu `start=2000` còn content → **full browse OK**); story detail hay 0B do rate-limit | **TB** (content + list-full — de-risk 19-08) | census `/chuong-moi?start=0,20,...` |
| ~~5~~ | ~~`isach.info`~~ | ~~HTML/EPUB~~ | ~~thư viện tài liệu + audio~~ | ~~Loại~~ | ❌ **19-08**: không phải truyện chương (story.php đa số tài liệu admin) |
| ~~6~~ | ~~`blhvip.vn`~~ | ~~Next.js~~ | route 404 cần JS | ~~TB–cao~~ | Thí điểm, không khả thi ngay |
| ~~7~~ | ~~`truyenaz.net`~~ | ~~WP mangareader~~ | ~~chương = post~~ | ~~TB–cao~~ | ❌ **19-08**: home 1KB park domain |

## Đã loại / không phù hợp (verify live 18-08)
| Domain | Lý do |
|--------|-------|
| `thichdoctruyen.xyz` | **JS-challenge redirect `/lander`** — cổng quảng cáo |
| `truyenhd.com` | **JS-challenge redirect `/lander`** — cổng quảng cáo |
| `truyenvkl.com` | **WooCommerce bán sách** ("Sách Hay", `wc/store`) — không phải site truyện chương |

### Loại dứt khoát (khảo sát 10-08)
| Domain | Lý do |
|--------|-------|
| `bachngocsach.cc` (+4 sub) | Đóng cửa — 301 sang `/reader/` thông báo "BNS Reader ngừng" |
| `truyenyy.xyz` | 1KB FingerprintJS + location.replace (cổng quảng cáo) |
| `tangthuvien.vn/.net` | DNS ra IP nhưng TCP/TLS treo |
| `truyenfull.io` | Bán/park domain, redirect quảng cáo |
| `truyenfull.vision/.vn/.com` | Không kết nối được |
| `truyencv.com`, `metruyenchu.vn`, `api.metruyenchu.vn` | Đóng cửa / NXDOMAIN |
| `chivi.app`, `sstruyen.vn`, `sangtacviet.vip`, `vtruyen.com`, `readlightnovel.app`, `koanchay.net` | NXDOMAIN / không kết nối |

## Kết luận cuối (đối chiếu toàn bộ 74 nguồn vBook × 36 nguồn app)

Sau khi probe thêm hàng chục tên miền bổ sung (đợt 18-08) + đối chiếu toàn bộ khảo sát vBook (`docs/nguon-vbook.md`), danh sách **nguồn mới thật sự khả thi** còn:

| Nguồn | Engine | Khó | Ghi chú |
|--------|--------|-----|---------|
| `truyennet.org` | HTML thuần + `itemprop` | **Thấp** | Áp mẫu `truyenfull` — làm đầu tiên |
| `medoctruyenchu.net` | Laravel + `ld+json` + `aggregateRating` | **TB–thấp** | story `/{slug}`; chương `/{slug}/chuong-{n}` + `<div class="chapter-content">` — verify live 18-08 |
| `truyensach.com` | **Laravel render** — story `/story/{slug}`, chương `/story/{slug}/{n}` (nội dung `<article class="rd-story-content" id="rdStoryContent">` 113 `<p>` server-rendered), list `/books?source=story` (card `a.book-card-home` + `.bch-cover-img`), sort `/books?source=story&sort=newest|popular|rating|chapters&status=completed|ongoing` | **TB** | Verify 18-08 selector; pagination `/books?page=N` (kèm `source=` thì 0 card); **không có JSON API ẩn** (19-08) |
| `docln.sbs` (Hako) | Laravel Hako; list/volume server-render, nội dung chương XOR+base64 obfuscate | **TB** | kho LN lớn nhất (~2300+ truyện); browse full `/danh-sach?truyendich=1&sapxep=*&page=N` (115 trang, verify 19-08); đã rút thuật toán decrypt để port Dart |
| `wikicv.org` | HTML/JS-heavy, URL lọc `ObjectId` | **Cao** | engine riêng |
| ~~`isach.info`~~ | ~~HTML/EPUB~~ | ~~TB~~ | ❌ **19-08** loại — thư viện tài liệu/audio, story.php đa số tài liệu admin không phải truyện chương |
| `wikicv.org` | HTML server-render, `/chuong-moi` | **TB** | ✅ 19-08: chương đọc trực tiếp 120`<p>` (không mã hóa); list-full `/chuong-moi?start=N` paginate ổn định → full browse (story detail rate-limit nhẹ) |
| ~~`truyenaz.net`~~ | ~~WP mangareader~~ | ~~TB–cao~~ | ❌ **19-08** loại — home 1KB park domain |
| `blhvip.vn` | Next.js | TB–cao | bỏ thí điểm — route 404, không khả thi ngay |

### Bổ sung — đợt 18-08 (loại thêm nhiều ứng viên)
- `sachhay24h.com` — **blog review sách** (`-a489.html` bài viết, không phải truyện chương) ❌
- `yeutruyenchu.com` — "Index of /" (Apache dir listing rỗng) ❌
- `truyenyy.mobi` — **đã là nguồn app** (`kTruyenYy`, wp theme) ⏭
- `truyenchu.io`, `truyenfull.watch`, `doctruyen3q.vn`, `truyenchuan.com`, `truyonline.com`, `dem8truyen.com`, `doctruyeny.online`, `truyentg.com`, `truyendeo.com`, `truyenxx.com`, `tanieu.com`, `wapsach.com` — title lặp/trùng/park/không kết nối ❌

### Loại thêm trong đợt 18-08 (bổ sung)
- `truyencuatui.net` — 200 nhưng body 1KB trần (park domain) ❌
- `truyenfull.tv` — **trùng `truyenhoan.com` đã có** (code `truyenfull_site.dart:42`) ❌
- `doctruyen3q.com`, `truyenfull.vn`, `metruyenvip.com`, `truyenchu.vn`, `truyenchu.top` biến thể, `truyenky.vn`, `khemtruyen.com`, `truyenmoi.of`, `truyenlienquan.com`, `tienhieptruyen.com`, `sach3s.com` — đều park/403/không kết nối ❌ (một số trả title "Truyện Hoàn" là tên miền cũ bị đỗ sang host khác)

### Lưu ý đối chiếu
- Tên plugin vBook `metruyenchu` trỏ `metruyencv.com` — **tên plugin không suy ra backend**, phải mở ra xem.
- `bachngocsach.cc` + 4 sub cùng IP nhưng **đóng cửa** → sub vô nghĩa.
- `truyenhdc.com` chết, `truyenhd.com`/`truyenvkl.com` còn sống nhưng **khác IP**; nay cả 2 lại là cổng `/lander` → cả cụm loại.

## Khuyến nghị
1. **Làm ngay, rẻ nhất**: `truyennet.org` — HTML thuần + `itemprop`, áp mẫu `truyenfull` (parser + `HtmlText`).
2. **Probe thêm**: `medoctruyenchu.net` (Laravel) — tìm `SortOption` hỗ trợ + trang danh sách story (trang chủ chỉ có chương trực tiếp + `/the-loai/`).
3. **Làm TB**: `docln.sbs` (Kho LN lớn nhất) — list/meta OK, chỉ cần port thuật toán XOR+base64 (19-08) sang Dart cho nội dung chương.
4. `wikicv.org` — cần proxy/mò route `ObjectId` (thí điểm cao). `isach.info` / `truyenaz.net` / `blhvip.vn` — **đã loại 19-08**.
5. Trước khi nhét nhiều host vào `baseUrls`, **bắt buộc đối chiếu nội dung** (quy tắc `docs/them-nguon-truyen.md` — nhét nhầm host khác CSDL → hỏng tiến độ/EPUB).

## Chưa xác minh / cần kiểm tay
- **Pagination của `truyensach.com`** (`?page` hay `/api/*`) — chưa thấy nút phân trang trong HTML render.
- **`SortOption` của `truyennet.org`** header menu đã thấy, nhưng map chính xác sang enum app cần code test.
- **/danh-sach/truyen-full** của truyennet — chưa curl (chỉ thấy link trong header).

### ✅ Đã verify live 18-08 (bổ sung đợt này)
- `truyennet.org` — đủ selector card list (`div.item`), story detail (`#chapter-list`), chapter content (`div.content`), header menu SortOption, genre `/the-loai/` 200, `truyen-moi` 404.
- `medoctruyenchu.net` — ⚠️ story CHỈ `/truyen/{slug}` (truyện thử `/am-nhat` = 404), chương `/{slug}/chuong-{N}` (`<div class="chapter-content mb-3">` 100KB server-rendered + ld+json `@type:Book` name/image/description/author), `www.`→301 non-www.
- `truyensach.com` — đủ selector story/chương/list/filter (xem mục trên).

---

# Đợt bổ sung — 2026-08-19 (web search + verify live curl) — vòng loop mới

> Tìm qua web (top website đọc truyện chữ 2025-2026) + verify curl hôm nay.
> Các nguồn này **chưa** nằm trong bảng đề xuất trước (truyennet/medoctruyenchu/docln/wikicv/truyensach).

## ✅ Verify live 19-08 (curl — trả nội dung)

| Domain | HTTP | Engine (fingerprint) | Kết luận |
|--------|------|----------------------|----------|
| `saytruyen.vn` | 200 | **Laravel** (home 173KB "Say Truyện") | ✅ Site truyện chữ Laravel — cần probe thêm URL story/chương; TB |
| `metruyenhot.me` | 200 | **WordPress + Cloudflare** | ✅ WP ngôn tình tổng tài — nếu Madara/WP chuẩn thì rẻ (MadaraSite sẵn). TB–thấp |
| `truyensachay.net` | 200 | HTML (title "Sắc, H Văn") | ⚠️ **18+, sắc/h-văn** — xác nhận chính sách nội dung trước khi làm |
| `dammy.me` | 200 | 4.7KB (JS-thin) | ? Đam mỹ chuyên biệt — cần `browse` xem có cấu trúc chương không |
| `www.truyentv.online` | 200 | **Laravel** (1.1MB "truyentv") | ⚠️ **Nghi re-host của TruyenTV đã có** (`tvtruyen.vip`) → bắt buộc đối chiếu CSDL trước khi nhét (quy tắc them-nguon-truyen.md) |

## ⚠️ Chặn với curl (000 — cần browse UA thật / probe sâu) — ứng viên từ kết quả tìm web

| Domain | Đặc điểm | Hành động |
|--------|----------|-----------|
| `truyenfull.today` | họ truyenfull, có mục đam mỹ/full | browse xác nhận; phân biệt nội dung vs 6 member truyenfull đã có |
| `truyencom.com` | tiên hiệp full (list 50 truyện) | browse xác nhận cấu trúc chương |
| `truyendichmienphi.com` | "dịch mượt, không khoá chương" | browse xác nhận; phân biệt vs `truyendichfree`/`truyendichfull` |
| `truyenhay.co` | tổng hợp truyện hay | browse xác nhận |
| `kiemhiep.net` | **kiếm hiệp chuyên biệt** (Kim Dung...) | browse xác nhận — bổ sung gap thể loại |
| `tienhieptruyen.com` | **tiên hiệp chuyên biệt** | browse xác nhận |
| `truyenwikidich.net` | Wiki dịch (tự dịch tiếng Hoa) | browse xác nhận; phân biệt vs `wikicv.org` đã đề xuất |

> Lưu ý: `truyenfull.vision`/`truyenfull.vn` = biến thể họ truyenfull, đã có nhiều thành viên
> trong app (live/win/matz/moi/z) → chỉ thêm nếu nội dung khác biệt thật sự.

## Khuyến nghị
1. **Ưu tiên cao nhất vẫn là** các nguồn đã verify đủ selector ở bảng trước (`truyennet.org`, `medoctruyenchu.net`, `truyensach.com`, `docln.sbs`).
2. Đợt này nên probe tiếp: `metruyenhot.me` (WP — rẻ nếu Madara), `saytruyen.vn` (Laravel), và browse xác nhận `kiemhiep.net`/`tienhieptruyen.com` (lấp gap thể loại kiếm-hiệp/tiên-hiệp).
3. **Cảnh giác trùng nội dung**: `truyentv.online` (re-host), `truyenfull.today`/`truyenfull.vision` (họ truyenfull) — đối chiếu CSDL trước khi nhét, không nhét nhầm host.
4. `truyensachay.net`/`dammy.me` (18+/sắc) — chỉ làm nếu sản phẩm cho phép nội dung 18+; mặc định **để ngoài**.

---

# Đợt bổ sung #2 — 2026-08-19 (re-verify sâu các ứng viên đợt #1)

## ✅ `saytruyen.vn` — XÁC NHẬN khả thi (cùng họ engine với medoctruyenchu)
- **Engine Laravel**, home lấy được HTML thật (không JS-challenge).
- Cấu trúc đã thấy trong HTML:
  - Story: `https://saytruyen.vn/{slug}/chuong-{N}` (vd `/anh-khong-xung-voi-toi/chuong-11`).
  - Genre: `/the-loai/...`. Lọc: `/phan-loai-theo-chuong?value[0]=0&value[1]=100`.
  - Nội dung chủ đạo: ngôn tình / trọng sinh / xuyên nhanh (nhiều truyện sủng-nữ chủ).
- **Điểm mạnh**: pattern giống hệt `medoctruyenchu.net` → có thể tái dùng parser/`ld+json` một phần. Xếp ngang hàng với `medoctruyenchu` (TB–thấp).

## ❌ `metruyenhot.me` — LOẠI (nghi re-host/trùng `metruyenhotvn` đã có)
- Home/HTML trả **link trực tiếp sang `metruyenhotvn.com/danh-sach/...`** (nguồn vốn đã tích hợp là `kMetruyenHotVNSource`).
- => Khả năng cao cùng một kho dữ liệu dưới tên miền khác. Đối chiếu CSDL cần thiết, nhưng ưu tiên **bỏ qua** trừ khi xác nhận nội dung khác biệt.

## ⚠️ `truyenfull.today` — chưa xác nhận (browse timeout 25s, research browser cũng chặn)
- Không fetch được cả bằng trình duyệt headless → nghi bị chặn IP hoặc cổng/park. Để ở danh sách thí điểm, **không** lên ưu tiên.

## Ghi chú thêm
- `truyendichmienphi.com`, `truyencom.com`, `truyenhay.co`, `kiemhiep.net`, `tienhieptruyen.com`, `truyenwikidich.net` — chưa fetch được bằng curl/browse (chặn nhanh) → giữ ở danh sách "cần probe sâu", không thêm mới.
- Gap thể loại kiếm-hiệp/tiên-hiệp đã **bớt cấp thiết** vì app đã có `truyenkimdung.net` + nhiều nguồn tiên hiệp; ưu tiên thấp hơn các nguồn Laravel họ mới.
