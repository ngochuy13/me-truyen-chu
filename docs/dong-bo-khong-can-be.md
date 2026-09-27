# Đồng bộ nhiều máy mà không dựng backend

Hai tầng, tầng dưới đã làm xong, tầng trên xây **trên** nó chứ không thay nó.

| Tầng | Trạng thái | Cần gì |
|------|-----------|--------|
| **(2) Sao lưu bằng file JSON** — xuất/nhập thủ công | ✅ đã có | không gì |
| **(1) Đồng bộ tự động qua Firestore REST** | ✅ đã có | 1 project Firebase free (đã dựng: `me-truyen-chu`) |

Điểm mấu chốt: **(1) tái dùng gần như toàn bộ (2)**. `BackupService.export()` /
`import()` đã là cặp serialize/merge hoàn chỉnh; tầng đồng bộ chỉ thêm đúng một
việc — thay vì ghi ra file thì `PATCH` lên Firestore, thay vì đọc từ file thì
`GET` về. Toàn bộ luật trộn, chống mất tiến độ, chống nhập trùng đã có sẵn và đã
có test.

---

## 1. Tầng đã có — sao lưu bằng file

**Ở đâu:** tab *Tải xuống* → khối **Sao lưu & Đồng bộ**.

**Code:**

| File | Vai trò |
|------|---------|
| [lib/services/backup.dart](../lib/services/backup.dart) | đóng/mở gói, trộn, kiểm định dạng |
| [lib/services/local_readings.dart](../lib/services/local_readings.dart) | `exportRaw()` / `mergeRaw()` — tủ "Đang đọc" |
| [lib/services/reading_progress.dart](../lib/services/reading_progress.dart) | `exportTable()` / `mergeTable()` — chỗ đọc dở |
| [lib/services/prefs.dart](../lib/services/prefs.dart) | `exportSettings()` / `restoreSettings()` |
| [lib/pages/download/sections/backup_section.dart](../lib/pages/download/sections/backup_section.dart) | UI |
| [test/backup_test.dart](../test/backup_test.dart) | 9 test |

**Hình dạng file** (`metruyen-backup-YYYYMMDD-HHMM.json`):

```json
{
  "app": "metruyen_moi.backup",
  "version": 1,
  "exportedAt": "2026-08-26T10:30:00.000",
  "readings": [ { "source": "metruyenchu", "bookId": "…", "chapterIndex": 30,
                  "updatedAt": "…", "book": { … } } ],
  "progress": { "metruyenchu": { "<bookId>": { "<chapterId>": {"o":1234.5,"r":0.5,"l":"…","t":1756…} } } },
  "settings": { "source": "…", "reader": {…}, "filter": {…}, "epub": {…}, "searchHistory": […] }
}
```

**Ba luật đã cài và đã test:**

1. **Nhập là trộn, không đè.** Mỗi `(nguồn, truyện)` giữ bản `updatedAt` mới
   nhất; mỗi chương giữ bản `t` (dấu thời gian) lớn hơn. File cũ không kéo lùi
   được máy đã đọc xa hơn.
2. **Idempotent.** Nhập cùng một file lần thứ hai báo "không có gì mới".
3. **Không chứa bí mật.** Token/refresh token bị loại khỏi `exportSettings()` —
   file sao lưu hay bị bưng qua Zalo/Drive, lộ token là mất tài khoản. Đường dẫn
   thư mục EPUB cũng bị loại (máy khác path khác).

Cài đặt là phần **đè** duy nhất nên phải tick "Lấy cả cài đặt" mới áp dụng, và
áp dụng xong phải khởi động lại app (các màn đang giữ bản trong RAM).

---

## 2. Tầng đồng bộ tự động — Firestore REST

### 2.1 Vì sao Firestore REST

- App đã gọi Firebase bằng HTTP thuần trong
  [firebase_auth_rest.dart](../lib/services/firebase_auth_rest.dart) → **không
  cần thêm SDK, không cần `google-services.json`, không đụng build native.**
- Free tier (Spark): 1 GiB lưu trữ, 50k đọc + 20k ghi mỗi ngày, **không cần
  thẻ**. Payload của một người dùng cỡ 20–200 KB, đồng bộ vài chục lần/ngày →
  còn cách trần rất xa.
- Không deploy, không container, không phải trả tiền VPS, không phải vá bảo mật.

### 2.2 Mô hình định danh: "mã đồng bộ", không phải tài khoản

Bắt người đọc truyện tạo tài khoản email chỉ để đồng bộ là thừa. Làm thế này:

```
Máy A: sinh mã ngẫu nhiên 100 bit  ->  hiện dạng  KX7M-9QP2-4TLR-8WDC-3FYH
Máy B: gõ đúng mã đó (hoặc quét QR)
       -> hai máy tự dẫn ra cùng docId, cùng khoá mã hoá, không cần đăng nhập
```

Từ mã, dẫn ra **hai** giá trị khác nhau — tách miền bằng tiền tố để id không
tiết lộ gì về khoá:

