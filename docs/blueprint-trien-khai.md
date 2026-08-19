# 🔧 Blueprint triển khai — MeTruyen (để sáng mai làm được ngay)

> Ngày: 2026-08-18 · Căn cứ mẫu mã thật trong repo + verify live. Mỗi mục là việc có thể bắt tay làm ngay.

## A. Nguồn mới — `truyennet.org` (mẫu `truyenfull` có điều chỉnh)

### Cấu trúc đã verify LIVE (18-08, bằng curl)
- Story: `https://truyennet.org/{slug}` (vd `/linh-kiem-ton`, 38KB)
- Chương: `/linh-kiem-ton/chuong-1-sQ12bQzLF43p` (ĐUÔI là hash id chuỗi, không phải số trang)
- Danh sách: `/danh-sach/truyen-hot` (có pagination `?page=2..4` đã thấy), genre `/the-loai/{cat}` (200)
- **Story detail** có `itemprop="author|image|name"` (đủ 3, đã count). Chương có `<meta itemprop='position'>` + `<div class="chapter_wrap">`.
- **Nội dung chương**: nằm trong `<div class="content">` gồm các thẻ `<p>` thuần (đã trích được 44 đoạn văn thật, tiếng Việt). → parser lấy `<div class="content">` → chuyển `<p>` sang block riêng.
- **Card danh sách KHÔNG có itemprop** → parser list phải khác (selector ở mục F dưới).

### ✅ Selector card danh sách (verify đầy đủ 18-08)
Mỗi truyện = `<div class="item">` (20 card/trang), bên trong:
| Dữ liệu | Selector |
|---------|----------|
| URL story | `a.cover[href]` (vd `/quy-bi-chi-chu-tron-bo`) |
| Title | `h3 a[href]` text (vd "Quỷ Bí Chi Chủ (Trọn Bộ)") |
| Cover | `a.cover img[src]` (vd `/media/book/quy-bi-chi-chu-tron-bo-ryVn5gVQ.jpg`) |
| Author | `p.line a[href^="/tac-gia/"]` text |
| Genre | `p.line a[href^="/the-loai/"]` text |
| Số chương | `p.line` có chữ "Số chương :" (thành text `1413`) |
| Status | `<i class="status status-full">` nếu có (đang ra không có class full) |

> Không có link "chương mới" trong card → `latestIndex`/chapter mới nhất phải lấy từ trang detail (`#chapter-list`), không suy từ card.

### ✅ Selector story detail + DANH SÁCH CHƯƠNG (verify 19-08, chính xác)
- **Meta**: `itemprop="author|name|image"` (3), thể loại/status từ text quanh.
- **Chapter-list container**: `<div id="chapter">` chứa link `/chuong-{n}-{hash}`, mỗi chương `<a href="/{slug}/chuong-{n}-{hash}">Tên</a>`.
- ⚠️ **Phân trang chapter-list = 55 trang** (truyện 5424 chương): thẻ `.paging` dùng `onclick='page(67506, N)'` (N=1..55). **Trang-1 HTML tĩnh chỉ có chương 1→100**, trang cuối chương 5424. Không phải "1 list phẳng".
- ✅ **ĐÃ DE-RISK 19-08**: mở `page()` trong inline script → endpoint AJAX **`GET /get/listchap/{bookId}?page={N}`** (header `X-Requested-With: XMLHttpRequest`), trả **JSON `{"data":"<html>"}`, mỗi trang 100 chương** dạng `<ul><li><a href='/linh-kiem-ton/chuong-{n}-{hash}'>Tên</a></li>...`. Verify sống: `page=2`→chương 101–200, `page=55`→chương 5424 (cuối, trang cuối lẻ 24).
  - **`bookId`** = tham số số trong `page({id}, N)` của HTML tĩnh trang-1 (vd `67506` cho linh-kiem-ton) → trích bằng regex `page\((\d+),` từ story detail.
  - **Cách code**: parse trang-1 HTML tĩnh (chương 1–100) NHƯ parse truyenfull bình thường; nếu `.paging` có page > 1 thì gọi `/get/listchap/{bookId}?page=2..55` để nạp hết. Tách render-html trước regex `chuong-(\d+)-([A-Za-z0-9_]+)`.

### Điểm khác `truyenfull` engine (nên tái dùng `TruyenFullParser`, chỉ sửa phần thiếu)
1. **Card danh sách**: card KHÔNG có `itemprop` → phải viết `_parseListCard` riêng đọc bằng CSS class/url pattern, KHÔNG tái dùng nguyên parser list của truyenfull.
2. **Chương hash**: url `chuong-{n}-{hash}` — phần số + hash ngẫu nhiên. Regex: `chuong-(\d+)-([A-Za-z0-9]+)`; dùng `n` làm index, hash giữ nguyên trong URL (id chương cần đủ URL để link chapter).

