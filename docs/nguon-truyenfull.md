# Dòng site "truyenfull" — cào HTML (2 nguồn)

> Khảo sát + test thật `2026-08-10`. Hai site **không có API**, app cào thẳng
> HTML: `truyenhoan.com` (kế nhiệm `truyenfull.tv`, tên miền cũ 301 sang đây) và
> `truyenfull.live` (kho lớn nhất còn sống, xem [nguon-vbook.md](nguon-vbook.md)).
>
> Chúng chạy **cùng một mã nguồn**: khuôn thẻ giống tới từng `itemprop`, chỉ
> khác chỗ đặt đường dẫn. App vì vậy dùng **một engine + một bảng cấu hình mỗi
> site** ([`TruyenFullSite`](../metruyen_moi/lib/services/sources/truyenfull/truyenfull_site.dart)),
> không chép parser.

## Khác biệt giữa hai site

| | `truyenhoan.com` | `truyenfull.live` |
|---|---|---|
| Mới cập nhật | `/truyen-moi-cap-nhat/` | `/danh-sach/truyen-moi/` |
| Mới đăng | `/truyen-moi-dang/` | **không có** |
| Đọc nhiều | `/truyen-hot/` | `/danh-sach/truyen-hot/` |
| Thể loại | `/truyen-{x}/hoan/` (**chỉ truyện hoàn**) | `/the-loai/{x}/` (+ `/hoan/` nếu muốn bản full) |
| Id truyện | `{slug}.{số}` | `{slug}` |
| Nội dung chương | `/{slug}/chuong-{n}.html` | `/{slug}/chuong-{n}/` |
| Phân trang tìm kiếm | `paged=` | `page=` |
| Tổng số chương | ghi ở thẻ meta description | **không ghi** → app lấy số chương mới nhất từ link |
| Điểm đánh giá | có `itemprop="ratingValue"` | không có |
| Chương/trang | ~50 | 20–50 |

> ⚠️ **Bẫy "N chương"**: ở `truyenfull.live`, chuỗi `"100 chương"` /
> `"100 - 500 chương"` trong thân trang là **menu lọc** ở sidebar. Tin nó là tổng
> số chương thì danh sách chương dừng ngay ở chương 100 giữa truyện dài. Chỉ đọc
> tổng số chương từ `<meta name="description">`; không có thì để **0 = chưa
> biết**, trang chi tiết cứ tải tới khi hết chương.

## Thông tin chung

| Mục | Giá trị |
|-----|---------|
| **Base URL** | `https://truyenhoan.com` · `https://truyenfull.live` |
| **Định dạng** | HTML. Phải decode `res.bodyBytes` bằng UTF-8, `res.body` là vỡ dấu. |
| **Auth** | Không có. Đọc chay, không tài khoản, không đồng bộ tiến độ. |
| **Header** | Cần `user-agent` kiểu trình duyệt. |
| **Neo khi cào** | Microdata schema.org (`itemprop="name"/"author"/"genre"/"image"`) + `id="list-chapter"` / `id="chapter-c"`. Bám cái này, **đừng** bám class trình bày. |

> ⚠️ **Soft 404**: URL không tồn tại trả **HTTP 200 + trang chủ**. Không thể dựa
> vào status code — parser phải chịu được "HTML hợp lệ mà không có dữ liệu mình
> cần" và trả rỗng (đã có test cho ca này).

## Bảng đường dẫn (mẫu: `truyenhoan.com`)

| Việc | URL | Ghi chú |
|------|-----|---------|
| Mới cập nhật | `/truyen-moi-cap-nhat/` | 25 truyện/trang, tới `trang-928` |
| Mới đăng | `/truyen-moi-dang/` | |
| Hot (đọc nhiều) | `/truyen-hot/` | |
| Truyện full | `/truyen-full/` | |
| Thể loại | `/truyen-{thể loại}/hoan/` | **chỉ truyện hoàn** — xem cảnh báo dưới |
| Phân trang | thêm `/trang-{n}/` | `?page=` bị **làm ngơ** (vẫn trả trang 1) |
| Tìm kiếm | `/tim-kiem/?tukhoa={kw}&paged={n}` | phân trang là `paged`, **không** phải `page` |
| Chi tiết truyện | `/{slug}.{id}/` | vd `/tu-tien-khai-cuc-....19329/` |
| Danh sách chương | `/{slug}.{id}/trang-{n}/` | ~50 chương/trang |
| Nội dung chương | `/{slug}/chuong-{n}.html` | **không** có phần `.{id}` |
| Cùng tác giả | `/tac-gia/{slug}/` | slug lấy từ link `itemprop="author"` |

> ⚠️ Trang thể loại **chỉ liệt kê truyện đã hoàn** (`<h1>Truyện Tiên Hiệp Hoàn`,
> link phân trang của chính site cũng là `/truyen-tien-hiep/hoan/trang-2/`). Vì
> vậy app tắt hẳn bộ lọc trạng thái ở nguồn này: để nút "Đang ra" cạnh bộ lọc
> thể loại là nói dối người dùng.

## Khuôn dữ liệu

**Một mục trong danh sách / tìm kiếm / trang tác giả** (bốn trang dùng chung):

