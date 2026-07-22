# API metruyencv — Tài liệu tham chiếu

> Rút ra từ việc deobfuscate `metruyencv.com/build/assets/app-*.js` và test thực tế
> (`2026-07-18`). Website đóng cửa nhưng backend còn phục vụ dữ liệu.

## Thông tin chung

| Mục | Giá trị |
|-----|---------|
| **Base URL** | `https://ios.lonoapp.net/api` — host app "Mê Truyện Chữ" (iOS) gọi thật, app đang dùng. Cùng backend Laravel/DB với `worker.metruyencv.com/api` và `backend.metruyencv.com/api` — bộ endpoint **y hệt**, đổi host thoải mái. |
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
authorization: Bearer <token>       # chỉ khi cần đăng nhập
```

Trong app: [`MeTruyenApi._headers()`](../metruyen_moi/lib/services/metruyen_api.dart).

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

**Giá trị `sort`** (enum `SortOption`):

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

> **Lọc số chương** (`> 100 / 300 / 500 / 1000`) API **không hỗ trợ** —
> app lọc phía client dựa trên `chapter_count`/`latest_index`.

> ℹ️ Response thật còn nhiều trường hơn ví dụ trên (`kind`, `sex`, `state`,
> `status`, `first_chapter`, `latest_chapter`, `creator`...). Đáng chú ý: trường
> `link` trỏ sang **`vtruyen.com`** — nội dung đã di cư khỏi metruyencv.

---

## 1b. Tìm kiếm truyện

> ⚠️ `GET /books` **bỏ qua** tham số `keyword` (vẫn trả danh sách mặc định).
> Muốn tìm theo tên **phải** dùng endpoint riêng này.

```http
GET /api/books/search?keyword={từ khoá}&limit=20&page=1
```

| Tham số | Bắt buộc | Mô tả |
|---------|:--------:|-------|
| `keyword` | ✅ | Từ khoá, **không được rỗng** (thiếu → `422`). |
| `limit` | | Số truyện/trang (≥ 5). |
| `page` | | Trang, từ 1. |

**Response** — khác `/books`: có thêm khối `pagination`:

```json
{
  "data": [ { "id": 104789, "name": "...", "slug": "...", "...": "Story mức danh sách" } ],
  "pagination": { "current": 1, "next": 2, "prev": null, "last": 5, "limit": 20, "total": 92 }
}
```

Trong app: [`MeTruyenApi.searchStories`](../metruyen_moi/lib/services/metruyen_api.dart).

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

## 2. Chi tiết truyện

```http
GET /api/books/{id}
```

Trả về 1 `Story` **đầy đủ**: bổ sung `chapter_count`, `view_count`, `word_count`,
`vote_count`, `bookmark_count`, `genres[]`. Không cần auth.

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
| Tìm kiếm truyện | GET | `/books/search?keyword=` | — |
| Bảng xếp hạng | GET | `/books/ranking?gender=&type=&month=&year=` | — |
| Chi tiết truyện | GET | `/books/{id}` | — |
| Danh sách chương | GET | `/chapters?filter[book_id]=` | — |
| Nội dung chương | GET | `/chapters/{id}?hash=` | — |
| Đăng nhập | POST | `/auth/login` | — |
| Tài khoản | GET | `/account` | ✅ |
| Danh sách đang đọc | GET | `/readings?...&user_id=` | ✅ |
| Ghi nhận đã đọc | POST | `/readings` | ✅ |
