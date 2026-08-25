# 🔬 Nghiên cứu tính năng mới — Mê Truyện Chữ (25-08-2026)

> Chế độ **Research**: chỉ đọc code + đối chiếu ngoài, **không sửa code** (kết quả chỉ là file doc này).
> Mọi nhận định hiện trạng dẫn file thật trong `lib/`; mọi tuyên bố bên ngoài ghi nguồn + ngày; package đều tra thật API pub.dev ngày 25-08-2026.

Báo cáo trước ([`docs/research-feature-2026-08-24.md`](./research-feature-2026-08-24.md)) đã chốt hiện trạng sâu và đề xuất 10 tính năng (auto-scroll, TTS, ghim truyện + đếm chương mới, thông báo chương mới, tìm kiếm gộp nguồn, bật/tắt + xếp thứ tự nguồn, tự nhảy nguồn, sao lưu/khôi phục, gợi ý cá nhân, lọc truyện đã đọc xong). Báo cáo này **không lặp** 10 mục đó — nó nhắm vào một loạt tính năng **khác / sâu hơn** mà 08-24 chưa đụng tới, và xác minh lại package bằng API pub.dev.

---

## 1. Hiện trạng — chốt bằng đọc code (không đoán)

Ứng dụng Flutter 5 nền tảng (Android/iOS/macOS/Windows/Web), **không backend riêng**. Toàn bộ dữ liệu lấy từ **38 nguồn** qua facade `lib/services/metruyen_api.dart`; đăng nhập dùng Firebase Identity REST (`lib/services/firebase_auth_rest.dart`). Các tính năng đã có (đã xác nhận bằng đọc code, không phải màn hình):

| Tính năng | File thật |
|---|---|
| Home: hero + lọc (status/thể loại/giới/sort) + cuộn vô hạn + feed-cache stale-while-revalidate | `lib/pages/home_page.dart`, `lib/services/feed_cache.dart` |
| Chi tiết truyện + "Cùng tác giả/người đăng", Đọc tiếp chương, chặn chương khoá | `lib/pages/detail_page.dart`, `lib/widgets/related_stories.dart` |
| Reader: chỉnh cỡ chữ/giãn dòng/nền(8 tông)/font(5 font nhúng), giữ chỗ đọc theo layout-signature, prefetch + cache chương, mục lục, disable-screen-off **chưa có**, page-turn **chưa có** | `lib/pages/reader_page.dart`, `reader/reader_settings_sheet.dart`, `reader/reader_scroll_keeper.dart`, `theme/reader/*.dart` |
| Tìm kiếm 1 nguồn (lịch sử + truyện nóng `mostRead`) | `lib/pages/search_page.dart` |
| Tải EPUB + hàng đợi (batch 10, chỉ chạy khi có WiFi) + đọc offline-first từ epub | `lib/services/epub/*`, `lib/pages/download_page.dart` |
| "Đang đọc" dùng chung mọi nguồn (cục bộ 200 mục) + đồng bộ máy chủ khi có phiên | `lib/pages/reading_page.dart`, `lib/services/local_readings.dart`, `lib/services/reading_progress.dart` |
| Đăng nhập/đăng ký/Google, user premium, stat | `lib/pages/account_page.dart`, `google_login_page.dart`, `lib/services/auth.dart` |
| Đổi nguồn (chọn 1) + badge khả năng; `fetchRanking` có ở facade + 33/38 backend, cờ `ranking` — **nhưng không có màn/tab Xếp hạng** | `lib/pages/source_page.dart`, `source/source_capabilities.dart`, `metruyen_api.dart:124`, `api_types.dart:65` (`LeaderboardType` overall/week/vote/comment), `lib/main.dart:214` (5 tab) |

