# API metruyencv — Tài liệu tham chiếu

> Rút ra từ việc deobfuscate `metruyencv.com/build/assets/app-*.js` và test thực tế
> (`2026-07-18`). Website đóng cửa nhưng backend còn phục vụ dữ liệu.

## Thông tin chung

| Mục | Giá trị |
|-----|---------|
| **Base URL** | `https://backend.metruyencv.com/api` |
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
| `filter[sex]` | int | `1` = truyện nam, `2` = truyện nữ. Bỏ qua = tất cả. |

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

> Đây là phần khó nhất: nội dung được **mã hoá**. Mẹo: **client tự sinh khoá**,
> gửi lên, server mã hoá bằng chính khoá đó rồi trả về — nên ta giải mã lại được.

### Request

```http
GET /api/chapters/{id}?hash={hash16}
```

- `hash16` = chuỗi **16 ký tự** do client tự sinh (app dùng 16 hex).
- **Có** tham số `hash` → `data.content` là **base64 thuần** (ciphertext).
- **Không** có `hash` → server trả JSON kiểu Laravel `{iv, value, mac}` (không dùng được).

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

### Giải mã (AES-128-CBC, tương thích CryptoJS)

```
key = SHA1( base64(hash + hash)[:16] ).hexdigest[:16]     // 16 ký tự ASCII
iv  = key                                                  // iv == key
AES-128-CBC, padding PKCS7
plaintext = decrypt( base64_decode(content), key, iv )
paragraphs = plaintext.split("\n")   // bỏ dòng trống
```

Cài đặt Dart (`crypto` + `encrypt`):
[`ChapterCrypto`](../metruyen_moi/lib/services/chapter_crypto.dart).

```dart
final hash = ChapterCrypto.randomHash(seed);          // 16 hex
final data = await _get('chapters/$id', {'hash': hash});
final text = ChapterCrypto.decrypt(data['content'], hash);
```

Nguồn gốc: bảng chuỗi obfuscator.io trong `app-*.js`, hàm CryptoJS `f0`/`J`.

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
| Chi tiết truyện | GET | `/books/{id}` | — |
| Danh sách chương | GET | `/chapters?filter[book_id]=` | — |
| Nội dung chương | GET | `/chapters/{id}?hash=` | — |
| Đăng nhập | POST | `/auth/login` | — |
| Tài khoản | GET | `/account` | ✅ |
| Danh sách đang đọc | GET | `/readings?...&user_id=` | ✅ |
| Ghi nhận đã đọc | POST | `/readings` | ✅ |
