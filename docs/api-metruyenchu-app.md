# API `metruyenchu.co` — rút từ APK `com.app.metruyenchu` v1.3.2

> ⚠️ **Đây KHÔNG phải backend trong [api.md](api.md).** `api.md` mô tả API
> `metruyencv.com` (Laravel/Sanctum, snake_case, `{data: ...}`).
> App Android "Mê Truyện Chữ" trong `docs/source_app/` dùng backend **khác hẳn**:
> Node/MongoDB, camelCase, phân trang kiểu `mongoose-paginate-v2`.

Nguồn: `strings` trên `lib/arm64-v8a/libapp.so` (Flutter AOT snapshot, **không bị
obfuscate** — còn nguyên tên class/method/file Dart). Giải nén từ
`MTC_1.3.2_APKPure.xapk` → `config.arm64_v8a.apk`.

**Đã test thật `2026-07-21`** — toàn bộ endpoint đọc dữ liệu chạy `200 OK`
**không cần header nào** (không cần `Authorization`, `Referer`, `x-app`).

---

## Response envelope

```json
{ "statusCode": 200, "message": "success", "data": ..., "meta": { ... } }
```

`meta` chỉ có ở endpoint list:

```json
{ "page": 1, "size": 2, "totalPages": 2606, "hasPrevPage": false, "hasNextPage": true, "totalDocs": 5212 }
```

> ⚠️ Trong `meta` khoá là **`size`**, không phải `limit` (query param thì vẫn là `limit`).
> Id là **Mongo ObjectId** nằm ở khoá **`_id`**, không phải `id`.

---

## Thông tin chung

| Mục | Giá trị |
|-----|---------|
| **Base URL** | `https://api-app.metruyenchu.co` |
| **Web** | `https://metruyenchu.co/truyen/{slug}` |
| **HTTP client** | Dio + **Retrofit** (`*_api_source.g.dart`) |
| **Auth** | Firebase Auth (idToken) → đổi lấy token app qua `/api/auth/verify`; sau đó header `Authorization: Bearer <token>` |
| **Naming** | **camelCase** (`bookId`, `slugId`, `createdAt`, `avatarUrl`) — không phải snake_case |
| **Phân trang** | `{ totalDocs, limit, page, totalPages, hasNextPage, hasPrevPage }` (`APIMetaPageModel`) |
| **State/DI** | Riverpod (`*_provider.g.dart`), cache local ObjectBox + Hive |

---

## Bảng endpoint

Đường dẫn kết thúc bằng `/` nghĩa là app nối thêm id/keyword vào sau.

### Auth — `auth_api_source.dart`

| Method | Path | Ghi chú |
|--------|------|---------|
| POST | `/api/auth/verify` | Gửi `idToken` (Firebase) → nhận token app. Login/register đều qua Firebase: `loginWithEmailAndPassword`, `registerWithEmailAndPassword`, Google/Apple sign-in. |

### Book — `book_api_source.dart`

| Method | Path |
|--------|------|
| GET | `/api/book` — list **mới đăng** (`createdAt` ↓), `getNewBooks` / `getBooksInCategory` |
| GET | `/api/book/latest` — list **mới cập nhật** (`updatedAt` ↓), `getLatestUpdatesBooks` |
| GET | `/api/book/id/{id}` — `getBookDetail` |
| GET | `/api/book/search/{keyword}` — search |
| GET | `/api/book/leaderboard/{type}` — `getLeaderboard`, `getTopBooks`, `getTopBooksWeek` |
| GET | `/api/book?author={authorId}` — truyện **cùng tác giả** (xem dưới) |

#### Truyện cùng tác giả — `?author={author._id}`

```http
GET /api/book?author=6a69d31614c2b63e9a3e2b16&limit=20&page=1
```

- Mọi truyện (cả list lẫn detail) đều kèm `author: { _id, slugId, name, avatar }`,
  và **cùng một người dùng chung một `_id`** → lọc theo id là đúng
  (test `2026-08-10`: id trên trả `totalDocs: 3`).
- Chỉ `author` mới có tác dụng: `authorId=`, `authorSlug=` bị **làm ngơ**
  (trả nguyên 5.882 truyện), `author=<slugId>` thì **lỗi**.