**Không có (đã grep toàn `lib/`, kết quả rỗng):** màn Xếp hạng, wakelock/giữ màn sáng, tự chuyển nền tối theo giờ, đọc liên tục nhiều chương, bookmark/highlight đoạn trong chương, thống kê thời gian đọc, tìm kiếm/sắp xếp trong thư viện "Đang đọc", chia sẻ truyện, import EPUB ngoài, chế độ lật trang.

---

## 2. Nhìn ra ngoài (nguồn + ngày)

- **vBook** (`https://vbook.gitbook.io/`, truy cập 25-08-2026): docs liệt kê **"Nghe truyện trong Vbook"** (TTS/audio), **"Tải truyện về đọc offline"**, **cài thêm nguồn Extension**, Quick Translate, lọc rác → người đọc chữ Việt quen có **nghe truyện**, **đọc local/offline**, và **tuỳ chỉnh nguồn**.
- **Moon+ Reader** (`https://www.moondownload.com/faq.html`, truy cập 25-08-2026): FAQ ghi Pro có **TTS** ("Shake the phone to speak"), **backup/restore**, **highlights/notes**, **widget shelf / tủ sách**, **theme/nền đa dạng**, điều khiển bằng phím tai nghe/Bluetooth → người đọc quen có **ghi chú/đánh dấu đoạn**, **sao lưu**, **tủ sách gọn**, **tuỳ biến nền**.

Hai mốc trên là **có nguồn cấp lại được ngày 25-08-2026**; còn các mô tả chung về "app đọc truyện có màn Xếp hạng / auto-scroll / auto-night" là **kinh nghiệm phổ biến, chưa re-verify từng trang** — ghi vậy để không trình bày như sự thật đo đạc.

---

## 3. Đề xuất 10 tính năng (mỗi cái đủ 6 ô)

Mỗi tính năng đều có dòng *"App đã có phần nào chưa"* dẫn file thật để không trùng thứ app đã có.

### R1 — Màn "Xếp hạng" (thực thi backend đã có, còn thiếu UI)
- **Người đọc được gì:** một chạm là thấy truyện nổi bật / trong tuần / đề cử, khỏi cuộn mò.
- **App đã có phần nào chưa:** backend đã đủ — `LeaderboardType` (`api_types.dart:65`), `MeTruyenApi.fetchRanking` (`metruyen_api.dart:124`), **33/38** backend triển khai `fetchRanking`, cờ `ranking` (`source_capabilities.dart:18`) ghi rõ "màn Xếp hạng" **nhưng màn đó không tồn tại** (`lib/main.dart:214` chỉ có 5 tab). Đây là việc **hoàn thiện UI của khả năng đã xây**.
- **Sẽ sửa ở đâu:** thêm `lib/pages/ranking_page.dart`; thêm entry/tab vào `lib/main.dart` (tái dùng `StoryListTile`, `load_more_footer`, `image_cache` có sẵn); ẩn khi `can.ranking == false`.
- **Chi phí:** S (<1 buổi).
- **Phụ thuộc:** không cần package — tái dùng toàn bộ widget hiện có.
- **Rủi ro:** thấp; 5 nguồn không triển khai ranking thì ẩn tab/cảnh báo theo cờ; tải 4 bảng cùng lúc cần throttle nhẹ.

### R2 — Giữ màn hình sáng khi đọc (wakelock)
- **Người đọc được gì:** màn không tự tối/tắt giữa lúc đang mê truyện.
- **App đã có phần nào chưa:** chưa có (grep `wakelock`/`keepScreenOn` toàn `lib/` rỗng); `reader_page.dart` đã có `AppLifecycleListener` để móc bật/tắt.
- **Sẽ sửa ở đâu:** `lib/pages/reader_page.dart` (bật khi mở reader, tắt khi rời); thêm toggle vào `reader/reader_settings_sheet.dart` + lưu qua `lib/services/prefs.dart`.
- **Chi phí:** S.
- **Phụ thuộc:** `wakelock_plus` **v1.7.0 — verify API pub.dev 25-08:** plugin đủ `android/ios/macos/windows/linux/web` (web dùng pluginClass riêng; Windows/macOS dùng dartPluginClass).
- **Rủi ro:** pin; iOS cần kèm quyền nền đúng cách mới giữ sáng khi ra khỏi app (ở đây chỉ giữ sáng khi ở trong reader nên nhẹ); web/desktop là tuỳ chọn OS.