### Files để tạo (theo mẫu `truyenfull/`)
| File | Việc |
|------|------|
| `lib/services/sources/truyennet/truyennet_site.dart` | Khai subclass `TruyenFullSite` với chapter pattern regex + baseUrls |
| `.../truyennet_backend.dart` | Khai `NovelSource` (id `truyennet`, label `TruyenNet`, capabilities giống truyenfull: register false, ranking false, statusFilter tuỳ site, readingSync false) |
| `.../truyennet_parser.dart` | Parser list card (no itemprop) + chapter hash regex |
| `.../truyennet_mapper.dart` | Mapper (tái dùng `TruyenFullMapper` nếu được thì khoi bớt) |
| `source_registry.dart` | +1 dòng `kTruyennetSource` vào `all` |

### Selector đã verify (dùng trực tiếp khi code)
- **Chapter content**: `<div class="content">` → các `<p>` thuần (không có div lồng → `HtmlText` từng `<p>` như truyenfull).
- **Next/prev chapter**: link `href="/{slug}/chuong-{n}-{hash}"` trong phần `chapter_control` (đã thấy điều hướng).
- **Title từng chương**: `<span itemprop='name'>` + `<meta itemprop='position'>` trong list `<a>`.

### SortOption đã xác định (18-08)
- **Không có dropdown sort**; `/danh-sach/truyen-moi` → **404**.
- Site dùng **header menu** có sẵn các URL `/danh-sach/truyen-{x}` (đã thấy: `truyen-hot`, `truyen-full`, `truyen-dam-my-hay`, `truyen-ngon-tinh-hay`...).
- → Map `SortOption` sang các URL cố định này như truyenfull (vd `mostRead`→`/danh-sach/truyen-hot`, `completed`→...). Khi code mở header menu 1 lần lấy đủ list.
- Pagination: `?page=N` (đã thấy `page=2..4`).

## B. Nguồn mới — `medoctruyenchu.net` (Laravel + microdata, TB–thấp)
Cấu trúc đã verify LIVE (18–19-08):
- **Story**: ⚠️ **CHỈ `/truyen/{slug}` mới 200** (vd `/truyen/cua-nham-ban-trai-duoc-chong-nhu-y`, 177KB); `/{slug}` trực tiếp → **404** (sửa 19-08, trước ghi "đều 200" là sai). ⚠️ `www.` → Laravel 301 redirect non-www.
- **Chương**: `/{slug}/chuong-{N}` (số nguyên liên tiếp, vd `/cua-nham-ban-trai-duoc-chong-nhu-y/chuong-1` = 100KB, server-rendered đầy đủ). Có `<div class="chapter-content mb-3">` + `<p>` thuần. Link chương từ story detail `/{slug}/chuong-{N}`.
- **Category**: `/the-loai/{cat}` (vd `/the-loai/ngon-tinh`, 60KB, link story đúng `/truyen/{slug}`); Lọc chương: `/phan-loai-theo-chuong?value[0]=X&value[1]=Y`.
- **Meta story (JSON-LD `Book` ở story detail)**: `name`, `image` (`/images/stories/{file}.jpg`), `description`, và **`author` phẳng** (vd `author" content="Kiều Diêu"`). → parser đọc meta từ JSON-LD `Book` thay vì itemprop (site không dùng itemprop).
- **Số chương**: đếm link `/chuong-{N}` trong story detail (vd 50 chương, list đủ trên trang detail).
- **Trang chủ KHÔNG có link `/truyen/`** (chỉ `/the-loai/` + chương trực tiếp) — lấy story từ danh sách `/the-loai/` hoặc search. ✅ **Verify 19-08**: `/the-loai/ngon-tinh` trả **6 link `/truyen/{slug}` đúng** (vd `/truyen/cua-nham-ban-trai-duoc-chong-nhu-y`) → browse qua `/the-loai/{cat}` là được.
→ Viết backend riêng (không tái dùng truyenfull), parser dựa JSON-LD `Book` + `<div class="chapter-content">`.

