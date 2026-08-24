# 🔬 Nghiên cứu tính năng mới — Mê Truyện Chữ (24-08-2026)

> Chế độ **Research**: chỉ đọc code + đối chiếu ngoài, **không sửa code**. Mọi nhận định về hiện trạng đều dẫn file thật trong `lib/`; mọi tuyên bố bên ngoài đều ghi nguồn/ngày; package đều tra thật pub.dev API (cột *Phụ thuộc*).

---

## 1. Hiện trạng app — chốt bằng đọc code (không đoán)

Ứng dụng Flutter (5 nền tảng: Android/iOS/macOS/Windows/Web, thư mục tương ứng ở root) không có **backend riêng**. Tất cả dữ liệu truyện lấy từ **38 nguồn** qua facade `lib/services/metruyen_api.dart`, mỗi nguồn là một `NovelBackend` (`lib/services/novel_backend.dart`). Đăng nhập dùng Firebase Identity REST (`lib/services/firebase_auth_rest.dart`, key trong `lib/config.dart`), backend xác thực là trang nguồn (metruyenchu…).

| Tính năng | Đã có / file thật |
|---|---|
| **Home + hero + lọc + cuộn vô hạn** | `lib/pages/home_page.dart` (`_loadMore`, `_FilterMenu`) |
| **Chi tiết truyện + liên quan (cùng tác giả/người đăng)** | `lib/pages/detail_page.dart`, widget `lib/widgets/related_stories.dart` |
| **Đọc chương (native)** | `lib/pages/reader_page.dart` — font/cỡ chữ/nền `reader_settings_sheet.dart`, giữ chỗ đọc theo layout `reader_scroll_keeper.dart`, mục lục `reader_chapter_list_sheet.dart`, cache phiên + prefetch chương kế + haptic |
| **Tìm kiếm 1 nguồn** | `lib/pages/search_page.dart` (đi qua `MeTruyenApi.searchStories` → nguồn đang chọn) |
| **Tải xuống EPUB + đọc offline** | `lib/services/epub/*` (`epub_builder`, `epub_download_service`, `epub_store`), màn `lib/pages/download_page.dart`; reader đọc **offline-first** từ file epub: `reader_page.dart:264` `_fetchContent` → `_offlineChapter` |
| **Đang đọc (đồng bộ máy chủ / cục bộ)** | `lib/pages/reading_page.dart`, `lib/services/local_readings.dart`, `lib/services/reading_progress.dart`, `syncReadings` trong `metruyen_api.dart` |
| **Đăng nhập / đăng ký / Google** | `lib/pages/account_page.dart`, `lib/pages/google_login_page.dart`, `lib/services/auth.dart` |
| **Đổi nguồn (chọn 1) + xem khả năng nguồn** | `lib/pages/source_page.dart`, `source_capabilities.dart` |
| **38 nguồn / host dự phòng / cờ "nguồn khoẻ"** | `lib/services/source/source_registry.dart`, `source_http.dart` (`healthy`), facade `sourceHealthy` |

**Không có (đã grep toàn `lib/` + `pubspec.yaml`, kết quả rỗng):** TTS / đọc bằng giọng nói, auto-scroll, theo dõi/ghim truyện thủ công (chỉ có "Đang đọc" tự động), thông báo chương mới, tìm kiếm gộp nguồn, bật/tắt + xếp thứ tự nguồn, tự nhảy nguồn khi nguồn chết, sao lưu/khôi phục tiến độ, gợi ý theo lịch sử, lọc "đã đọc xong", thống kê đọc.

⚠️ **Lưu ý chống trùng báo cáo 20-08:** *"thư viện offline / mở lại EPUB đã tải trong app"* và *"xem chương offline"* **đã có** (`download_page._openBook` + `reader_page._offlineChapter`) — không đưa vào danh sách đề xuất nữa.

---

## 2. Nhìn ra ngoài (đối chiếu trải nghiệm quen thuộc)

> Từ ngày 24-08-2026, không nhớ chính xác từng trang; các mốc dưới là **phổ biến trên app đọc truyện chữ Việt (vBook, WebNovel, Moon+ Reader)** theo trí nhớ, **chưa re-verify từng trang**.