### R3 — Tự chuyển nền tối theo giờ (auto night mode trong reader)
- **Người đọc được gì:** đọc đêm tự sang nền tối, hết mỏi mắt mà khỏi bật tay.
- **App đã có phần nào chưa:** có **8 nền** (`theme/reader/reader_theme.dart` id light/gray/rose/sepia/tan/taupe/dark/black) nhưng chỉ chọn **thủ công 1 `themeId`** (`reader_settings.dart` + `prefs._kThemeId`), không có lịch giờ.
- **Sẽ sửa ở đâu:** `lib/theme/reader/reader_settings.dart` (thêm `nightStart/nightEnd + themeIdNight`), `reader/reader_settings_sheet.dart` (giao diện), `lib/services/prefs.dart`, chuyển theme khi giờ qua mốc (`Timer` khi đang mở app).
- **Chi phí:** S.
- **Phụ thuộc:** không cần package — kiểm tra giờ cục bộ khi mở reader + `Timer.periodic` cho lần chuyển giữa phiên.
- **Rủi ro:** thấp; chỉ hiệu lực khi app đang mở (không cần nền); cần giữ đúng layout-signature khi đổi theme (theme không đổi cỡ/ngắt dòng nên an toàn).

### R4 — Đọc liên tục nhiều chương (continuous read, tự nối chương kế)
- **Người đọc được gì:** đọc một mạch hết chương này tự sang chương sau, không bấm "Sau" lần nào.
- **App đã có phần nào chưa:** reader hiện **1 chương/1 màn cuộn** với nút "Sau/Trước" thủ công — hết chương hiện `— Hết chương —` + nút đi tiếp (`reader_page.dart:660-677`); đã có `_contentCache` + prefetch chương kế (`reader_page.dart:287-300`) và danh sách `_nav` đủ để biết chương liền kề. Chưa có chế độ gộp/nối tự động.
- **Sẽ sửa ở đâu:** `lib/pages/reader_page.dart` (thêm mode nối: khi cuộn chạm đáy → chèn nội dung chương kế vào cuối, đẩy `_nav`); `reader/reader_scroll_keeper.dart` phải xử lý tiến độ theo **chapter** (không chỉ theo layout) khi nối nhiều chương.
- **Chi phí:** M (1–3 ngày) — phần khó là giữ chỗ đọc dở đúng khi danh sách gộp thay đổi chiều cao.
- **Phụ thuộc:** không cần package — tái dùng `_contentCache`, prefetch, `ChapterNavItem`.
- **Rủi ro:** RAM/pin khi nối nhiều chương (giới hạn ~12 chương như `_maxCached`); dễ loạn tiến độ "Đang đọc" nếu không chia đúng chapter-id — phải spike trước.

### R5 — Đánh dấu / highlight đoạn trong chương + xem lại
- **Người đọc được gì:** tô lại đoạn hay để sau này xem lại, như ghi chú sách giấy.
- **App đã có phần nào chưa:** chưa có bookmark-trong-chương; chỉ có chỗ đọc dở theo pixel (`reader/reading_progress.dart` giữ offset/ratio — đúng ý tưởng để mở rộng sang bookmark).
- **Sẽ sửa ở đâu:** store mới trong `lib/services/` (kiểu `reading_progress.dart`, lưu `shared_preferences`); `lib/pages/reader_page.dart` (chọn đoạn → thêm bookmark); màn "Ghi chú" xem lại (đặt cạnh `reader_chapter_list_sheet.dart`).
- **Chi phí:** M.
- **Phụ thuộc:** không cần package.
- **Rủi ro:** offset bookmark cũng phụ thuộc layout (đổi cỡ chữ là lệch) — dùng tỉ lệ + đoạn đầu/đuôi như pattern cũ; mỗi nguồn ngắt dòng khác nhau nên bookmark cần bám **text** chứ không chỉ pixel.