## C. Nguồn mới — `truyensach.com` (Laravel render, TB) — VERIFY LIVE 18-08
Cấu trúc xác nhận bằng curl:
- **Home**: 62KB, `/story/{slug}` (vd `/story/khuyet-hoc`).
- **Story detail**: `/{slug}` 73KB; danh sách chương trong `<section id="bk2-pane-chapters">`, mỗi chương `<a href="/story/{slug}/{N}">` (N = số nguyên 1,2,3...).
- **Chương**: `/story/{slug}/{N}` 36KB; nội dung trong `<article class="rd-story-content" id="rdStoryContent">` gồm **113 `<p>` thật** (verify 19-08, trích được đoạn văn tiếng Việt). Next: `/story/{slug}/{N+1}`. **Server-rendered đầy đủ** — parser cào HTML là đủ, KHÔNG cần JS/API.
- **List**: `/books?source=story` 48KB; mỗi card = `<a class="book-card-home">` chứa `.bch-cover img.bch-cover-img` (cover `/uploads/stories/...png`, `loading="lazy"`), tiêu đề `.bch-cover-info h4`, tác giả `.bch-cover-author`.
- **Filter/Sort params** (đọc từ HTML): `sort=newest|popular|rating|chapters`, `status=completed|ongoing`, `source=story|comic`, `tag={id}`. ✅ Verify 19-08: `?sort=newest` vs `?sort=rating` trả 18 cards khác nhau (titles khác) → sort params **chạy thật**.
- **Pagination (verify 18-08)**: `?page=N` đơn /books — `https://truyensach.com/books?page=2` → **18 cards**. ⚠️ Nếu kèm `&source=story&page=2` thì **0 card** (source param dường như làm hỏng/khác phân trang) → **dùng `?page=N` đơn** để phân trang.
- **Sort/Filter**: `?sort=newest|popular|rating`, `?status=completed|ongoing` — nhưng khi phân trang thì bỏ `source=` nếu thấy rỗng.

→ Viết backend riêng (Laravel render, không phải truyenfull). Selector đã có sẵn. Pagination = `?page=N`.

> 🚫 **Không có API ẩn**: `/api/*`, `/api/stories|chapters` đều trả HTML fallback (Laravel render trang chủ, không phải JSON) — probe 19-08. Đừng mất công tìm JSON API.

## D. Performance ưu tiên (độc lập, chưa ai cover)
| # | Việc | File | note |
|---|------|------|------|
| P1 | Giảm sigma blur 24/30 → ~8 | `detail_page.dart:437,552` | mượt cuộn nhất |
| P2 | `prefetchCovers` dùng `decodeWidth(ctx,250)` | `image_cache.dart:35` | trùng 1 cỡ cache |
| P3 | Gộp 3×`setState` + `RepaintBoundary` hero | `home_page.dart` + 3 file | mượt load thêm |
| ~~P4~~ | ~~Feed cache JSON → `compute()`~~ | `feed_cache.dart` | ✅ **ĐÃ LÀM XONG** trong nhánh làm dở (working tree có `Isolate.run` ở read+write, chưa commit bởi vì chung batch với TTL-cache `metruyen_api.dart`). Không cần làm lại |
| P5 | `Semantics` hero + dots | `home_page.dart:454-483,505` | accessibility |
| P8 | `onPrimary` thay hardcode white | `home_page.dart:540` | tương phản dark |

## E. Thứ tự làm sáng mai (khuyến nghị)
1. **P1 blur** (5–10 phút, lợi cao) + chạy `flutter analyze`.
2. **Source `truyennet.org`** — test bằng cách mở vài trang trong app.
3. **Source `medoctruyenchu.net`** — microdata dễ.
4. **P4 feed cache `compute()`** — bổ trợ cache dang dở đang làm.
5. **Source `truyensach.com`** — khi rảnh.

