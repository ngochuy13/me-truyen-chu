# API metruyencv — Tài liệu tham chiếu

> Rút ra từ việc deobfuscate `metruyencv.com/build/assets/app-*.js` và test thực tế
> (`2026-07-18`). Website đóng cửa nhưng backend còn phục vụ dữ liệu.

## Thông tin chung

| Mục | Giá trị |
|-----|---------|
| **Base URL** | `https://worker.metruyencv.com/api` — host app đang dùng. |
| **Host dự phòng** | `https://backend.metruyencv.com/api`, `https://ios.lonoapp.net/api` (host app "Mê Truyện Chữ" iOS gọi thật). Cùng backend Laravel/DB, bộ endpoint **y hệt** — đổi host thoải mái. |
| **Định dạng** | JSON. Response bọc trong `{ "data": ... }` — client tự lấy `data`. |
| **Auth** | Laravel Sanctum. Header `Authorization: Bearer <token>` khi cần. |
| **Encoding** | UTF-8. Luôn decode `res.bodyBytes` bằng UTF-8 (tránh vỡ tiếng Việt). |

### Header bắt buộc

Backend chặn request không có header "giả frontend". Luôn gửi:

```http
accept: application/json, text/plain, */*
x-app: MeTruyenChu
Referer: https://metruyencv.com/
content-type: application/json      # chỉ khi POST body JSON
authorization: Bearer <token>       # đã đăng nhập là gửi, kể cả endpoint công khai
```

Trong app: [`MetruyenCvBackend.headers()`](../lib/services/sources/metruyencv/metruyencv_backend.dart).
Endpoint công khai (cột **Auth** `—` ở bảng cuối) không *bắt buộc* token, nhưng
app vẫn gửi khi đã đăng nhập để máy chủ biết đang phục vụ tài khoản nào.

### Quy ước lỗi

| HTTP | Ý nghĩa | Xử lý trong app |
|------|---------|-----------------|
| `200 / 201` | OK | Trả `body['data']`. |
| `401` | Token hết hạn / thiếu | Ném `ApiException(..., statusCode: 401)`. |
| `422` | Sai dữ liệu (vd sai mật khẩu, thiếu `device_name`) | Lấy `body['message']` hiển thị cho user. |
| khác | Lỗi máy chủ | `ApiException('Máy chủ trả về lỗi <code>.')`. |

---

## 1. Danh sách truyện

```http
GET /api/books
```

**Query:**

| Tham số | Kiểu | Mô tả |
|---------|------|-------|
| `limit` | int | Số truyện/trang. **Tối thiểu 5** (app dùng 20). |
| `page` | int | Trang, bắt đầu từ 1. |
| `sort` | string | Tiêu chí sắp xếp (xem bảng dưới). |
| `filter[status]` | int | `1` = đang ra, `2` = hoàn thành. Bỏ qua = tất cả. |
| `filter[gender]` | int | `1` = truyện nam, `2` = truyện nữ. Bỏ qua = tất cả. ⚠️ Param là `gender`, **KHÔNG** phải `sex`. |
| `filter[genres.id]` | int | Lọc theo id thể loại (danh sách lấy từ `/books/options`). Bỏ qua = tất cả. |