- **vBook / Moon+ Reader**: đều có màn **tủ sách / "theo dõi" ghim thủ công** + **đếm chương mới**, **auto-scroll / auto-read (TTS)**, **thống kê đọc**.
- **WebNovel / app nền tảng**: đẩy mạnh **đăng ký follow truyện + thông báo chương mới**, **gợi ý cá nhân hoá**.
- **App gộp nguồn (dạng aggregator kiểu Nettruyen/Kindle-like)**: có **tìm kiếm/browse gộp nhiều nguồn** và **tự fallback nguồn khi nguồn hỏng**.

Yếu tố môi trường app này (đã đọc code): không có tài khoản riêng, không có backend đẩy → các tính năng "server-side" chỉ tới mức **local + khi mở app**, không vẽ thành làm được ngay.

---

## 3. Đề xuất 10 tính năng (mỗi cái đủ 6 ô)

### F1 — Tự cuộn khi đọc (auto-scroll, kiểu karaoke/tốc độ)
- **Người đọc được gì:** rảnh tay (ăn, tập, làm việc) vẫn đọc được, chữ tự trôi theo tốc độ bạn chọn.
- **App đã có phần nào chưa:** chưa có; `reader_page.dart` đã có `ScrollController` + `reader_scroll_keeper.dart` (giữ chỗ) nên tái dùng được phần cuộn.
- **Sẽ sửa ở đâu:** `lib/pages/reader_page.dart` + thêm điều khiển vào `lib/pages/reader/reader_settings_sheet.dart`; state trong `lib/theme/reader/reader_settings.dart`.
- **Chi phí:** S (<1 buổi).
- **Phụ thuộc:** không cần package — dùng `AnimationController`/`Timer.periodic` + `jumpTo/animateTo` có sẵn trong Flutter; chạy đủ 5 nền tảng.
- **Rủi ro:** thấp; chỉ là điều khiển UI + chống chạy lúc `ScrollController` chưa attach.

### F2 — Đọc bằng giọng nói (TTS)
- **Người đọc được gì:** nghe truyện khi đang bận — biến app thành "sách nói tạm".
- **App đã có phần nào chưa:** chưa có; `reader_page.dart` đã có pipeline nội dung chương trả text thuần (`ChapterContent`), sẵn chỗ móc để phát.
- **Sẽ sửa ở đâu:** `lib/pages/reader_page.dart` (nút play/dừng/tốc độ), thêm controller trong `lib/services/`; cài vào `lib/pages/reader/reader_settings_sheet.dart`.
- **Chi phí:** M (1–3 ngày) — phần lớn là làm UI điều khiển + xử lý nhiều giọng/ngôn ngữ.
- **Phụ thuộc:** `flutter_tts` → **đã verify pub.dev 24-08:** v4.2.5, platforms `android/ios/macos/windows/web` đều có plugin (web dùng Web Speech API — chạy trong Chrome, giọng phụ thuộc hệ điều hành; iOS/macOS cần bật voice tiếng Việt sẵn có).
- **Rủi ro:** chất lượng giọng tiếng Việt tuỳ thiết bị; phát âm tên chương/Tiếng lóng có thể lệch; chạy nền iOS cần audio session riêng (ngoài scope v1).

### F3 — Ghim truyện yêu thích / theo dõi + đếm chương mới (local)
- **Người đọc được gì:** có "tủ sách" riêng để luôn biết truyện nào đang đọc dở, hôm nay có chương mới không — khỏi phải nhớ.
- **App đã có phần nào chưa:** chỉ có "Đang đọc" tự động (`lib/pages/reading_page.dart` + `local_readings.dart`); **chưa có** ghim thủ công / đếm chương mới.
- **Sẽ sửa ở đâu:** model mới trong `lib/models/` + store mới trong `lib/services/` (đọc/ghi giống `local_readings.dart`); thêm phân đoạn hoặc tab từ `lib/pages/reader_page.dart`/`home_page.dart`, badge ở `lib/pages/detail_page.dart`.
- **Chi phí:** S–M.
- **Phụ thuộc:** không cần package — lưu `shared_preferences` như pattern có sẵn (`lib/services/prefs.dart`, `local_readings.dart`); đếm chương mới bằng `fetchChapters`/`fetchBookProgress` có sẵn, chạy khi mở app.
- **Rủi ro:** nguồn chặn khi gọi nhiều `fetch` cùng lúc → cần throttle; không có backend nên "chương mới" chỉ cập nhật lúc mở app, không đẩy thời gian thực.