### R6 — Thống kê & ước lượng thời gian đọc
- **Người đọc được gì:** biết hôm nay đọc được bao nhiêu phút/từ, chương còn bao lâu.
- **App đã có phần nào chưa:** `recordReading` (`metruyen_api.dart`) ghi nhận chương kèm timestamp nhưng không tổng hợp; `account_page.dart` có `_StatRow` nhưng chỉ hiện stat của backend. Chưa có đếm thời gian/từ theo ngày, chưa có "ước lượng còn ~X phút".
- **Sẽ sửa ở đâu:** service mới trong `lib/services/` (đếm phiên đọc từ `reader_scroll_keeper` timestamp + số từ `ChapterContent`); hiển thị ở `lib/pages/account_page.dart` (dùng `_StatRow`) và bảng settings reader.
- **Chi phí:** S–M.
- **Phụ thuộc:** không cần package (đếm từ có sẵn từ `ChapterContent.text`).
- **Rủi ro:** ý nghĩa số liệu khó đo nếu không có benchmark người thật; **chỉ local** (không backend nên không đồng bộ được giữa máy).

### R7 — Tìm kiếm / lọc / sắp xếp trong thư viện "Đang đọc"
- **Người đọc được gì:** lướt 200 truyện trong Đang đọc mà tìm được ngay truyện cần, xếp theo ý mình.
- **App đã có phần nào chưa:** `reading_page.dart` chỉ là `ListView.separated` toàn bộ `localReadings.all()` (tối đa 200, `local_readings.dart:22`), không có ô tìm kiếm hay chip sắp xếp.
- **Sẽ sửa ở đâu:** `lib/pages/reading_page.dart` (thêm `TextField` lọc + chip sắp xếp mới nhất/tên/tiến độ); tái dùng `SearchPage`/`history_suggestion_chip` thuần UI nếu cần gợi ý.
- **Chi phí:** S.
- **Phụ thuộc:** không cần package.
- **Rủi ro:** thấp; chỉ là lọc client-side trên list đã có trong bộ nhớ.

### R8 — Chia sẻ truyện / sinh thẻ giới thiệu
- **Người đọc được gì:** gửi truyện hay cho bạn bè bằng một chạm.
- **App đã có phần nào chưa:** chưa có nút chia sẻ ở đâu (grep `share` trên `lib/pages/` rỗng).
- **Sẽ sửa ở đâu:** `lib/pages/detail_page.dart` (nút Share, tạo chuỗi tiêu đề + link **trang gốc của nguồn**); có thể sinh ảnh thẻ bằng render widget có sẵn.
- **Chi phí:** S–M.
- **Phụ thuộc:** `share_plus` **v13.3.0 — verify API pub.dev 25-08:** plugin đủ `android/ios/macos/windows/linux/web`.
- **Rủi ro:** bản quyền — chỉ trỏ về trang chính chủ nguồn, không đăng tải nội dung; cần `Story` có `poster.url` + link nguồn (một số nguồn không để `poster.url` -> thẻ không có ảnh, cần fallback).