```html
<div class="row" itemscope itemtype="https://schema.org/Book">
  <div data-desk-image="https://cdn.truyenhoan.com/medias/covers/19/19329-…_cover_list.jpg" class="lazyimg">
  <h3 class="truyen-title" itemprop="name"><a href="https://truyenhoan.com/{slug}.{id}/">Tên</a></h3>
  <span class="author" itemprop="author"><span class="glyphicon"></span> Tên tác giả</span>
  <span class="author"><span class="glyphicon"></span> 2.043 chương</span>
</div>
```

- Bìa **lazy-load**: url nằm ở `data-image` (nhỏ) / `data-desk-image` (vừa),
  `src` chỉ là ảnh placeholder.
- Tên tác giả nằm **sau một cặp `<span>` rỗng** (icon) — regex bắt `(.*?)</span>`
  ngây thơ sẽ ra chuỗi rỗng.
- Số chương ghi kiểu `2.043 chương` → phải bỏ dấu phân nhóm.

**Trang truyện**: `<h1 class="title" itemprop="name">`, bìa `itemprop="image"`,
và khối `<div class="info">` chứa tác giả / thể loại / trạng thái; giới thiệu ở
`<div class="desc-text">`, điểm ở `itemprop="ratingValue"`.

> ⚠️ Menu và sidebar **cũng gắn `itemprop="genre"`** — quét cả trang thì một
> truyện Tiên Hiệp ra 14 thể loại. Phải cắt khối `.info` trước rồi mới quét.

**Danh sách chương**: chỉ trong `<div id="list-chapter">`. Ngoài khối đó còn có
widget "chương mới nhất" của **truyện khác** — quét cả trang là lẫn truyện.
`title` của link là `"Tên truyện - Chương 1: Tiêu đề"` → cắt lấy phần chương.

**Nội dung chương**: `<div id="chapter-c">`, ngắt đoạn bằng `&#13;` và `<br>`,
có `<div class="ads…">` chèn giữa bài phải bỏ. Dòng đầu **lặp lại tên chương**
(giống metruyencv) → bỏ. Điều hướng: `<a id="next_chap">` / `<a id="prev_chap">`,
hết chương thì `href="javascript:void(0)"`.

**Thể loại**: không có endpoint liệt kê — cào menu "Thể loại" ở trang chủ
(link `/truyen-{x}/hoan/` + `title="Truyện {Tên} hoàn"`), được **42 mục**.

Trong app: [`TruyenFullParser`](../metruyen_moi/lib/services/sources/truyenfull/truyenfull_parser.dart)
· [`TruyenFullBackend`](../metruyen_moi/lib/services/sources/truyenfull/truyenfull_backend.dart)
· [`TruyenFullSite`](../metruyen_moi/lib/services/sources/truyenfull/truyenfull_site.dart).
Test: [`truyenfull_parser_test.dart`](../metruyen_moi/test/truyenfull_parser_test.dart)
(khuôn thẻ thật của **cả hai** site) và
[`truyenfull_endpoint_test.dart`](../metruyen_moi/test/truyenfull_endpoint_test.dart) (URL).

## Đối chiếu số liệu (`2026-08-10`)

| Gọi | Kết quả |
|-----|---------|
| `/truyen-moi-cap-nhat/` | 25 truyện, có bìa + tác giả + số chương |
| `/truyen-moi-cap-nhat/trang-2/` | 25 truyện **khác** trang 1 ✅ |
| `/truyen-tien-hiep/hoan/trang-2/` | 25 truyện khác trang 1 ✅ |
| `/tim-kiem/?tukhoa=tu tien` | 25 kết quả |
| `/{slug}.19329/` | 1 thể loại, 2043 chương, tác giả `dai-thua-ton-gia` |
| `/{slug}.19329/trang-1..2/` | 50 chương/trang |
| `/{slug}/chuong-1.html` | 70 đoạn văn sạch |

---

## Mấy nguồn còn lại trong bảng đề xuất — **đã chết**

Kiểm `2026-08-10`, đừng mất công thử lại:

| Nguồn | Tình trạng |
|-------|-----------|
| `truyenfull.io` | Tên miền đã **bán/park**: trang trả script redirect sang `router.parklogic.com`. HTTPS treo, chỉ HTTP 200 mà không có nội dung. |
| `truyenfull.vision` · `truyenfull.vn` · `truyenfull.com` | Không kết nối được (timeout). Riêng **`truyenfull.live` sống** và đã thành nguồn thứ hai ở trên. |
| `truyen.tangthuvien.vn` · `tangthuvien.net` · `truyen.tangthuvien.net` | DNS ra IP nhưng **TCP/TLS treo** — chặn ngoài VN hoặc đã tắt. |
| `truyencv.vn` · `api.metruyenchu.vn` · `metruyenchu.vn` | **Không có bản ghi DNS** — tên miền chết hẳn. |
| `truyencv.com` | Còn sống nhưng trang chỉ còn chữ **"Tạm biệt!"** — site đã đóng. |
| `truyenwikidich.net` | Không kết nối được. |

➡️ Đường sống duy nhất trong bảng là **`truyenfull.tv` → `truyenhoan.com`**, và
đó chính là nguồn đã thêm ở đây.
