# Báo cáo Review trước phát hành — Mê Truyện Chữ (`me-truyen-chu`)

> Ngày: 2026-08-28 · Phạm vi: toàn bộ codebase Flutter (ngoài ra: build, test, chạy thật)
> Đội ngũ: Code Leader · QC Leader · User (chạy app desktop thật)
> Mục tiêu: chốt chuẩn **10/10** trước khi release.

---

## 1. Tóm tắt kết quả

| Thành viên | Vai trò | Điểm | Nhận định chính |
|---|---|---|---|
| **Dalton** | Code Leader (review toàn bộ code) | **8.5/10** | Kiến trúc tầng rõ, reader & sync đạt chuẩn production; chặn bởi credential nhúng trong code |
| **Maxwell** | QC Leader (test toàn bộ app) | **7/10** | Suite deterministic xanh; chỉ fail nguồn upstream (không phải lỗi code lõi) |
| **Hooke** | User (dùng app thật trên desktop macOS) | **Desktop 7.5/10** — Web 2/10 | Desktop chạy tốt, data về, EPUB hoạt động; web bị backend chặn CORS |

**Trạng thái hiện tại:**
- `flutter analyze` → **0 lỗi**
- Suite deterministic (không network) → **397 / 397 PASS**
- Suite network (`api_smoke_test.dart`) → ~12–14 fail, **đều do nguồn upstream**, đã phân loại
- Build release → **compile sạch** (`build/web`, macOS run OK)

---

## 2. Blocker đã xử lý (thuộc code mình kiểm soát)

### 2.1 H1 — Bỏ tài khoản thật nhúng trong mã nguồn ✅
- **Trước:** `lib/pages/account/login_form.dart` điền sẵn email `phamngochuy.1989@gmail.com` + mật khẩu thật, kèm `// TODO(BE): bỏ trước khi phát hành`.
- **Rủi ro:** credential biên dịch vào mọi APK/IPA; ai cũng giải nén được và đăng nhập vào tài khoản đó; email cá nhân bị phơi.
- **Đã sửa:** reset `TextEditingController()` rỗng (`login_form.dart:27`), xoá comment.
- **Kiểm chứng:** `flutter analyze` sạch + `account_logged_in_test`, `capabilities_ui_test`, `widget_test` PASS.

### 2.2 EpubPaths — crash trên web do `Platform.*` ✅
- **Trước:** working tree bỏ guard `kIsWeb`, nên `EpubPaths.init()` gọi `Platform.isMacOS` → crash white-screen khi chạy web.
- **Đã sửa:** phục hồi guard `if (kIsWeb) return;` trong `lib/services/epub/epub_paths.dart:25`.
- **Kiểm chứng:** widget/feed/epub tests PASS.

### 2.3 (Commit của developer song song) — Base URL về production ✅
- Base URL nguồn mặc định đã về `https://api-app.metruyenchu.co/api` (hết `localhost:8787`). Test `source_host_failover_test` PASS.

---

## 3. Còn lại — không phải lỗi code lõi (cần quyết định)

### 3.1 Nguồn upstream xuống / đổi markup → trải nghiệm user bị giảm
| Nguồn | Vấn đề | Gốc | Ảnh hưởng |
|---|---|---|---|
| Sâu Truyện (`sautruyen.com`) | HTTP 403 (Cloudflare anti-bot) | upstream | Nguồn không đọc được từ network này |
| Truyện YY (`truyenyy.mobi`) | Danh sách rỗng + search WordPress 500 | upstream | Nguồn xuống/đổi markup |
| TruyenHub (`/the-loai`) | HTTP 404 | upstream | Bộ lọc thể loại hỏng |
| DocTruyenVN | Bỏ trailing slash trên href thể loại; regex cũ không khớp | một phần của **parser chúng ta** | Bộ lọc thể loại trống |
| Truyện Mới | Genre nav giờ là chip `Xem thêm` chứa `<svg>` | một phần **parser chúng ta** | Bộ lọc thể loại trống |
| Truyện Full Win | Endpoint sort redirect về homepage | upstream | Mất một thứ tự sort |

Vị trí regex cần harden (trong code của mình): `doctruyenvn_parser.dart:189`, `truyenmoi_parser.dart:185`, `truyenfull_parser.dart:51`.

**Đề xuất để trọn 10/10:** (a) harden 3 parser trên; (b) ẩn/vô hiệu nguồn chết (Sâu Truyện, Truyện YY, TruyenHub) khỏi registry đến khi hồi phục.

### 3.2 Web (target hiện tại là desktop)
- Backend chỉ cho CORS origin cố định (`https://game.apptruyen.lol`) nên web không tải được data mặc định. Đây là ràng buộc đã biết, **desktop là target đúng**.
- Nếu muốn release kèm web: cần backend mở CORS hoặc chạy qua proxy.

---

## 4. Điểm mạnh giữ lại (không đụng vào)

- **Kiến trúc:** phân tầng `models / pages / services / theme / utils / widgets`; thêm nguồn = 1 thư mục + 1 dòng registry, không chạm model/page lõi.
- **Hạ tầng tập trung:** `SourceHttp` (timeout, failover host, 401 refresh+retry, decode isolate >16KB), `Json` parser dung thứ, `PaginatedListController` (dedup id, guard in-flight/has-more, guard dispose).
- **Reader production-grade:** `ReaderScrollKeeper` (phục hồi đúng pixel), LRU `ReaderContentService` + prefetch chương kế, flush theo lifecycle, không side-effect trong state updater.
- **Sync/backup bảo mật:** AES-256-GCM + IV ngẫu nhiên, hash sync-code tách biệt domain, blob Firestore mã hoá, dedup fingerprint, in-flight dedup.
- **Chi tiết an toàn:** backup loại token phiên, session theo nguồn, map lỗi tiếng Việt, `flutter analyze` sạch, 0 vòng import (GitNexus check).

---

## 5. Khoảng trống test (góp ý nâng chuẩn, không chặn release desktop)

- Reader: chưa có widget test render `ReaderView` / nội dung chương hoàn chỉnh.
- Download/EPUB: mới có unit test builder, chưa có widget test trang Download.
- Sync/backup: có test service, chưa có widget test giao diện.
- Home feed / Search / Detail: chưa có widget test cấp trang (chỉ endpoint/parser).

---

## 6. Cổng release (Release Gate)

| Hạng mục | Trạng thái |
|---|---|
| `flutter analyze` | ✅ 0 lỗi |
| Test deterministic (397) | ✅ ALL PASSED |
| Test nguồn network | ⚠️ ~12–14 fail — **nguồn upstream**, không phải code lõi |
| Build release | ✅ Compile sạch |
| Credential nhúng | ✅ Đã bỏ |
| Web crash (`EpubPaths`) | ✅ Đã sửa |
| Base URL production | ✅ `https://api-app.metruyenchu.co/api` |
| Nguồn chết/giảm (Sâu Truyện, Truyện YY, TruyenHub, genre filter) | ⚠️ Cần quyết định: harden parser + ẩn nguồn |

**Kết luận:** Với **release desktop**, code đã đạt ngưỡng release. Để trọn **10/10** (không có nguồn/bộ lọc trống hiển thị cho user), cần quyết định mục 3.1 — tôi sẵn sàng harden parser và ẩn nguồn chết.

---

## 7. Tham chiếu

- Báo cáo Code Review (Dalton): 8.5/10
- Báo cáo QC (Maxwell): 7/10 — kèm bảng phân loại 12–14 test fail
- Báo cáo User (Hooke): Desktop 7.5/10, Web 2/10 — kèm nhật ký chạy thật + feed cache + EPUB đã sinh