### R9 — Import / mở EPUB ngoài trong app
- **Người đọc được gì:** có file .epub sẵn (mua, tải tay) thì đọc ngay trong app thay vì app riêng.
- **App đã có phần nào chưa:** `download_page.dart` chỉ quét **epub do chính app tạo** — reader dựa vào `OEBPS/metruyen.json` (chứa `source` + `bookId`, xem `epub_manifest.dart`, `epub_builder.dart:122`). EPUB ngoài thiếu file này → `readManifestSync` trả `null` → không xuất hiện trong thư viện. Đã có sẵn `file_picker` (dependency trong `pubspec.yaml`) để chọn file.
- **Sẽ sửa ở đâu:** bộ đọc manifest "generic" trong `lib/services/epub/` (đọc từ `content.opf`/toc thay vì `metruyen.json`); khoá reader bằng một `source` ảo "local" + `bookId` gán từ file để tiến độ không đụng nguồn thật.
- **Chi phí:** M–L (>3 ngày) — phần khó là parse manifest chuẩn EPUB + ánh xạ id chương sang `ReaderPage`.
- **Phụ thuộc:** không cần package mới (dùng `archive` — đã có trong `pubspec.yaml`).
- **Rủi ro:** chất lượng EPUB ngoài không chuẩn (lỗi toc, thiếu dc:title); trùng `bookId` ảo dễ đè tiến độ nếu không hash riêng theo nội dung file; phạm vi "đọc offline file ngoài" nên cân nhắc so với R4/R1.

### R10 — Chế độ lật trang (page-turn) cho reader
- **Người đọc được gì:** ai quen đọc sách giấy thì lật trang trái/phải thay vì cuộn.
- **App đã có phần nào chưa:** reader **chỉ có chế độ cuộn** — `reader_page.dart` dựng `ChapterContent` trong `ListView` + `reader_scroll_keeper.dart` tính offset theo cuộn; không có phân trang.
- **Sẽ sửa ở đâu:** thêm mode vào `lib/pages/reader_page.dart` (chia text theo chiều cao cột để tạo trang, dùng `PageView`); `reader_scroll_keeper.dart` cần biến thể lưu **số trang** thay vì offset pixel.
- **Chi phí:** M–L.
- **Phụ thuộc:** không cần package (`PageView` có sẵn trong Flutter); phân trang thủ công theo `TextPainter` (hoặc dùng package text layout — chưa verify).
- **Rủi ro:** đây là **khối lượng lớn nhất** — ngắt trang phải khớp layout signature, nhiều phần tử/superscript có thể lệch; xung đột với R4 (cuộn). Nên làm **sau** R4, hoặc bỏ nếu R4 thắng về độ phổ biến.

> **Cân nhắc phương án thay thế thay vì R10:** giữ thuần cuộn như hiện tại (như app chữ Việt quen dùng cuộn hơn lật trang) và dồn sức vào R4 — khuyến nghị dưới đây.

---

## 4. Xếp hạng theo giá trị / chi phí

| Hạng | Tính năng | Giá trị | Chi phí | Lý do |
|---|---|---|---|---|
| **1** | **R1 Màn Xếp hạng** | Cao | **S** | Backend + enum + cờ đã xây sẵn, chỉ thiếu UI → ROI tốt nhất đợt này |
| **2** | **R7 Tìm/lọc/sắp xếp Đang đọc** | Cao | **S** | Thư viện 200 mục sẽ phình; tìm nhanh giữ chân người dùng hằng ngày |
| **3** | **R4 Đọc liên tục nhiều chương** | Cao | M | Trải nghiệm lõi khác biệt rõ so với app chữ; M nhưng spike rẻ để de-risk |
| 4 | R3 Auto-night | TB | S | Rẻ, chống mỏi mắt đêm, dễ làm |
| 5 | R2 Wakelock | TB | S | Rẻ, mong đợi phổ biến của người đọc |
| 6 | R8 Chia sẻ | TB–Cao | S–M | Marketing lan truyền rẻ, nhưng chưa có người dùng thật để khai thác |
| 7 | R6 Thống kê thời gian | TB | S–M | Số liệu ý nghĩa khó đo, chỉ local |
| 8 | R5 Bookmark/highlight | TB | M | Moon+ có, nhưng offset theo layout khó giữ chính xác đa nguồn |
| 9 | R9 Import EPUB ngoài | TB | M–L | Tốn nhiều, cần parser chuẩn + source ảo; lợi ích hẹp hơn R4 |
| 10 | R10 Page-turn | TB | M–L | Khối lượng lớn nhất, xung đột R4, người đọc chữ Việt chuộng cuộn |