### F4 — Thông báo "có chương mới" (local poll; push thật cần BE)
- **Người đọc được gì:** mở điện thoại là thấy truyện mình theo có chương mới.
- **App đã có phần nào chưa:** chưa có thông báo; F3 + `health`/`fetchChapters` là tiền đề local.
- **Sẽ sửa ở đâu:** service mới `lib/services/` (lịch poll, so sánh `latestIndex`), hook vào `lib/main.dart` + `epub_download_service.dart` (đã có listener connectivity để tái dùng).
- **Chi phí:** L (>3 ngày nếu làm tử tế nền + nhiều nguồn); M nếu chỉ "kiểm tra khi mở app" (không cần nền).
- **Phụ thuộc:** `flutter_local_notifications` → **verify pub.dev 24-08:** v22.3.0 có platform đủ `android/ios/macos/linux/windows/web`; **cảnh báo thật:** web + Windows hạn chế (web gần như không hẹn giờ nền; Windows cần Start Menu shortcut mới hiện notif — không bảo đảm), iOS/macOS cần quyền + app đã ký. `workmanager` v0.10.9 chỉ Android/iOS/macOS/Web (không Windows), còn `background_fetch` v1.7.0 chỉ Android/iOS — **nền đa nền tảng là điểm nghẽn**.
- **Rủi ro:** đẩy thời gian thực **bắt buộc backend riêng** (hiện không có) — nói thẳng cần dựng BE; bản local bị giới hạn bởi OS nền; tốn pin nếu poll dày.

### F5 — Tìm kiếm gộp nhiều nguồn một lần
- **Người đọc được gì:** gõ một từ khoá, thấy kết quả từ **cả 38 nguồn** một lúc (kèm nhãn nguồn), không phải đổi nguồn từng cái.
- **App đã có phần nào chưa:** có tìm **1 nguồn** (`lib/pages/search_page.dart` → `MeTruyenApi.searchStories` delegate tới `_impl`); registry 38 nguồn sẵn `lib/services/source/source_registry.dart`.
- **Sẽ sửa ở đâu:** thêm hàm gộp trong `lib/services/metruyen_api.dart` (chạy `searchStories` song song qua nhiều source, gộp theo tên truyện), UI `lib/pages/search_page.dart` (đếm/giới hạn kết quả, nhãn nguồn, ảnh dùng `lib/utils/image_cache.dart`).
- **Chi phí:** M.
- **Phụ thuộc:** không cần package mới — dùng `Future.wait` + `SourceRegistry.all` + cache TTL đã có trong `metruyen_api.dart`.
- **Rủi ro:** 38 nguồn × 1 từ khoá = 38 request → bị nguồn chặn/throttle; băng thông; phải bỏ chế độ parallel theo nhóm + TTL để không vỡ. Ai nhiều nguồn chết thì báo riêng "nguồn x lỗi".

### F6 — Bật/tắt + xếp thứ tự nguồn (tùy chỉnh theo người dùng)
- **Người đọc được gì:** ẩn nguồn kém chất lượng/trùng, và khi gộp thì nguồn nào hiện đầu tiên.
- **App đã có phần nào chưa:** `lib/pages/source_page.dart` chỉ **chọn 1 nguồn** + badge khả năng; **chưa có** danh sách bật/tắt/thứ tự.
- **Sẽ sửa ở đâu:** `lib/pages/source_page.dart` (UI reorder + switch), lưu danh sách qua `lib/services/prefs.dart`, lọc trong `lib/services/source/source_registry.dart` (hoặc `MeTruyenApi`).
- **Chi phí:** S–M.
- **Phụ thuộc:** không cần package — `ReorderableListView` (Flutter có sẵn) + `shared_preferences`.
- **Rủi ro:** thấp; phải giữ tương thích ngược về `source.id` đã lưu trong phiên đăng nhập.

### F7 — Tự nhảy nguồn khi nguồn chết / mở chi tiết ở nguồn khác
- **Người đọc được gì:** nguồn đang xem chết thì app tự gợi ý đọc tiếp ở nguồn khác chứ không báo lỗi câm.
- **App đã có phần nào chưa:** có cờ `healthy` (`lib/services/source/source_http.dart`, facade `MetruyenApi.sourceHealthy`) nhưng chỉ **cảnh báo**, chưa tự đổi; `DetailPage` báo lỗi (`_DetailErrorBanner`).
- **Sẽ sửa ở đâu:** `lib/pages/detail_page.dart` (khi lỗi → nút "Thử nguồn khác" tìm truyện cùng tên qua `searchStories` của source khác), logic trong `lib/services/metruyen_api.dart`.
- **Chi phí:** M.
- **Phụ thuộc:** không cần package — tái dùng `searchStories` + `switchSource` sẵn có.
- **Rủi ro:** heuristic "cùng tên = cùng truyện" dính nhầm truyện trùng tên → cần đối chiếu tác giả; dễ làm "lạc" nguồn người dùng đã quen.