```
docId = sha256("metruyen.sync.doc.v1|" + code).hex.substring(0, 32)
key   = sha256("metruyen.sync.key.v1|" + code)          // 32 byte -> AES-256
```

Firestore chỉ thấy một chuỗi base64 vô nghĩa. **Mày không đọc được dữ liệu của
người dùng kể cả khi muốn** — đó là điểm khác biệt lớn nhất so với dựng BE thật.

Vẫn cần **Anonymous Auth** dù không có tài khoản: rules bắt `request.auth != null`
để người lạ không thể spam ghi vào project bằng REST.

### 2.3 Việc trên Firebase Console (~5 phút)

1. [console.firebase.google.com](https://console.firebase.google.com) → **Add
   project**. Tắt Google Analytics cho gọn.
2. **Build → Authentication → Get started → Sign-in method → Anonymous → Enable.**
3. **Build → Firestore Database → Create database → Production mode**, chọn region
   `asia-southeast1` (Singapore — gần VN nhất).
4. **Project settings → General → Your apps → Web app (`</>`)** → copy `apiKey`
   và `projectId`.
5. **Firestore → Rules** → dán bên dưới → **Publish**.

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /sync/{syncId} {
      // Phải qua anonymous auth -> người lạ không gọi REST chay được.
      allow read: if request.auth != null && syncId.size() == 32;

      allow write: if request.auth != null
        && syncId.size() == 32
        // Đúng ba trường, không cho nhét thêm gì.
        && request.resource.data.keys().hasOnly(['blob', 'updatedAt', 'device'])
        && request.resource.data.blob is string
        // Chặn nhồi rác; giới hạn cứng của Firestore là 1 MiB/doc.
        && request.resource.data.blob.size() < 900000;
    }
  }
  // Mọi path khác: cấm.
}
```

> `syncId.size() == 32` khớp đúng độ dài docId (32 ký tự hex), **không** liên
> quan tới độ dài mã người dùng gõ. Kẻ tấn công biết `apiKey` (nó nằm trong app,
> luôn public) vẫn không đoán nổi docId — không gian 100 bit.

> **Gói to hơn một document** (tủ truyện cả nghìn bộ): gói được nén gzip trước
> khi mã hoá, vẫn quá ~900 KB thì [`ChunkedSyncDoc`](../lib/services/sync/chunked_sync_doc.dart)
> cắt ra nhiều document — gốc `sync/{docId}` mang `multi1:<N>:<writeId>:…`, phần
> `i` nằm ở `sync/{sha256(docId#part<i>)[:32]}`. Vẫn đúng 3 trường, id vẫn 32
> ký tự, nên **Rules ở trên không phải sửa**. Ghi phần trước, gốc sau; đọc thấy
> phần lệch `writeId` (máy khác đang ghi dở) thì đọc lại, không ghép rác.

### 2.4 Code đã viết

| File | Việc |
|------|------|
| [config.dart](../lib/config.dart) | `syncApiKey`, `syncProjectId` — **tách khỏi** key của metruyenchu |
| [firebase_auth_rest.dart](../lib/services/firebase_auth_rest.dart) | `signInAnonymously()` + dịch `ADMIN_ONLY_OPERATION` sang tiếng Việt |
| [sync/sync_code.dart](../lib/services/sync/sync_code.dart) | sinh/đọc mã 20 ký tự Crockford base32, dẫn ra `docId` + `keyBytes` |
| [sync/sync_crypto.dart](../lib/services/sync/sync_crypto.dart) | AES-256-GCM, IV 12 byte ghép đầu, trả base64 |
| [sync/firestore_doc.dart](../lib/services/sync/firestore_doc.dart) | GET/PATCH đúng một document qua REST |
| [sync/sync_store.dart](../lib/services/sync/sync_store.dart) | mã, refresh token, lần đồng bộ cuối, **dấu vân tay** |
| [sync/sync_service.dart](../lib/services/sync/sync_service.dart) | singleton: kéo → trộn → đẩy, hẹn giờ gộp, quản phiên |
| [download/sections/sync_section.dart](../lib/pages/download/sections/sync_section.dart) | UI trong tab *Tải xuống* |
| [test/sync_test.dart](../test/sync_test.dart) | 22 test, có `MockClient` giả nguyên Firestore + Identity Toolkit |

Chỗ móc vào app:

- `MeTruyenApi.recordReading` → `SyncService.instance.schedule()` (gộp 25 giây)
- `main.dart` → `configure()` lúc bootstrap, một lượt ngay khi mở app, và
  `didChangeAppLifecycleState(resumed)` để kéo về khi quay lại foreground

#### Mã đồng bộ trông thế nào

```
XXXX-XXXX-XXXX-XXXX-XXXX     20 ký tự = 100 bit
```

Bảng chữ Crockford base32 (`0-9`, `A-Z` bỏ `I` `L` `O` `U`) — đọc qua điện thoại
không nhầm `0`/`O` hay `1`/`I`. Lúc nhập, `SyncCode.parse` tự bỏ gạch/khoảng
trắng, tự in hoa và tự sửa `O→0`, `I/L→1`.

#### Vân tay — thứ giữ app trong hạn mức free

`SyncStore.fingerprint` là SHA-256 của gói dữ liệu **sau khi bỏ `exportedAt`**.
Trường đó đổi mỗi lần gọi `export()`, để nguyên thì vân tay không bao giờ trùng
và app sẽ ghi Firestore mỗi lần mở — đúng cái mà vân tay sinh ra để tránh.

### 2.5 Lúc nào thì đồng bộ

| Thời điểm | Vì sao |
|-----------|--------|
| App khởi động / `AppLifecycleState.resumed` | mở máy khác lên là có ngay tiến độ mới |
| Đọc xong một chương, **gộp 25 giây** (`SyncService.debounce`) | đọc liên tục 20 chương chỉ tốn 1 lượt ghi |
| Nút "Đồng bộ ngay" trong khối *Đồng bộ nhiều máy* | khi người dùng muốn chắc chắn |

Cố ý **không** đồng bộ mỗi lần cuộn: chỗ đọc dở trong chương vẫn được gói theo,
nhưng chỉ đi nhờ lượt đẩy của chương kế tiếp. Ngoài ra vân tay còn chặn thêm một
lớp nữa — không có gì đổi thì không ghi, dù hẹn giờ có nổ.

### 2.6 Xung đột hai máy ghi cùng lúc

Không cần transaction, không cần khoá. Vì `import()` là **trộn theo dấu thời
gian từng mục**, chuỗi kéo→trộn→đẩy tự hội tụ:

```
A đọc chương 10, đẩy               -> server = {A:10}
B đọc chương 50 (offline), lên mạng -> kéo {A:10}, trộn -> B có {10, 50} -> giữ 50
                                    -> đẩy {50}
A đồng bộ lần sau                  -> kéo {50}, trộn -> A cũng thành 50   ✔
```

Trường hợp xấu nhất — hai máy `PATCH` đúng cùng một khoảnh khắc — một bản ghi bị
đè, nhưng máy bị đè vẫn giữ nguyên dữ liệu **cục bộ** và lượt đồng bộ kế tiếp đẩy
lại. Không mất vĩnh viễn cái gì.

### 2.7 Giới hạn phải biết trước

| Giới hạn | Con số | Đụng khi nào |
|----------|--------|--------------|
| Kích thước 1 document | 1 MiB | payload hiện tại 20–200 KB → còn xa. Nếu chạm: tách `readings` và `progress` thành hai doc. |
| Ghi / ngày (free) | 20.000 | gộp 25s + vân tay thì một người dùng nặng đô cỡ 50 lượt/ngày |
| Đọc / ngày (free) | 50.000 | tương tự |
| Anonymous user | không giới hạn thực tế | nhớ tái dùng refreshToken, đừng tạo user mới mỗi lần mở app |

### 2.8 Bẫy đã biết

- **Đừng dùng lại `AppConfig.firebaseApiKey`.** Đó là key project của
  metruyenchu; ghi Firestore sẽ 403. Đã tách sẵn thành `AppConfig.syncApiKey` /
  `AppConfig.syncProjectId`.
- **`apiKey` của Firebase là public, không phải bí mật.** Nó nằm trong mọi web
  app Firebase. Cái giữ an toàn là *rules* + *độ dài mã đồng bộ*, không phải key.
- **Mất mã đồng bộ = mất dữ liệu trên server.** Không có "quên mật khẩu" — không
  ai giải mã được. Nên: hiện mã kèm nút Copy + QR, và nhắc người dùng lưu lại.
  Đây chính là lý do tầng (2) phải tồn tại làm lưới an toàn.
- **Không đẩy cài đặt vào luồng tự động.** `SyncService` gọi `import()` với
  `restoreSettings: false`; đổi chỗ đó là cỡ chữ của điện thoại sẽ nhảy sang màn
  desktop mỗi lần đồng bộ. Cài đặt vẫn nằm trong gói — ai muốn thì lấy qua tầng
  (2) bằng file.
- **Nguồn đã gỡ khỏi app** → `import()` bỏ qua và đếm vào `skippedSources`, đừng
  đổ vào nguồn mặc định (đã xử lý sẵn trong `BackupService.import`).

---

## 3. Các đường khác đã cân nhắc

| Cách | Được | Mất |
|------|------|-----|
| **GitHub Gist private** | zero hạ tầng, free | bắt người dùng tự tạo PAT — chỉ hợp cho dev tự dùng |
| **Google Drive appDataFolder** | dùng tài khoản sẵn có của người dùng | phải làm OAuth + màn consent, nặng hơn Firestore nhiều |
| **Thư mục Dropbox/Drive/Syncthing** | miễn phí tuyệt đối, không code | chỉ desktop; mobile chịu |
| **Supabase / PocketBase** | mạnh hơn Firestore | vẫn phải trông một dịch vụ, và Postgres free tier hay ngủ đông |

Firestore REST thắng ở đúng một điểm quyết định với app này: **không phải viết
và không phải nuôi một dòng code server nào**, mà vẫn có đồng bộ thật.