---

## 5. Spike — top 3, làm trong <1 buổi, có tiêu chí bỏ sớm

### Spike R1 — Màn Xếp hạng
- **Làm gì:** dựng `ranking_page.dart` đơn giản, gọi `fetchRanking(type: overall)` trên nguồn chính (metruyenchu) + 2 nguồn khác, render bằng `StoryListTile`; đo thời gian tải 4 bảng (overall/week/vote/comment) + xem nguồn nào trả rỗng.
- **Tín hiệu thắng:** 4 bảng về trong <1–2s, ≥90% truyện có đủ ảnh bìa + trạng thái; UI không rối khi nguồn thiếu ranking.
- **Tín hiệu thất bại → bỏ:** nhiều nguồn trả ranking lỗi/rỗng hoặc cùng một bảng nguồn nào cũng đơ >3s → hạ ở mức "chỉ overall, ẩn tab theo cờ `ranking`" hoặc hoãn.

### Spike R7 — Tìm/lọc/sắp xếp trong Đang đọc
- **Làm gì:** thêm `TextField` lọc client-side + chip sắp xếp vào `reading_page.dart` (chạy trực tiếp trên `localReadings.all()` đã có trong bộ nhớ), quay tay kiểm tra với 200 mục.
- **Tín hiệu thắng:** lọc 200 mục trả kết quả <50ms không lag khi gõ từng ký tự; sắp theo tên/tiến độ hiển thị đúng.
- **Tín hiệu thất bại → bỏ:** nếu input gõ nhanh gây rebuild lag cả tab (IndexedStack chung) → thêm debounce, nếu vẫn lag thì bỏ sắp xếp, giữ tìm.

### Spike R4 — Đọc liên tục nhiều chương
- **Làm gì:** prototype: khi cuộn chạm đáy chương hiện tại → append nội dung `_nav[i+1]` vào cuối `ListView`, cập nhật "Đang đọc" đúng chapter-id; đo RAM với 3–5 chương ~100KB/chương và kiểm tra tiến độ có nhảy đúng chapter khi thoát.
- **Tín hiệu thắng:** đọc liền 3–5 chương không giật, RAM ổn định, "Đang đọc" ghi đúng chương mới nhất; giữ chỗ đọc không lệch sau đổi cỡ chữ.
- **Tín hiệu thất bại → bỏ:** nếu `reader_scroll_keeper` không giữ đúng chỗ với list gộp nhiều chương (offset/chapter lẫn nhau) → hạ còn "nút Sau tự cuộn mượt hơn" hoặc hoãn, không làm nửa vời.

---

## 6. Kết luận (đúng 3 dòng)

**Nên làm ngay:** R1 (màn "Xếp hạng") + R7 (tìm/lọc trong Đang đọc) — cả hai chi phí S, **tận dụng đúng phần backend/store đã xây sẵn** (`fetchRanking` 33/38 nguồn sẵn, kho 200 mục sẵn) nên hoàn thiện trong vài buổi, giá trị tăng ngay cho trải nghiệm hàng ngày.  
**Vì sao:** chúng là mảnh UI thiếu của khả năng đã có (không rủi ro package/backend), và giữ chân người dùng quen tìm nhanh truyện trong thư viện lớn hơn là thêm trải nghiệm mới tốn sức.  
**Nên bỏ dù nghe hay:** R10 (chế độ lật trang) — người đọc chữ Việt quen cuộn, khối lượng xây phân trang thủ công lớn nhất, lại xung đột trực tiếp với R4 (đọc liên tục), nên dồn sức vào R4 thay vì làm cả hai.