### F8 — Sao lưu / khôi phục tiến độ + tuỳ chỉnh (export/import)
- **Người đọc được gì:** đổi máy / mất dữ liệu app vẫn lấy lại được chỗ đang đọc, ghim, bộ lọc.
- **App đã có phần nào chưa:** có sẵn dữ liệu cần sao lưu trong `lib/services/local_readings.dart`, `reading_progress.dart`, `prefs.dart`; **chưa có** export/import. Đây cũng là lớp giảm rủi ro "mất đăng nhập" (`docs/dieu-tra-mat-dang-nhap.md` — nguồn không refresh token như MeTruyenCV thì phải đăng nhập lại, mất progress là trải nghiệm tệ hơn).
- **Sẽ sửa ở đâu:** service `lib/services/backup.dart` (jsonEncode các store + ghi/đọc file), UI trong `lib/pages/account_page.dart`.
- **Chi phí:** S.
- **Phụ thuộc:** không bắt buộc package (dùng `dart:io` + `file_picker` đã có); nếu muốn chia sẻ file ra ngoài thì `share_plus` → **verify pub.dev 24-08** v13.3.0 platforms đủ `android/ios/linux/macos/web/windows`.
- **Rủi ro:** thấp; cần bản đồ phiên bản (migrate như `prefs._migrateLocalReadings` đã làm).

### F9 — Gợi ý truyện theo lịch sử đọc + "Tiếp tục đọc" nổi bật
- **Người đọc được gì:** vừa mở app là thấy dải truyện hợp gu và chỗ đọc dở, không phải tự mò.
- **App đã có phần nào chưa:** có "Đang đọc" (`reading_page.dart`) và dải liên quan tĩnh (`related_stories.dart`); **chưa có** gợi ý cá nhân hoá theo lịch sử.
- **Sẽ sửa ở đâu:** `lib/pages/home_page.dart` (thêm section dưới hero), store lịch sử đã có trong `local_readings.dart` + `reading_progress.dart`, hàm lọc thể loại trong `lib/services/metruyen_api.dart`.
- **Chi phí:** M.
- **Phụ thuộc:** không cần package — dùng dữ liệu local + `fetchStories` theo category.
- **Rủi ro:** heuristic gợi ý có thể lệch gu; nên đặt cạnh danh sách thủ công, không thay thế.

### F10 — Lọc/ẩn truyện đã đọc xong trong "Đang đọc"
- **Người đọc được gì:** danh sách đọc dở gọn lại, không lẫn mớ truyện đã đọc hết.
- **App đã có phần nào chưa:** `lib/pages/reading_page.dart` hiện bỏ toàn bộ lịch sử; **chưa có** filter trạng thái/làm xong (dù data có `statusName`, `latestIndex`, `chapterIndex` để so).
- **Sẽ sửa ở đâu:** `lib/pages/reading_page.dart` (thêm chip lọc), kèm tận dụng `SourceCapabilities` (`lib/services/source/source_capabilities.dart`).
- **Chi phí:** S.
- **Phụ thuộc:** không cần package.
- **Rủi ro:** thấp; cần chuẩn hoá "đã xong" (chapterIndex >= latestIndex) qua nhiều nguồn.

> **Đã loại khỏi danh sách vì không phải feature hoặc thiếu thật:** "thêm Bloc/Riverpod/viết lại kiến trúc" (kiến trúc facade hiện tại hợp quy mô — không phải tính năng); "thư viện offline / mở lại EPUB" (đã có); "push chương mới thật sự" (bắt buộc BE riêng — nêu trong F4 như rủi ro, không vẽ thành làm được ngay).

---

## 4. Xếp hạng theo giá trị / chi phí