> Còn **6 bộ lọc nữa** (`kind`, `type`, `chapter`, `date`, `tags.id`, `keyword`)
> và **14 kiểu `sort`** — xem [mục 1d](#1d-khám-phá-explore--bộ-lọc-động).

**Giá trị `sort`** — 5 mục app đang dùng (enum `SortOption`, **nhãn do app tự đặt**;
nhãn chính chủ của server và đủ 14 mục xem [mục 1d](#1d-khám-phá-explore--bộ-lọc-động)):

| `sort` | Nhãn |
|--------|------|
| `-new_chap_at` | Mới cập nhật |
| `-published_at` | Mới đăng |
| `-view_count` | Xem nhiều |
| `-review_score` | Đánh giá cao |
| `-comment_count` | Bình luận |

**Response** `data: [Story, ...]` — mức danh sách (ít trường). Ví dụ 1 phần tử:

```json
{
  "id": 12345,
  "name": "Tên truyện",
  "slug": "ten-truyen",
  "synopsis": "Giới thiệu...",
  "author": [{ "name": "Tác giả" }],
  "status_name": "Đang ra",
  "latest_index": 320,
  "poster": { "150": "url", "300": "url", "600": "url" },
  "review_score": "8.5"
}
```

> ⚠️ `review_score` có thể trả về **dạng chuỗi** — phải parse khoan dung
> (`Story._asDouble`). `author` có thể là list hoặc object.

> ℹ️ Ngoài `data`, response còn khối `pagination`
> (`{ current, next, prev, last, limit, total }`) — dùng `next`/`last` để biết còn
> trang không, khỏi đoán theo số item trả về.

> ✅ **Đính chính `2026-08-06`:** lọc số chương API **có hỗ trợ** —
> `filter[chapter]={từ},{đến}` (vd `1000,20000`). App chưa dùng (cũng chưa lọc
> phía client), xem [mục 1d](#1d-khám-phá-explore--bộ-lọc-động).

> ℹ️ Response thật còn nhiều trường hơn ví dụ trên (`kind`, `sex`, `state`,
> `status`, `first_chapter`, `latest_chapter`, `creator`...). Đáng chú ý: trường
> `link` trỏ sang **`vtruyen.com`** — nội dung đã di cư khỏi metruyencv.

---

## 1b. Tìm kiếm truyện

> ⚠️ `GET /books` **bỏ qua** tham số `keyword` **trần** (vẫn trả danh sách mặc định:
> `total` không đổi). Bọc trong `filter[keyword]=` thì **có tìm** — xem cảnh báo cuối mục.

```http
GET /api/books/search?keyword={từ khoá}&limit=20&page=1
```

| Tham số | Bắt buộc | Mô tả |
|---------|:--------:|-------|
| `keyword` | ✅ | Từ khoá, **không được rỗng** (thiếu → `422`). |
| `limit` | | Số truyện/trang (≥ 5). |
| `page` | | Trang, từ 1. |

**Response** — có thêm khối `pagination` (đính chính `2026-08-06`: `/books` **cũng có**
khối này, không phải điểm khác biệt):

```json
{
  "data": [ { "id": 104789, "name": "...", "slug": "...", "...": "Story mức danh sách" } ],
  "pagination": { "current": 1, "next": 2, "prev": null, "last": 5, "limit": 20, "total": 92 }
}
```

Trong app: [`MeTruyenApi.searchStories`](../metruyen_moi/lib/services/metruyen_api.dart).

> 🐞 **`/books/search` trả thiếu kết quả trên `ios.lonoapp.net`** (test `2026-08-06`):
> `?keyword=tu tien` → `data: []` nhưng `pagination.total: 10`; `?keyword=tôi&limit=20`
> → chỉ `1` item dù `total: 15`. Endpoint này đọc **index tìm kiếm của host cũ** rồi
> lọc lại theo DB hiện tại nên rụng gần hết. Nó cũng **ép `limit = 10`**, bỏ qua
> `limit` gửi lên.
>
> ➡️ Dùng `GET /books?filter[keyword]=tu tien` thay thế — cùng từ khoá trả **9 truyện
> thật**, tôn trọng `limit`/`page`, và ghép được với mọi bộ lọc khác của mục 1d.
> (`keyword=` trần trên `/books` thì vẫn bị bỏ qua như cảnh báo ở trên — bắt buộc
> bọc trong `filter[...]`.)

---

## 1c. Bảng xếp hạng

```http
GET /api/books/ranking?gender=1&type=view&month=7&year=2026&limit=20
```

Mọi tham số dưới đây **bắt buộc** (thiếu bất kỳ cái nào → `422`):

| Tham số | Kiểu | Giá trị |
|---------|------|---------|
| `gender` | int | `1` = truyện nam, `2` = truyện nữ. |
| `type` | string | `view` (xem nhiều), `vote` (đề cử), `comment` (bình luận), `gift` (quà tặng). Giá trị khác → `422`. |
| `month` | int | 1–12. |
| `year` | int | vd `2026`. |
| `limit` | int | ≥ 5. |

**Response** — mỗi phần tử bọc truyện **đầy đủ** trong khoá `book`:

```json
{
  "data": [
    { "id": 49352, "ranking": 1, "type": "view", "gender": 1,
      "book": { "id": 140643, "name": "...", "genres": [], "chapter_count": 916, "...": "Story đầy đủ" } }
  ]
}
```

> App bóc `item['book']` rồi map bằng `Story.fromJson`.
> Trong app: [`MeTruyenApi.fetchRanking`](../metruyen_moi/lib/services/metruyen_api.dart).

---

## 1d. Khám phá (Explore) — bộ lọc động

> Nguồn: APK **Novel Fever `1.4.4`** (`docs/1.4.4/`) — cùng codebase Flutter/backend
> với "Mê Truyện Chữ", màn Khám phá nằm ở `package:novelfever/pages/home/explore/`
> (`explore_v3_page.dart`, `explore_library.dart`, `explore_filter.dart`,
> `explore_tag.dart`, `explore_library_book_list.dart`, `book_list_v3.dart`).
> **Test thật `2026-08-06`** trên `ios.lonoapp.net` — không cần auth.

Màn Khám phá chỉ gọi **2 endpoint**:

| Bước | Endpoint | Dùng để |
|------|----------|---------|
| 1 | `GET /api/books/options` | Nạp **định nghĩa bộ lọc** (sort / kind / gender / status / type / chapter / date / genres / tags) → dựng UI sheet lọc + hàng chip nhãn. |
| 2 | `GET /api/books?sort=&filter[...]=&include=` | Danh sách truyện theo bộ lọc — **cùng endpoint với mục 1**, chỉ khác là truyền đủ bộ tham số. |

> ⚠️ **Không có endpoint `/explore*` nào.** Chuỗi `/exploreLib`, `/exploreLibV3` nằm
> trong `libapp.so` là **tên route Navigator** (`route-generator.dart`), không phải
> path API — gọi thẳng lên server trả `404`.

### 1d.1 `GET /api/books/options`

Trả về **toàn bộ metadata bộ lọc**, không tham số, không auth:

```json
{ "data": { "sort": { ... }, "include": { ... }, "filter": { ... } } }
```

**`sort`** — 14 lựa chọn, key dùng thẳng cho `?sort=` của [mục 1](#1-danh-sách-truyện),
nhãn là **nhãn gốc server trả** (app đang đặt tên khác cho 5 mục nó dùng):

| Key | Nhãn | | Key | Nhãn |
|-----|------|-|-----|------|
| `-new_chap_at` | Mới lên chương | | `-meta.comment_week` | Lượt bình luận tuần |
| `-published_at` | Mới đăng | | `-bookmark_count` | Lượt đánh dấu |
| `-view_count` | Lượt đọc | | `-review_count` | Lượt đánh giá |
| `-meta.view_week` | Lượt đọc tuần | | `-review_score` | Điểm đánh giá |
| `-vote_count` | Lượt đề cử | | `-latest_index` | Số chương |
| `-meta.vote_week` | Lượt đề cử tuần | | `-unlock_count` | Lượt mở khoá |
| `-comment_count` | Lượt bình luận | | `name` | Tên truyện (A→Z) |

**`include`** — quan hệ nạp kèm, nối bằng dấu phẩy (`?include=genres,author`):
`author`, `creator`, `genres`, `tags`, `manager`.
Không truyền thì `genres`/`tags` trong response là **mảng rỗng**.

**`filter`** — mỗi mục có `{ name, multiple, data, filter }`; `filter` là **tên param
thật**, `data` là `{ giá trị: nhãn }`:

| Param | Nhiều giá trị | Giá trị |
|-------|:---:|---------|
| `filter[kind]` | ✅ | `1` Chuyển ngữ · `2` Sáng tác — ⚠️ **server làm ngơ**, xem [1d.4](#1d4-filterkind-được-khai-nhưng-không-chạy) |
| `filter[gender]` | ✅ | `1` Truyện nam · `2` Truyện nữ |
| `filter[status]` | ✅ | `1` Còn tiếp · `2` Hoàn thành · `3` Tạm dừng |
| `filter[type]` | ✗ | `picked` Chọn lọc · `quality` Chất lượng cao · `free` Miễn phí · `vip` Thu phí |
| `filter[chapter]` | ✗ | `0,301` (<300) · `300,601` · `600,1001` · `1000,20000` (>1000) — dạng `{từ},{đến}` |
| `filter[date]` | ✗ | `7` / `30` / `90` / `365` — xuất bản trong N ngày |
| `filter[genres.id]` | ✅ | id thể loại, **chia 2 nhóm**: `"1"` = truyện nam (12 mục), `"2"` = truyện nữ (7 mục) |
| `filter[tags.id]` | ✅ | id nhãn, **3 nhóm**: `"1"` Tính cách nhân vật chính (10) · `"2"` Bối cảnh thế giới (52) · `"3"` Lưu phái (37) |

> `genres` và `tags` trong `data` **lồng thêm một tầng nhóm** (`data.filter.genres["1"].data`),
> khác 6 mục còn lại — parse phải tách riêng, nếu không sẽ vỡ.

Ví dụ giá trị thật: thể loại `2` Tiên Hiệp, `3` Huyền Huyễn, `6` Đô Thị, `10` Hiện Đại
Ngôn Tình; nhãn `57` Hệ Thống, `63` Xuyên Qua, `66` Trọng Sinh.

### 1d.2 `GET /api/books` với bộ lọc đầy đủ

```http
GET /api/books?limit=20&page=1&sort=-view_count&include=genres,author
  &filter[genres.id]=2,3&filter[status]=1&filter[chapter]=1000,20000&filter[keyword]=tu tien
```

- **Nhiều giá trị**: dùng `filter[genres.id]=2,3` **hoặc** `filter[genres.id][]=2&filter[genres.id][]=3`
  — đã test, cả hai cho cùng kết quả (`total: 176`), ngữ nghĩa là **OR**.
- **`filter[keyword]`**: tìm theo tên ngay trong `/books` (xem cảnh báo ở [mục 1b](#1b-tìm-kiếm-truyện)).
- `limit` vẫn **tối thiểu 5**, `page` từ 1, response vẫn có khối `pagination` —
  y hệt [mục 1](#1-danh-sách-truyện), đây **cùng một endpoint**.
- Ghép được với `filter[state]=published` mà app đang gửi sẵn.

**Đối chiếu số liệu (ios.lonoapp.net, `2026-08-06`):**

| Query | `pagination.total` |
|-------|-----:|
| `?sort=-view_count` (không lọc) | 397 |
| `+ filter[genres.id]=2` | 59 |
| `+ filter[genres.id]=2,3` | 176 |
| `+ filter[tags.id]=57` (Hệ Thống) | 77 |
| `+ filter[chapter]=1000,20000` | 38 |
| `+ filter[type]=picked` | 18 |
| `+ filter[keyword]=tu tien` | 9 |

### 1d.3 App đã áp dụng tới đâu

✅ **Đã sửa `2026-08-06`** (tab "Truyện mới"):

| Việc | Trước | Nay |
|------|-------|-----|
| Thể loại | Hardcode 20 mục, **sai id** (gửi `3` = "Ngôn Tình", server hiểu "Huyền Huyễn") | Nạp động từ `/books/options` → 19 mục đúng id ([`metruyencv_backend.dart`](../metruyen_moi/lib/services/sources/metruyencv/metruyencv_backend.dart)) |
| Sắp xếp | Cứng `-new_chap_at` | `SortOption` (6 kiểu) → mỗi nguồn tự map, có menu chọn trên Home |
| Tìm kiếm | `books/search?keyword=` (rụng kết quả) | `books?filter[keyword]=` — cùng từ khoá `tu tien`: 0 → **9 truyện** |

⏳ **Chưa làm** (API có, app chưa dùng):

| Việc | Endpoint/param |
|------|----------------|
| Lọc số chương | `filter[chapter]={từ},{đến}` |
| Lọc nhãn (99 nhãn, 3 nhóm) | `filter[tags.id]` |
| Lọc thuộc tính / ngày đăng | `filter[type]`, `filter[date]` |
| Phân trang | Đọc `pagination.last`/`next` thay vì đoán theo số item trả về |

### 1d.4 `filter[kind]` được khai nhưng **không** chạy

`books/options` khai `filter[kind]` (`1` Chuyển ngữ · `2` Sáng tác) nên nhìn qua
tưởng lọc được như bộ lọc "Chuyển ngữ / Sáng tác" của app iPhone. **Không.**
Test `2026-08-10` trên cả ba host (`worker.metruyencv.com`, `ios.lonoapp.net`,
`backend.metruyencv.com`):

| Query | `pagination.total` | `kind` của kết quả |
|-------|-----:|---|
| `?filter[state]=published` | 393 | toàn `2` |
| `+ filter[kind]=1` | 393 | toàn `2` |
| `+ filter[kind]=2` | 393 | toàn `2` |
| `+ filter[kind][]=1` (dạng mảng) | 393 | toàn `2` |
| `+ filter[gender]=1` (đối chứng) | 384 | — |

Hai điều cùng lúc: server **bỏ qua** tham số (kind=1 mà vẫn trả truyện kind=2),
và **cả kho 393 truyện đã xuất bản đều là `kind: 2` (Sáng tác)** — không còn
truyện chuyển ngữ nào. `books/ranking?...&kind=1|2` cũng cho kết quả y hệt nhau.

➡️ App **không** làm nút lọc này: nó sẽ là điều khiển chết. Bật lại khi nào
server chịu lọc **và** kho có truyện `kind: 1`.

---

## 2. Chi tiết truyện

```http
GET /api/books/{id}?include=author,creator,genres
```

Trả về 1 `Story` **đầy đủ**: bổ sung `chapter_count`, `view_count`, `word_count`,
`vote_count`, `bookmark_count`, `genres[]`. Không cần auth.

**`include=author,creator,genres`** để lấy hai quan hệ dựng dải gợi ý:

```json
{ "author":  { "id": 3167,    "name": "",          "object_type": "Author" },
  "creator": { "id": 1000493, "name": "Phan Phan", "object_type": "User" } }
```

- `author` là **tác giả**, `creator` là **người đăng** — hai thực thể khác nhau.
- `author` có thể là `null` (khá nhiều truyện không gắn tác giả) hoặc có `id`
  nhưng `name` rỗng → app lùi về `"Đang cập nhật"` và ẩn dải "Cùng tác giả".

### 2b. Truyện cùng tác giả / cùng người đăng

```http
GET /api/books?filter[author]={authorId}&filter[state]=published&include=author,creator,genres&limit=20
GET /api/books?filter[creator]={creatorId}&filter[state]=published&include=author,creator,genres&limit=20
```

- Tham số là `author` / `creator` **trần** — **không** phải `author.id` kiểu
  `filter[genres.id]`. Khớp `getBooksV3ByAuthor` / `getBooksV3ByCreator` moi từ
  `libapp.so` của Novel Fever 1.4.4.
- `limit` vẫn **tối thiểu 5** (dưới 5 → `422`).
- **Bắt buộc `include`**: danh sách trần trả `author: null`, `creator: null`,
  `genres: null` → thẻ truyện mất tên tác giả.
- Kết quả **có chứa chính truyện đang xem** → client phải loại nó ra.

Đo thật (`2026-08-10`): `filter[author]=3167` → `total: 112`,
`filter[creator]=1000493` → `total: 1`.

#### ⚠️ `/books` chỉ index **396 truyện** — hai dải thường rỗng

Đây là hạn chế lớn nhất của nguồn này, không phải lỗi client:

| Gọi | Kết quả |
|-----|---------|
| `GET books/154731` | ✅ đủ dữ liệu (252 chương, tác giả `30643`, người đăng `1000080`) |
| `GET books` (không lọc gì) | **396 truyện**, và **không** có `154731` |
| `GET books?filter[author]=30643` | `total: 0` |
| `GET books?filter[creator]=1000080` | `total: 0` |
| `GET books?filter[keyword]=<đúng tên truyện>` | `total: 0` |

**Đọc truyện đi bằng id** (`books/{id}`, `chapters?filter[book_id]=`, `readings`)
nên phục vụ cả kho; còn mọi thứ đi qua **endpoint danh sách `books`** — lọc tác
giả, người đăng, thể loại, tìm kiếm — chỉ thấy được 396 truyện đó. Truyện nằm
ngoài index thì hai dải gợi ý **luôn rỗng và tự ẩn**.

Đã loại trừ các khả năng khác (test `2026-08-10`, cả khi gửi Bearer token):

- Sai tên tham số? Không: `filter[author]`/`filter[creator]` **có** tác dụng
  (`=3167` → 112). Còn `author_id`, `author.id`, `authors.id`, `creator_id`,
  `creator.id`, `user_id`, `user`, `author=`, `filter[id]=` đều bị **làm ngơ**
  (total giữ nguyên 396).
- Endpoint khác? `authors/{id}`, `authors/{id}/books`, `books/author/{id}`,
  `users/{id}/books`, `books/ranks` → **404**. `books/suggests?book_id=…&user_id=…`
  → rỗng. `users/{id}` chỉ trả hồ sơ (`id`, `name`, `avatar`, `level`, `exp`).
- Do header/đăng nhập? Không: `x-app` đổi kiểu gì (`MeTruyenChu`, `NovelFever`,
  bỏ hẳn) vẫn 396; gửi kèm token cũng vậy.

Trong app: [`MetruyenCvBackend._relatedStories`](../metruyen_moi/lib/services/sources/metruyencv/metruyencv_backend.dart)
→ [`RelatedStories`](../metruyen_moi/lib/widgets/related_stories.dart) ("Cùng tác
giả" / "Cùng đăng bởi ...").

---

## 3. Danh sách chương

```http
GET /api/chapters?filter[book_id]={bookId}&limit=20&page=1
```

**Response** `data: [Chapter, ...]`:

```json
{ "id": 999, "name": "Chương 1: ...", "index": 1,
  "word_count": 2500, "view_count": 1200,
  "is_locked": false, "unlock_price": 0 }
```

> ⚠️ API **lặp trang**: gọi quá số trang thật, server trả lại chương từ đầu.
> App khử trùng lặp bằng `Set<int>` id chương + điều kiện dừng.
> `is_locked` = `true` hoặc `unlock_price > 0`.

---

## 4. Nội dung chương (DRM) — điểm mấu chốt

Server có **hai chế độ**, và chỉ một chế độ cho nội dung đọc được:

| Request | `data.content` | Thứ tự đoạn văn |
|---------|----------------|-----------------|
| `?hash={hash16}` | base64 thuần (AES-128 theo hash) | ❌ **bị xáo trộn** |
| **không** `hash` | base64 của JSON Laravel `{iv, value, mac, tag}` | ✅ đúng nguyên bản |

> ⚠️ Chế độ `hash` là **bẫy chống cào dữ liệu**: giải mã ra chữ Việt sạch sẽ
> nhưng các đoạn văn bị **đảo thứ tự cố định** (đọc vô nghĩa) và mất dòng tiêu
> đề. Thứ tự KHÔNG phụ thuộc `hash` (thử 3 hash khác nhau → y hệt) và cũng
> không đổi khi đăng nhập, nên **không có cách nào sắp lại** từ phía client.
> Đừng dùng chế độ này.

### Request (đúng)

```http
GET /api/chapters/{id}
accept: application/json
```

### Response

```json
{
  "id": 999, "name": "Chương 1: ...", "index": 1,
  "content": "<base64 ciphertext>",
  "is_locked": false, "unlock_price": 0,
  "next": { "id": 1000, "index": 2 },      // hoặc là số id
  "previous": 998
}
```

> ⚠️ `next`/`previous` có thể là **số** *hoặc* **object** `{id, index}`.
> App dùng helper `_chapterId()` để chấp nhận cả hai (từng gây `CastError` → chương trắng).

### Giải mã — ✅ ĐÃ GIẢI ĐƯỢC (khoá nằm ngay trong payload)

`content` là base64 của JSON Laravel, nhưng server **chèn 16 ký tự rác vào
vị trí 17** của chuỗi base64 để nó không decode được. Chính 16 ký tự đó
**là khoá AES-128**:

```
key   = content.substring(17, 33)                 // 16 ký tự ASCII
clean = content.replaceAll(key, "")               // gỡ rác khỏi base64
env   = jsonDecode(utf8(base64Decode(normalize(clean))))   // {iv, value, mac, tag}
text  = AES-128-CBC/PKCS7( base64Decode(env.value), key, base64Decode(env.iv) )
paragraphs = text.split("\n")                     // bỏ dòng trống
```

- Dòng đầu của `text` **luôn lặp lại `data.name`** (tiêu đề chương) → bỏ đi.
- `mac`/`tag` là phần thừa của Laravel `Crypt`, client không cần kiểm.

Cài đặt Dart: [`LonoCrypto`](../metruyen_moi/lib/services/lono_crypto.dart),
test offline (fixture, không cần mạng):
[`lono_crypto_test.dart`](../metruyen_moi/test/lono_crypto_test.dart).

```dart
final data = await _get('chapters/$id', const {});
final text = LonoCrypto.decryptParagraphs(data['content'], title: data['name']);
```

**Nguồn**: dịch ngược `libapp.so` của Novel Fever 1.4.4 (Flutter AOT, Dart
3.5.1) bằng Blutter → `APIClient.getChapterDetailsEncrypt` tại `0x7d1594`.
Đoạn quyết định:

```
0x7d174c: r2 = 17 ; 0x7d1740: r16 = 66   -> content.substring(17, …)
0x7d1768: replaceAll(content, junk, "")
0x7d1778: Base64Codec::normalize -> decode -> utf8 -> jsonDecode
0x7d17b8: CodeUnits(junk) -> Uint8List   -> khoá AES
0x7d185c: AesCrypt::aesSetKeys(key, base64Decode(env["iv"]))
0x7d18dc: AesCrypt::aesDecrypt(base64Decode(env["value"]))
```

> Bản 1.4.4 cắt `substring(17, 66)`; server hiện chỉ chèn **16** ký tự nên
> phải dùng `substring(17, 33)`. Đã dò lại bằng brute-force trên payload thật:
> chỉ đúng một cặp `(offset 17, độ dài 16)` cho ra JSON hợp lệ với
> `iv` 24 ký tự + `mac` 64 hex. Kiểm chứng 6/6 chương ngẫu nhiên giải sạch.

---

## 5. Đăng nhập

```http
POST /api/auth/login
content-type: application/json

{ "email": "...", "password": "...", "device_name": "MeTruyenChu-Flutter" }
```

- `device_name` **bắt buộc**, thiếu → `422`.
- Thành công → `data.token` (Sanctum, dạng `id|secret`).
- Sai mật khẩu → `422` kèm `message`.

App **không** tự lưu — lớp gọi ([`AuthController`](../metruyen_moi/lib/services/auth.dart))
lưu token + userId vào `shared_preferences`.

---

## 6. Tài khoản

```http
GET /api/account
authorization: Bearer <token>
```

Trả `data.user`: `id`, `name`, `email`, `avatar`, `level`, `rank`,
`expire_premium_at` (≠ null ⇒ premium). Map sang [`AppUser`](../metruyen_moi/lib/models/app_user.dart).

---

## 7. Danh sách "Đang đọc" & tiến độ

### Lấy danh sách

```http
GET /api/readings?filter[gender]=1&limit=15&page=1&user_id={userId}
authorization: Bearer <token>
```

- `limit` phải là **bội số của 5**.
- `filter[gender]` `1`/`2` (nam/nữ) — app quét cả hai để tìm đủ.
- Cần `user_id` = id user hiện tại.

**Response** `data: [Reading, ...]`: mỗi mục có `book_id`, `chapter_id` (chương đọc dở),
`chapter_index`, `updated_at`, và `book` (object `Story`).

### Ghi nhận đã đọc (lưu tiến độ)

```http
POST /api/readings
authorization: Bearer <token>

{ "chapter_id": 999 }
```

Gọi ngầm sau khi mở 1 chương ([`trackReading`](../metruyen_moi/lib/services/metruyen_api.dart)).
Lỗi được nuốt để không chặn việc đọc.

### Tiến độ 1 truyện

App không có endpoint riêng — [`fetchBookProgress(bookId)`](../metruyen_moi/lib/services/metruyen_api.dart)
quét `readings` (gender 1 & 2, trang 1) và khớp `book_id` để lấy chương đọc dở
→ hiện nút **"Đọc tiếp chương N"** ở trang chi tiết.

---

## Bảng tra endpoint nhanh

| Việc | Method | Path | Auth |
|------|--------|------|------|
| Danh sách truyện | GET | `/books` | — |
| **Bộ lọc màn Khám phá** | GET | `/books/options` | — |
| Tìm kiếm truyện | GET | `/books?filter[keyword]=` (ưu tiên) hoặc `/books/search?keyword=` | — |
| Bảng xếp hạng | GET | `/books/ranking?gender=&type=&month=&year=` | — |
| Chi tiết truyện | GET | `/books/{id}?include=author,creator,genres` | — |
| Cùng tác giả / cùng người đăng | GET | `/books?filter[author]=` · `/books?filter[creator]=` | — |
| Danh sách chương | GET | `/chapters?filter[book_id]=` | — |
| Nội dung chương | GET | `/chapters/{id}` | — |
| Đăng nhập | POST | `/auth/login` | — |
| Tài khoản | GET | `/account` | ✅ |
| Danh sách đang đọc | GET | `/readings?...&user_id=` | ✅ |
| Ghi nhận đã đọc | POST | `/readings` | ✅ |