- Kết quả **chứa cả truyện đang xem** → client phải loại ra.
- Chạy trên **toàn kho** (5.882 truyện), khác hẳn metruyencv — bên đó endpoint
  danh sách chỉ index 396 truyện (xem [api.md §2b](api.md#2b-truyện-cùng-tác-giả--cùng-người-đăng)).
- **Không có "Cùng đăng bởi"**: payload truyện không có người đăng
  (`user`/`uploader`/`createdBy`/`owner` đều `null`).

Trong app: [`MetruyenChuBackend.fetchStoriesByAuthor`](../metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_backend.dart).

> ⚠️ **Dải này hiếm khi hiện**: kho gần như mỗi truyện một tác giả riêng. Đếm
> trên 1.000 truyện (500 mới nhất + 500 cũ hơn): chỉ **16 truyện (1,6%)** thuộc
> tác giả có từ 2 truyện trở lên, nhóm lớn nhất là 3 truyện. Gộp theo **tên** tác
> giả cũng ra đúng 16 — id không bị phân mảnh, kho vốn vậy. `book/search/{tên tác
> giả}` **không** tìm theo tác giả (trả truyện của người khác) nên không thay thế được.

> ℹ️ `composeType` / `translateType` (Chuyển ngữ vs Sáng tác) có trong payload
> nhưng **không lọc được**: `composeType=AUTHOR` bị làm ngơ, `translateType=original`
> lỗi, và 500/500 truyện mẫu đều là `TRANSLATOR` + `convert`.

#### ⚠️ Hai endpoint list không thay thế được cho nhau

| | `/api/book` | `/api/book/latest` |
|---|---|---|
| Thứ tự | `createdAt` giảm dần (**mới đăng**) | `updatedAt` giảm dần (**mới cập nhật**) |
| `status`, `categories` | ✅ lọc được | ❌ **bỏ qua sạch** |
| `sort`, `order`, `sortBy`, `orderBy`, `time`, `offset` | ❌ server làm ngơ hết | ❌ |
| Chỉ nhận | `limit`, `page` + bộ lọc | `limit`, `page` |

Web `metruyenchu.co/danh-sach/truyen-moi` (Next.js SSR, gọi API phía server nên
DevTools **không** thấy request) dùng **`/api/book/latest`** — đã đối chiếu:
20 mục trang web trùng khít `book/latest[8..19]` đúng thứ tự (trang web là bản
cache ISR nên trễ 8 mục).

App vì thế chọn endpoint theo bộ lọc — xem
[`MetruyenchuBackend.fetchStories`](../metruyen_moi/lib/services/backends/metruyenchu_backend.dart),
test: [`metruyenchu_list_endpoint_test.dart`](../metruyen_moi/test/metruyenchu_list_endpoint_test.dart).

### Category — `category_api_source.dart`

| Method | Path |
|--------|------|
| GET | `/api/category` — `getAllCategories`, `getCategoriesWithLimit` |
| GET | `/api/category/{id}` — `getCategoryById` |

### Chapter — `chapter_api_source.dart`

| Method | Path |
|--------|------|
| GET | `/api/chapter` — `getChapters`, `getAllChapters`, `getNewChaptersOfBook`, `getFirstChapterOfBook` |
| GET | `/api/chapter/select-list` — `getChaptersSelectList` (danh sách rút gọn cho modal nhảy chương) |
| GET | `/api/v2/chapters/{id}` — `getChapterDetail`, trả nội dung **đã mã hoá** |

### Comment — `comment_api_source.dart`

| Method | Path |
|--------|------|
| GET | `/api/v2/comments` — `getComments`, `getNewCommentsOfBook` |
| POST | `/api/v2/comments` — `postComment` |
| POST/GET | `/api/v2/comments/{id}` — `replyComment` (reply theo `parentId`) |

### User — `user_api_source.dart`

| Method | Path |
|--------|------|
| GET | `/api/user/me` — `getMyProfile` |
| GET/PATCH | `/api/user/{id}` — `getOtherUserInfo`, `updateProfile`, `deleteAccount` |
| POST | `/api/reading-state` — `updateReadingState` (GET **không** có route) |
| GET | `/api/reading-state/book/{bookId}` — `getReadingStateOfBook` |
| GET | `/api/v2/users/me/following` — truyện đang theo dõi (`followed: true`) |
| GET | `/api/v2/users/me/reading-history` — `getReadingHistory` |

#### ⚠️ Ghi tiến độ đọc: thiếu `currentChapter` là "Đang đọc" rỗng

```http
POST /api/reading-state
authorization: Bearer <idToken>

{ "bookId": "<ObjectId>", "chapterId": "<ObjectId>", "currentChapter": 12 }
```

- Gửi thiếu `currentChapter` → vẫn `200 {"statusCode":200,"message":"success"}`
  nhưng server **không** dồn chương vào `readChapters`.
- `/api/v2/users/me/reading-history` **lọc theo `readChapters` khác rỗng** →
  danh sách mãi rỗng dù POST lần nào cũng "success". Đây từng là bug của app.
- `readChapters` gửi lên bị **bỏ qua**; server tự thêm từ `currentChapter`.
- `followed` là cờ riêng của "theo dõi" → chỉ ảnh hưởng
  `/v2/users/me/following`, **không** liên quan tới reading-history.

Bản ghi trả về (dùng chung cho cả `following` lẫn `reading-history`):

```json
{ "bookId": "...", "currentChapter": 2, "readChapters": [2], "followed": false,
  "lastReadAt": "2026-07-22T03:48:55.110Z", "showOnList": true,
  "book": { "_id": "...", "slugId": "...", "name": "...",
            "cover": [{ "url": "..." }], "lastChapter": 37 },
  "currentChapterData": { "_id": "...", "number": 2, "name": "Chương 2: ..." } }
```

> `book` ở đây là bản **rút gọn** (không có author/status/description) và số
> chương nằm ở `book.lastChapter`, chương đang đọc ở `currentChapterData`.

### Log — `log_api_source.dart`

| Method | Path |
|--------|------|
| POST | `/api/log/views` — `logView` / `logViewOfBook`, bắn ngầm khi mở chương |

---

## Query params

Các model query (`BookFilterModel`, `ChapterQueryModel`, `CommentQueryModel`)
serialize thẳng thành query string, key = tên field:

`page`, `limit`, `sort`, `order` (`asc` | `desc`), `type`, `status`, `time`,
`offset`, `categories`, `bookId`, `chapterId`, `parentId`, `slugId`, `bookType`

Giá trị enum tìm thấy trong snapshot:

| Enum | Giá trị |
|------|---------|
| `BookType` | `convert`, `translate`, `original` |
| `BookStatus` | `full`, `completed`, `drop`, `paused`, `active` |
| `BookSortingType` / `ChapterSortingType` | `new`, `view`, `like`, `update`, `updated`, `createdAt`, `updatedAt`, `totalViews`, `totalLikes`, `lastChapter` |
| leaderboard `time` | `day`, `week`, `month`, `year`, `all` |

> ⚠️ Các enum trên moi từ string pool AOT, **không** suy ra được cái nào đi với
> endpoint nào. Đã test thực tế trên `/api/book`: `sort`, `order`, `sortBy`,
> `orderBy`, `time`, `offset`, `bookType` **đều bị server làm ngơ** — kết quả y
> hệt khi không truyền. Chỉ `limit`, `page`, `status`, `categories` có tác dụng.
> Muốn sắp theo tiêu chí khác phải đổi endpoint (xem bảng ở mục Book).

---

## Models

| Model | Field chính |
|-------|-------------|
| `BookModel` | `id`, `slugId`, `name`, `author`, `categories`, `cover`, `description`, `status`, `bookType`, `isVip`, `totalViews`, `totalLikes`, `followers`, `lastChapter`, `rate`, `createdAt`, `updatedAt` |
| `ChapterModel` | `id`, `bookId`, `name`, `number`, `content`, `decryptedContent`, `paragraphs`, `isLock`, `isUserUnlocked`, `price`, `nav`, `audio`/`audioFiles` |
| `ChapterNavModel` | `prev`, `next` (mỗi cái là `ChapterNavItemModel{id, number, ...}`) |
| `CommentModel` | `id`, `bookId`, `chapterId`, `parentId`, `user`, `content`, `totalLikes`, `totalReplies`, `createdAt` |
| `UserModel` | `id`, `email`, `displayName`, `avatarUrl`, `coin`, `point`, `isVip`, `authProvider`, `followed` |
| `ReadingStateModel` | `bookId`, `chapterId`, `readChapters`, `lastReadAt` |
| `CategoryModel` | `id`, `name`, `slugId`, `totalBooks` |
| `RatingModel` | `avg`, `total`, `star` |

---

## Nội dung chương bị mã hoá — ✅ ĐÃ GIẢI ĐƯỢC

Nội dung `data.content` của `GET /api/v2/chapters/{id}` được mã hoá
**AES-256-CBC + PKCS7**. Đã dịch ngược `libapp.so` bằng Blutter, moi key và
xác minh giải mã sạch 6/6 chương thật.

### Định dạng chuỗi `content`

```
content = "<ciphertextBase64>" + "." + "<ivBase64>"
```

- Ngăn cách bằng **dấu chấm `.`**. Phần sau `.` luôn 24 ký tự base64 (`…==`) = **IV 16 byte**, ngẫu nhiên mỗi request.
- Phần trước `.` là ciphertext base64.

> ⚠️ **Phải tách theo dấu `.` TRƯỚC khi base64-decode.** Nếu decode cả chuỗi
> (bỏ qua `.`) rồi cắt 16 byte đầu/cuối sẽ **lệch alignment** (vì độ dài
> ciphertext-b64 không chia hết cho 4) → lúc được lúc không.

### Khoá (AES-256, 32 byte)

```
KEY (base64) = KEBsZLZ/tAWRnep69QA8rfeCufLtunbeCyDLJ/v2DjY=
```

- Nguồn: `Env.encryptKey` do **`envied`** obfuscate. Trong AOT là 2 mảng
  `List<int>(44)` (tại `pp+0x1aa90` và `pp+0x1aa98`); getter XOR từng cặp
  `enc[i] ^ key[i]` → ra chuỗi base64 44 ký tự → base64-decode = 32 byte key.
- Hàm giải mã: `package:mtc_app/utils/secury.dart` → `decryptString(ivB64, contentB64)`
  (addr `0x66d944`). Mode lấy từ pool: `AESMode.cbc`, padding `PKCS7`, output UTF-8.

### Thuật toán (Python tham chiếu — đã test chạy)

```python
import base64
from Crypto.Cipher import AES
from Crypto.Util.Padding import unpad

KEY = base64.b64decode("KEBsZLZ/tAWRnep69QA8rfeCufLtunbeCyDLJ/v2DjY=")  # 32 byte

def decrypt_chapter(content: str) -> str:
    ct_b64, iv_b64 = content.split(".")          # tách content . iv
    ct = base64.b64decode(ct_b64)
    iv = base64.b64decode(iv_b64)                # 16 byte
    pt = unpad(AES.new(KEY, AES.MODE_CBC, iv).decrypt(ct), 16)
    return pt.decode("utf-8")                    # \n = xuống dòng đoạn văn
```

Dart (dùng package `encrypt`):

```dart
final parts = content.split('.');
final encrypter = Encrypter(AES(Key.fromBase64(_kEncryptKeyB64), mode: AESMode.cbc));
final plain = encrypter.decrypt(
  Encrypted.fromBase64(parts[0]),
  iv: IV.fromBase64(parts[1]),
);
```

> ✅ Không cần header, không cần auth, không cần `hash`. Chương free (`price:0`,
> `isLock:false`) trả content mã hoá đầy đủ, giải được ngay. Chương khoá
> (`isLock:true` / `isUserUnlocked:false`) chưa test — có thể server không trả content.

---

## Khác

- Firebase Android API key trong APK: `***REMOVED_API_KEY***`
  (key loại này public theo thiết kế, không phải secret).
- SDK bên thứ 3: Firebase (Auth/Analytics/Messaging/RemoteConfig), RevenueCat
  (gói VIP), AppLovin MAX + AdMob (quảng cáo), OneSignal (push), flutter_tts (đọc
  truyện bằng giọng nói).
- File đã giải nén: `docs/source_app/` chỉ là **base APK** (không có `libapp.so`).
  `libapp.so` nằm trong `config.arm64_v8a.apk` bên trong file `.xapk`.