| Hạng | Tính năng | Giá trị | Chi phí | Lý do |
|---|---|---|---|---|
| **1** | **F3 Ghim truyện + đếm chương mới** | Cao | S–M | Giữ chân người đọc mỗi ngày; toàn local, không cần BE/package; tận dụng store sẵn |
| **2** | **F2 TTS đọc truyện** | Cao | M | Khác biệt rõ với app chữ thường, dùng khi bận tay; package đã verify đủ 5 nền tảng |
| **3** | **F5 Tìm kiếm gộp nguồn** | Cao | M | Cải thiện thẳng luồng tìm truyện với 38 nguồn; không cần package |
| 4 | F1 Auto-scroll | TB | S | Rẻ nhưng giá trị trung bình |
| 5 | F8 Sao lưu/khôi phục | TB | S | Rẻ, đỡ rủi ro mất đăng nhập |
| 6 | F10 Lọc đã đọc xong | TB | S | Rẻ, làm gọn Đang đọc |
| 7 | F6 Bật/tắt + thứ tự nguồn | TB–Cao | S–M | Nền tảng cho F5 tốt hơn |
| 8 | F9 Gợi ý cá nhân hoá | TB | M | Heuristic, giá trị khó đo |
| 9 | F7 Tự nhảy nguồn | TB | M | Dễ sai heuristic |
| 10 | F4 Thông báo chương mới | Cao | L (+BE) | Cần BE cho push thật; local bị giới hạn OS → để sau |

**Khuyến nghị có điều kiện:** F6 (bật/tắt/thứ tự nguồn) nên làm **trước** F5 để gộp tìm kiếm không quá nóng — giá trị F5 tăng khi người dùng đã định cấu hình nguồn.

---

## 5. Spike — top 3, làm trong <1 buổi, có tiêu chí bỏ sớm

### Spike F3 — Ghim truyện + đếm chương mới (local)
- **Làm gì:** dựng store `FollowedStore` (ghi/đọc `shared_preferences` giống `local_readings.dart`), thêm nút "Ghim" trên `detail_page.dart`; viết hàm đếm chương mới bằng cách `fetchBookProgress`/`fetchChapters` cho N truyện đang ghim, đo thời gian và số request.
- **Tín hiệu thắng:** đếm được chương mới chính xác cho ≥90% truyện ghim trên nguồn chính (metruyenchu) trong <1–2s cho 10 truyện, không vượt quá vài chục request.
- **Tín hiệu thất bại → bỏ:** nguồn chính không cho biết "chương mới nhất / tiến độ" tin cậy (bị chặn, cần loop 38 source) → hạ phạm vi còn "tủ sách ghim tĩnh" hoặc hoãn.

### Spike F2 — TTS đọc truyện
- **Làm gì:** cài `flutter_tts` (verify v4.2.5), phát thử 1 chương text thật từ `ChapterContent`; đếm latency phát giọng tiếng Việt trên máy dev (macOS/Android) và thử tạm dừng/tiếp tục giữ đúng vị trí.
- **Tín hiệu thắng:** phát rõ tiếng Việt, tạm dừng/tiếp đồng bộ vị trí câu, không đơ UI, RAM không tăng đáng kể với chương ~100KB.
- **Tín hiệu thất bại → bỏ:** giọng tiếng Việt thiếu/vỡ trên máy chính, hoặc `flutter_tts` đơ khi ngắt dòng dài → giữ ở mức prototype, không mở rộng.

### Spike F5 — Tìm kiếm gộp nguồn
- **Làm gì:** viết hàm trong `metruyen_api.dart` parallel `searchStories` qua 3–5 nguồn sạch, đo thời gian + tỉ lệ request bị chặn; thử gộp trùng theo (tên + tác giả).
- **Tín hiệu thắng:** kết quả về trong vài giây với tỉ lệ lỗi thấp, gộp trùng chính xác, cache TTL cắt được request lặp.
- **Tín hiệu thất bại → bỏ:** nguồn dễ 429/chặn khi gọi song song, hoặc gộp trùng sai nhiều → hạ còn "search từng nguồn nhưng gộp kết quả tuần tự có giới hạn" hoặc hoãn.

---

## 6. Kết luận (đúng 3 dòng)

**Làm ngay:** F3 (ghim truyện + đếm chương mới local) — rẻ nhất, giữ chân người đọc hằng ngày, không cần BE/package, tận dụng store và `fetchChapters` đã có.  
**Vì sao:** nó tạo thói quen quay lại app mỗi ngày (giá trị cao nhất / chi phí thấp nhất) và mở đường cho F4/F6.  
**Nên bỏ dù nghe hay:** push thông báo chương mới thật sự — app không có backend riêng nên làm đúng phải dựng BE, còn bản local vướng giới hạn nền của iOS/Windows/Web, không đáng sức trước khi có người dùng thật.