## F. Nguồn cao (đầu tư sau) — đã nâng cấp docln lên TB sau de-risk 19-08
- **`docln.sbs`** (Hako, Kho Light Novel — Laravel): ✅ **DE-RISK 19-08 — KHÔNG còn "JS-render"**: story `/truyen/{id}-{slug}` (vd `/truyen/28157-roi-khoi-de-quoc-...`, 129KB) — danh sách chương **server-render đủ trong `ol.list-volume`**, mỗi chương `<a href="/truyen/{id}-{slug}/c{chapterId}-chuong-{n}-{slug}">` (20+ chương ở trang thử). Volume = `li data-scrollTo="#volume_{id}"`, chương nhóm theo `<div id="volume_{id}">` + `ul.list-chapters`.
  - ⚠️ **Nội dung chương bị mã hóa client-side**: chương `/c{id}-chuong-{n}` chứa `<div id="chapter-c-protected" data-s="xor_shuffle" data-k="{key}" data-c='["…"]'>`. Giải mã (mỗi mảnh `<4 số><payload>` sort theo 4 số đầu; `xor_shuffle` = base64-decode → XOR từng byte với `key`; `base64_reverse` = reverse rồi base64-dec) → nối thành HTML. **✅ Verify chạy được end-to-end 19-08** (Python): 46 mảnh → 213 dòng / 14907 chữ tiếng Việt thật. Reference triển khai:
    ```python
    its = json.loads(data_c); its.sort(key=lambda t:int(t[:4]))
    for it in its:
        p = it[4:]
        raw = base64.b64decode(p)
        out = bytes(raw[j] ^ ord(key[j % len(key)]) for j in range(len(raw)))
        # utf-8 decode; base64_reverse: b64decode(p[::-1])
    ```
    `data-k` = 16 hex (vd `9217f2d5b713b038`), key dùng dạng chuỗi ký tự khác nhau mỗi chương. Lưu ý: `data-c` trong HTML là attribute **HTML-encoded** (`&quot;`) — phải unescape trước khi JSON.parse.
  - **Meta story**: đầy đủ (title, tags, author) trong HTML tĩnh.
  - ✅ **FULL BROWSE /danh-sach XÁC NHẬN 19-08** (KHÔNG còn chỉ 128 home story): **`/danh-sach?truyendich=1&sapxep=*&page={N}`** — mỗi trang 28 story, **115 trang ≈ 2300+ truyện**. Trên mỗi page: link `/truyen/{id}-{slug}` (84 unique cho 28 story × ~3 links/trang), tags thể loại tiếng Việt, `hoanthanh=1` lọc hoàn thành. Sort: `sapxep=truyenmoi|top|topthang|capnhat` (+ `tentruyen|tentruyenza|theodoi|sotu` trong `<select name="sapxep">`). Verify: `page=2`/`60` đủ 84 links, `page=115` = 2 story (trang cuối thật).
  - **Card list selector (`div.thumb-item-flow.col-4...`)**: cover = `div.content.img-in-ratio.lazyload` → `data-bg="https://i2.hako.vip/ln/series/covers/s{id}-{uuid}.webp"`; series title = `div.thumb_attr.series-title > a[href="/truyen/{id}-{slug}"]` (title attribute = tên gốc tiếng ngoại, text = tên hiển thị); story URL = `a[href="/truyen/{id}-{slug}"]`; chapter mới = `div.thumb_attr.chapter-title > a[href*="/c{cid}-"]` (title attribute). (Verify 19-08.)
  - → Độ khó **nâng từ Cao → TB**: browse full `/danh-sach` + list/volume/meta server-render OK; chỉ cần Dart decryptor cho nội dung chương.
- **`wikicv.org`** (wiki dịch Hoa): ✅ **DE-RISK 19-08 — đọc chương trực tiếp được, KHÔNG mã hóa:**
  - Chapter: `/truyen/{slug}/chuong-{n}-{title}-{suffix}` (vd `/truyen/sieu-duy-thuat-si/chuong-4529-may-man-hau-hoan-aoTvrMQsRHB1ZrfM`) — **80KB, 120 `<p>` nội dung server-render**, không cần JS. Prev/next đầy đủ (`chuong-4528`). `suffix` base64-ish `aLoL4AlTvrMQsRHB1ZrfM/L/J/...`.
  - Nhưng 1321B + title "Dịch Tiếng Hoa" = **404** nếu bỏ `/truyen/{slug}/` prefix (chỉ `/chuong-4529-...`) — phải dùng đường dẫn đầy đủ.
  - Khám phá chương: trang **`/chuong-moi`** list link chương (đủ path). Story detail `/truyen/{slug}` thường 0B do rate-limit khi crawl nhanh (mở lại ít/lát cho đúng); sidebar trang chương chỉ render 3 chương kế.
  - ✅ **PAGINATION XÁC NHẬN 19-08**: `/chuong-moi` có `class="pagination"`, mỗi trang 20 chương, offset qua **`/chuong-moi?start={offset}`** (`?start=20`→trang 2, `40`→3...). Moi sâu tới `?start=2000` vẫn ra 32–40 chapter link (content >2000 chương, phân trang chạy thật). → **Có full browse path cừ vững**: crawl lặp `?start=0,20,40,...` cho tới khi 0 link.
  - Meta (tác giả/status/genre/cover) có trong story + `/chuong-moi`.
  - → Độ khó **Cao → TB** (content đọc được + list-full paginate ổn định qua `/chuong-moi?start=`; chỉ còn story-detail rate-limit khi crawl nhanh).

## G. Lưu ý
> ⚠️ Sau khi tạo source: đối chiếu nội dung, không nhét host vào `baseUrls` nếu khác CSDL (quy tắc `docs/them-nguon-truyen.md`).
