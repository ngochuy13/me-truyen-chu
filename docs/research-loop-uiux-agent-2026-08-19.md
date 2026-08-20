# Research Loop — UI/UX & Performance (agent đêm)
**Dự án:** Mê Truyện Chữ (Flutter, `metruyen_moi`) · Ngày 2026-08-19
> File riêng của agent (script launchd ghi vào `research-loop-uiux-2026-08-19.md`, không đụng file đó).
> Mỗi lượt APPEND một section có timestamp. Không sửa code.

---

## 1. Agent vòng — 2026-08-19 · 17:54 +07

> Phạm vi vòng này: `reader_page.dart` (toàn 737 dòng), `reader_scroll_keeper.dart`,
> `main.dart`, `source_page.dart`, `google_login_page.dart`, `prefs.dart`,
> `related_stories.dart`, `novel_backend.dart`, `formatters.dart`,
> `epub_download_service.dart` (onRead/queue/rebuild).
> `flutter analyze` → **No issues found** (3.2s, exit 0).

### 1.1 Phát hiện MỚI

**A1-N1 · P2 — Race trong `ReaderPage._load()`: response cũ ghi đè nội dung chương sau khi user đã lật**
- **Vị trí:** `reader_page.dart:306-339` — `_load()` bắt đầu:
  ```
  final content = await _fetchContent(_chapterId);   // :312 — chụp _chapterId LÚC GỌI
  if (!mounted) return;
  setState(() => _content = content);                // :314 — KHÔNG kiểm tra _chapterId có đổi chưa
  ```
- **Kịch bản:** user mở chương A → `_load()` chạy (skeleton). Trong khi A còn tải
  (mạng chậm), user bấm "Sau" (nút hoặc phím →, `body: Focus` nhận phím cả khi
  đang skeleton) → `_goTo(B)` → B chưa có trong `_contentCache` → `_load()` thứ hai
  chạy song song. Hai fetch đua nhau; **ai về sau thắng**: nếu A về muộn hơn B thì
  `_content = A` dù `_chapterId == B` → màn hình hiển thị **sai chương** (vẫn hiện
  tên/nút điều hướng của B theo `_chapterId`, thân bài là A), `recordReading`
  (:323) ghi theo chương cũ, `_keeper.restore(_chapterId)` (:331) restore vị trí
  của B lên cây chữ của A. Trạng thái sai **kéo dài** đến khi user thao tác lại
  (không tự hồi phục, vì load-B đã xong rồi).
- **Tác động:** P2 — không crash, nhưng hiển thị nhầm nội dung là lỗi đúng-sai của
  một app đọc; cửa sổ mở rộng khi mạng chậm (đúng lúc UX tệ nhất).
- **Đề xuất:** chụp `final id = _chapterId;` trước await, sau await
  `if (id != _chapterId) return;` (hoặc counter generation như `EpubDownloadService._gen`).
  Chi phí ~5 dòng, áp trong `_load()` + `_doLoadNav()` (cùng kiểu, nhẹ hơn vì chỉ là nav).

**A1-N2 · P3 — `_GoogleLoginPage` không `dispose()` `WebViewController`**
- **Vị trí:** `google_login_page.dart:40` (`late final WebViewController _controller`)
  — class `_GoogleLoginPageState` **không có method `dispose`** (đã grep xác nhận).
- **Phân tích:** `webview_flutter 4.x` khuyến nghị `controller.dispose()` khi page
  teardown để giải native view (WKWebView trên iOS / WebView Android). Hiện khi user
  đóng/hoàn tất OAuth, page pop mà controller chỉ chờ GC — mỗi lần mở trang đăng
  nhập Google có thể giữ một native webview sống thêm; trên iOS (WKWebView nặng)
  là rò rỉ RAM thực tế nếu user thử đăng nhập nhiều lần.
- **Đề xuất:** thêm
  ```
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  ```
  Chi phí 3 dòng. (Logic intercept token ở file này là gọn và đúng — chỉ thiếu dispose.)

### 1.2 Xác nhận lại mục cũ quan trọng (vẫn MỞ)
- **P1-1** (kéo slider rebuild toàn `ReaderPage`) — VẪN CÒN: `reader_page.dart:415`
  `onChanged: (next) => setState(() => _settings = next)`; grep toàn repo
  `ValueNotifier<ReaderSettings>` → 0 hit. Chưa sửa.
- **P1-2** (parse HTML chương trên main isolate) — VẪN CÒN: grep `Isolate.run` trong
  `services/sources/` chỉ hit `metruyenchu_crypto.dart:56` (AES decode). ~10 backend
  HTML khác vẫn parse đồng bộ main isolate. Chưa sửa.
- **V2-P2** (`ReadingProgressStore.save()` encode main isolate) — VẪN CÒN:
  `reader_scroll_keeper.dart:151-154` vẫn `Timer` + `_save()` → `jsonEncode`
  (xem `services/reading_progress.dart`). Chưa sửa.

### 1.3 Đã soi, KHÔNG phải vấn đề mới (nhắc để vòng sau khỏi lặp)
- `source_page.dart` (97 dòng): `ListView` không lazy nhưng chỉ ~40 tile `StatelessWidget`
  + `GlassCard` (InkWell có sẵn khi `onTap != null`) — nhỏ, không đáng tối ưu.
  Đổi nguồn không confirm — chấp nhận được vì có snackbar "Đã chuyển sang nguồn…"
  (`main.dart:91-97`).
- `related_stories.dart`: tự ẩn khi rỗng/lỗi đúng; `metruyen_api.dart` có
  `_relatedCache` per-nguồn (detail_page không gọi API trùng — L4.1 phần related
  nhẹ hơn loop 4 đánh giá; vẫn thiếu in-flight dedup chung).
- `epub_download_service.dart`: queue theo bookId, `_queued` chống trùng, WiFi-gate,
  batch 10 + throttle 40ms + fail-backoff + gen-cancel — sạch. `_queued` chỉ thoát
  khi done/error/cancelAll (truyện "chờ WiFi" quay lại đầu hàng đợi đúng). Không ghi.
- `reader_scroll_keeper.dart`: restore theo layout-signature + 2 nhịp nhảy +
  `_restoring` guard — đúng như các loop đã ghi (V2-P3 vẫn là nit timer, không lặp).
- `main.dart` RootShell: `_built` lazy + `ValueKey(_epoch)` remount khi đổi nguồn —
  đúng; V3-P2 (hero timer 5s chạy nền khi tab ẩn, `home_page.dart:488-491`) VẪN CÒN.

### 1.4 Kết luận vòng
- **P1 mới: 0.** P1-1/P1-2 vẫn mở — vẫn là việc đáng làm nhất.
- **P2 mới: 1** — race `_load()` reader (A1-N1): lỗi hiển thị sai chương khi lật
  trong lúc tải, fix ~5 dòng.
- **P3 mới: 1** — thiếu `dispose` WebViewController (A1-N2).
- Build sạch (`flutter analyze` No issues found).

## 2. Agent vòng — 2026-08-19 · 18:55 +07

> Phạm vi vòng này (xoay sang các tầng ÍT được soi nhất): `download_page.dart` (toàn 338
> dòng), `download/download_sections.dart` (421), `services/firebase_auth_rest.dart` (151),
> `services/source/html_text.dart` (66), `utils/responsive.dart` (49),
> `reader/reader_settings_sheet.dart` + `reader_settings_controls.dart` (soi lại P1-1).
> `flutter analyze` → **No issues found** (1.6s, exit 0).

### 2.1 Phát hiện MỚI

**A2-N1 · P2 — Tab "Tải xuống" KHÔNG lazy khi thư viện offline lớn**
- **Vị trí:** `download_page.dart:305-335` — `body: ListView(padding:..., children: [...])`
  (dạng **eager** `children`, KHÔNG phải `ListView.builder`). Bên trong,
  `DownloadedSection` (`download_sections.dart:272-277`) render toàn bộ danh sách bằng
  `for (final b in books) _DownloadedTile(...)` — **mỗi tile build ngay**, không virtualize.
- **Kịch bản:** user tải về máy nhiều truyện (hàng chục–hàng trăm `.epub`). Mỗi lần
  (a) một download vừa xong → `_onStatus` (`download_page.dart:52-54`) gọi lại
  `_loadList()`, (b) đổi path/enabled → `_save` (:56-61) cũng gọi `_loadList()`,
  (c) bấm Làm mới (:301) → **quét lại thư mục (Isolate) + setState rebuild cả ListView
  eager**, tức vật liệu hoá mọi `_DownloadedTile` (ListTile + icon + text + nút) mỗi lần.
  Chi phí rebuild **tăng tuyến tính theo số truyện đã tải**, không giới hạn theo số ô
  nhìn thấy. Khác với 4 màn danh sách chính đã dùng Sliver/pagination đúng — tab này chưa.
- **Tác động:** P2 — không crash; jank khi thư viện offline phình (chính là use case
  "lướt nhiều rồi tải về"), trùng mục tiêu "giải phóng RAM/dung lượng" mà tab này nhắm tới.
- **Đề xuất:** đổi `DownloadedSection` sang `SliverList` (trong `CustomScrollView`) hoặc
  `ListView.builder` với `itemBuilder` → chỉ tile nhìn thấy mới build. Cost thấp, impact
  tăng cùng quy mô thư viện.

**A2-N2 · P3 — `Colors.green` hardcode ở icon truyện đã tải xong (bỏ token sẵn)**
- **Vị trí:** `download_sections.dart:300-301` —
  `color: book.complete ? Colors.green : theme.colorScheme.outline`.
- **Phân tích:** lặp đúng lỗi token đã ghi ở L3.1 (`_StatusPill`, `story_list_tile.dart:336-340`)
  nhưng ở một file khác: `Colors.green` (Material default) không tối ưu cho dark theme
  và bỏ qua token `AppPalette.online` (dark `#3FB950`) mà app đã có. Gộp chung fix token.
- **Đề xuất:** dùng `theme`/`AppPalette.online` thay `Colors.green`. P3, cosmetic + DRY.

### 2.2 Xác nhận lại mục cũ quan trọng (vẫn MỞ)
- **P1-1 (kéo slider rebuild toàn ReaderPage) — VẪN CÒN.** `reader_page.dart:415`
  `onChanged: (next) => setState(() => _settings = next)` vẫn `setState` cả State
  ReaderPage → mỗi nấc trượt rebuild Scaffold + cây chữ (body `Text`). Lưu ý thêm:
  `_LocalSlider` (`reader_settings_sheet.dart:132-201`) đã cô lập rebuild **trong sheet**
  (tự giữ `_local`), nhưng callback `onChanged` **bắn ra ngoài vào state của ReaderPage**
  nên tối ưu trong sheet KHÔNG xoá được rebuild reader phía sau. Fix đúng phải route giá
  trị slider "sống" qua `ValueNotifier<ReaderSettings>` + `ValueListenableBuilder` quanh
  **chỉ** subtree body, không qua `setState` của page. grep `ValueNotifier<ReaderSettings>`
  → 0 hit, chưa sửa.
- **P1-2 (parse HTML chương trên main isolate) — VẪN CÒN.** grep `Isolate.run` trong
  `services/sources/` → chỉ `metruyenchu/metruyenchu_crypto.dart:56` (AES). ~10 backend
  HTML khác vẫn parse đồng bộ main isolate. Chưa sửa.
- **P2-5 (`prefetchCovers` giữ ImageStreamListener) — VẪN CÒN** nhưng CÓ rationale
  (`image_cache.dart:46-57`: chặn ≤10 nên không lo rò rỉ). Giữ nguyên ghi nhận, không lên mức.

### 2.3 Đã soi, KHÔNG phải vấn đề mới (nhắc để vòng sau khỏi lặp)
- `firebase_auth_rest.dart` (151 dòng): lỗi Firebase dịch tiếng Việt đầy đủ + chính xác
  (`_mapError` :129-148), timeout 20s mọi call, `dispose()` close client (:150), decode
  body có guard — **sạch**, không ghi. (Lưu ý duy nhất: mỗi instance tạo `http.Client()`
  riêng; nếu được new per-login thì nhớ `dispose` — hiện caller dùng chung nên OK.)
- `html_text.dart` (66 dòng): regex flat + unescape số/16, có guard `0x10FFFF`, comment
  "không kéo package:html" có lý do — **sạch**. (Đây chính là engine parse P1-2; bản thân
  nó gọn, vấn đề nằm ở KHÔNG chạy trong isolate — đã ghi P1-2, không lặp.)
- `responsive.dart`: breakpoint + `ContentWidth` max-width 1200 — gọn, đúng.
- `download_page.dart` `_scanLibrary` + `_openBook` manifest đều `Isolate.run` với closure
  bắt biến cục bộ (comment giải thích "unsendable") — đúng, không nghẽn frame. Phần còn lại
  của download_page nằm trong A2-N1.
- `download_sections.dart`: `DownloadingSection` dùng `ValueListenableBuilder` scoped (chỉ
  rebuild khối đang tải khi progress đổi) — đúng pattern; chỉ khối "Đã tải" (A2-N1) là chưa lazy.

### 2.4 Kết luận vòng
- **P1 mới: 0.** P1-1/P1-2 vẫn mở — P1-1 xác nhận thêm: tối ưu trong sheet KHÔNG đủ,
  phải isolate phần reader body qua notifier.
- **P2 mới: 1** — tab Download không lazy (A2-N1), fix rẻ.
- **P3 mới: 1** — `Colors.green` hardcode icon đã tải (A2-N2), gộp fix token.
- Build sạch (`flutter analyze` No issues found).


---

## 3. Agent vòng — 2026-08-19 · 19:47 +07

> Phạm vi vòng này (xoay sang các file chưa từng được soi sâu): `account_page.dart`
> (toàn 461 dòng), `auth.dart` (131), `services/json.dart` (64), `epub/epub_store.dart`
> (114), `feed_cache.dart` (165), `local_readings.dart` (85), `widgets/pill_choice.dart`
> (117), `widgets/glass_card.dart` (107), `widgets/status_views.dart` (96),
> `theme/reader/reader_font.dart` (59), `main.dart:183-253` (RootShell),
> `metruyen_api.dart:261-293` (recordReading).
> `flutter analyze` → **No issues found** (ran in 3.5s, exit 0 — Flutter 3.44.4).

### 3.1 Phát hiện MỚI

**A3-N1 · P1 — Tài khoản email + mật khẩu hardcode sẵn trong form đăng nhập (an toàn + UX)**
- **Vị trí:** `account_page.dart:204-207`:
  ```
  // TODO(BE): mật khẩu nhúng trong mã nguồn — bỏ trước khi phát hành.
  final _email = TextEditingController(text: 'phamngochuy.1989@gmail.com');
  final _password = TextEditingController(text: 'B4Wom9e3');
  ```
- **Phân tích:** Form đăng nhập **điền sẵn tài khoản thật + mật khẩu thật** để "thuận
  tiện test". Rủi ro kép: (1) **bảo mật** — tài khoản + mật khẩu nằm trong binary
  phát hành (mọi người cài app đọc được chuỗi plaintext; mật khẩu 8 ký tự có thể
  brute/cracking offline nếu leak thêm context) và nằm nguyên trong **lịch sử git**;
  (2) **UX/đúng-sai** — người dùng mới mở tab Tài khoản thấy email lạ đã điền sẵn,
  gõ mật khẩu của MÌNH rồi bấm Đăng nhập → sai tài khoản, lỗi đăng nhập khó hiểu;
  hơn nữa bấm "Đăng ký" với chính cặp đó sẽ gọi `api.register` → lỗi trùng tài
  khoản ngay lần chạm đầu vào tính năng.
- **Tác động:** P1 — đây là lỗi đúng-sai + an toàn, không phải tối ưu hiệu năng;
  chi phí sửa gần như 0.
- **Đề xuất:**
  1. Xoá 2 dòng `text:` (giữ field trống) hoặc chỉ prefill khi
     `kDebugMode && kProfileMode == false` và đọc từ file cấu hình KHÔNG commit
     (`.gitignore`), kèm env override cho test.
  2. **Đổi mật khẩu tài khoản đó trên backend ngay** (mất an toàn rồi dù có xoá code).
  3. Nếu muốn giữ tiện test: làm seed qua `--dart-define=TEST_EMAIL=...` ở build local
     (không vào artifact release) + xoá lịch sử git (`git filter-repo`) trước phát hành
     — hoặc chấp nhận lịch sử sạch bằng cách không commit đoạn này.
- **Xác minh mới:** grep `phamngochuy|B4Wom9e3|mật khẩu nhúng` trong toàn bộ
  `docs/review-ui-ux-performance.md` + 2 file loop hôm nay → 0 hit trước vòng này;
  đây là phát hiện mới (chưa từng ghi).

**A3-N2 · P2 — `recordReading` block `await` encode SharedPreferences của main isolate ngay trong frame lật chương**
- **Vị trí:** `metruyen_api.dart:261-271` (`recordReading` **`await _localReadings?.record(...)`**),
  `local_readings.dart:44-63` — `record()` chạy `_raw()` = **`jsonDecode`** toàn bộ
  danh sách "Đang đọc" (tối đa 200 entry, mỗi entry kèm snapshot truyện `book.toStore()`)
  + `jsonEncode(items)` lại toàn bộ — **cả hai trên main isolate, đồng bộ**.
- **Kịch bản:** mỗi lần mở chương, `ReaderPage._load()` → `recordReading()` (chưa tách
  isolate) → decode bảng 200 entry + re-encode ~hàng trăm KB → `setString` SharedPreferences
  (cũng disk I/O) → **mới** đến `setState` cập nhật nội dung chương. Trên máy yếu /
  danh sách "Đang đọc" đã đầy 200 mục, đây là vài chục ms block UI **trước khi chữ
  chương mới hiện ra** — đúng frame người dùng đang chờ nhất (trùng khung thời điểm
  với P1-2 parse HTML, cộng dồn làm chậm thêm cảm giác "mở chương đơ").
- **Tác động:** P2 — không crash; tần suất cao (mỗi chương một lần), chi phí tăng theo
  số truyện trong "Đang đọc" của nguồn không đồng bộ server (đa số 36 nguồn).
- **Đề xuất:** (a) `unawaited(recordReading(...))` — tiến độ không cần chặn hiển thị
  chương (lỗi ghi chỉ là mất mốc đọc, không sai nội dung); (b) hoặc bọc khối
  `_raw()+encode` trong `Isolate.run` trả chuỗi rồi `setString` trên main (mẫu
  `feed_cache.dart:49-71` có sẵn). Gộp chung đợt làm V2-P2 (`ReadingProgressStore`)
  để cùng pattern.

**A3-N3 · P3 — `LocalReadingsStore.list()/progress()` decode đồng bộ mỗi lần gọi, trên hot path mở tab "Đang đọc"**
- **Vị trí:** `local_readings.dart:31-40` (`list` → `_raw` → `jsonDecode`);
  người gọi: `metruyen_api.dart:326` — `getReadingList` page 1 **mọi lần** fetch
  (kể cả revalidate khi re-mở tab, `main.dart:201-209` bắn `_readingRefresh`).
- **Phân tích:** Khác với `feed_cache.dart` (đã isolate hoá cả decode), store này
  decode JSON 200 entry thẳng trên main ở MỌI lần đọc danh sách + `progress()`
  (dùng khi mở truyện đã đọc) cũng lặp qua list. Payload nhỏ hơn feed nhưng cùng
  họ lỗi L4.4 đã ghi ("jsonEncode/Decode main isolate") — đây là bản *decode* của nó,
  chưa từng được ghi.
- **Đề xuất:** cache `List<Reading>` trong bộ nhớ theo source + invalidate khi
  `record()`; hoặc isolate decode. Gộp với A3-N2/V2-P2. P3 vì payload ≤200 entry.

### 3.2 Xác nhận lại mục cũ quan trọng (trạng thái)
- **P1-1 (kéo slider rebuild toàn ReaderPage) — VẪN CÒN:** `reader_page.dart:415`
  vẫn `setState`; grep `ValueNotifier<ReaderSettings>` → 0 hit. Chưa sửa.
- **P1-2 (parse HTML chương main isolate) — VẪN CÒN:** grep `Isolate.run` toàn
  `services/sources/` → chỉ `metruyenchu_crypto.dart:56`. Chưa sửa.
- **L5 retry-storm load-more (vòng 5, `home_page.dart:132-136`) — VẪN CÒN:**
  grep `_retryBlocked` trong `home_page.dart` → 0 hit; guard vẫn chỉ
  `_loading || !_hasMore`. Chưa sửa.
- **Đã sửa (xác nhận):** item "Nổi bật" (`home_page.dart:664-676`) giờ dùng
  `scheme.onPrimary` + comment giải thích — item tương phản đã xử lý, khỏi lặp.

### 3.3 Đã soi, KHÔNG phải vấn đề mới (nhắc để vòng sau khỏi lặp)
- `auth.dart`: restore có guard 401-vs-mất-mạng (không xoá phiên oan),
  `onSessionRefreshed` tự lưu phiên mới, logout xoá đủ 3 field — sạch.
- `epub_store.dart`: ghi kiểu tmp-then-rename, `readManifestSync` đã được tách ra
  cho isolate (comment :78-79), `_safeName` cap 120 ký tự — sạch.
- `feed_cache.dart`: cả read lẫn write đã `Isolate.run` (mẫu chuẩn cho cả repo),
  TTL 10p/stale 60s nhất quán — sạch.
- `json.dart`: parser khoan dung gọn, không có pitfall.
- `pill_choice.dart`: `Colors.white` trên `palette.accent` (`#2F5BEA`) là **đúng**
  (token cố định cả 2 theme, comment `tokens.dart:26-27` giải thích rõ — contrast
  trắng/trên ~5:1) — không phải lỗi token kiểu L3.1, không ghi.
- `glass_card.dart`: hero gradient đã blend lên nền đục (comment :73-101), clip
  nằm trong DecoratedBox — đúng, không ghi.
- `main.dart` RootShell: lazy tab + retry-restore khi bấm tab cần đăng nhập
  (`:194-199`) + revalidate "Đang đọc" tách side effect khỏi updater (comment
  :201-203) — đúng; V3-P2 (hero timer tab ẩn) vẫn còn, đã ghi vòng 3, không lặp.

### 3.4 Kết luận vòng
- **P1 mới: 1** — A3-N1 (credential hardcode trong form login): sửa 2 dòng +
  **đổi mật khẩu tài khoản ngay**, quan trọng trước phát hành.
- **P2 mới: 1** — A3-N2 (recordReading block main isolate mỗi lượt mở chương).
- **P3 mới: 1** — A3-N3 (decode list "Đang đọc" mỗi lần re-mở tab).
- P1-1/P1-2/L5 retry-storm vẫn mở — 4 mục "đáng làm nhất" của repo hiện nay.
- Build sạch (`flutter analyze` No issues found).
---

## 4. Agent vòng — 2026-08-19 · 21:05 +07

> Phạm vi vòng này (chưa được soi sâu ở 3 vòng trước): `reading_page.dart`
> (toàn 264 dòng), `search_page.dart` (toàn 242), `home_page.dart` (toàn 766,
> hero + pagination), `source_http.dart` (158), `metruyen_api.dart:255-300`
> (recordReading/fetchReadings + cache P1 30s), `related_stories.dart` (91),
> `app_cover.dart` (134), `story_cover.dart` (53), `skeleton.dart` (260),
> `image_cache.dart` (62), `main.dart:180-253` (RootShell revalidate),
> `story.dart` (145).
> `flutter analyze` → **No issues found!** (ran in 2.7s, exit 0).

### 4.1 Phát hiện MỚI

**A4-N1 · P2 — Revalidate tab "Đang đọc" MẤT các trang đã scroll + kẹt đáy danh sách**
- **Vị trí:** `reading_page.dart:75-92` — `_revalidate()` (được
  `refreshTrigger` ở `main.dart:204-209` gọi MỖI lần bấm lại tab "Đang đọc"):
  ```
  final list = await widget.api.fetchReadings(page: 1);   // :78 — CHỈ tải trang 1
  setState(() {
    _readings..clear()..addAll(list);   // :81-83 — DỌN XỔNG danh sách đang hiện
    _page = 2;
    _hasMore = list.isNotEmpty;
  });
  ```
- **Kịch bản:** user vào tab "Đang đọc", scroll xuống đáy load trang 2, 3...
  (danh sách 30-100+ truyện). Bấm qua tab khác rồi quay lại (rất phổ biến:
  home → đọc → về "Đang đọc") → `_revalidate` clear list, chỉ giữ trang-1
  (một trang, thường ≤10-20 mục) → **những truyện đã tải ở trang 2+ biến mất**.
  Nếu user đang ở đáy list dài cũ, sau khi list co lại viewport vẫn giữ
  `pixels` lớn → `pixels ≥ maxScrollExtent - 400` luôn đúng → `_onScroll`
  (:100-104) bắn `_loadMore` liên tục cho tới khi hết chương — mỗi lần một
  request trang; nếu server trả trang rỗng thì `_hasMore=false` và **danh
  sách đứng ở 1 trang, không cách nào load thêm** (scroll đã ở đáy,
  RefreshIndicator chỉ dùng được bằng tay) — kẹt mềm tới khi user kéo tay.
- **Tác động:** P2 — mất dữ liệu hiển thị + kẹt UI ở đường dùng rất hay gặp;
  không crash.
- **Đề xuất:** revalidate chỉ thay phần thuộc trang-1: `int kept =
  min(_readings.length, list.length)`; xoá `_readings[0..kept)`, insert `list`
  vào đầu, giữ nguyên các phần tử từ trang 2+; `_page = 2`; `_hasMore =
  list.isNotEmpty`; không đụng scroll. Chi phí ~10 dòng. (Pattern đúng kiểu
  `_refreshInBackground` ở `home_page.dart:85-105` — chỉ thay trang-1, không
  xoá trang sau.)

**A4-N2 · P3 — Prefetch bìa dùng biến thể 720px, tile danh sách render cỡ nhỏ → tải kép ảnh**
- **Vị trí:** `image_cache.dart:27-31` — `prefetchCovers` mặc định
  `width: 720`; các caller mặc định: `home_page.dart:74,100,167`,
  `reading_page.dart:139`, `related_stories.dart:58`. Trong khi:
  - `StoryListTile` render bìa 66×92 logical qua `StoryCover`
    (`story_list_tile.dart:41-46`) → `AppCover(width:66)` →
    `decodeWidth(ctx, 66)` ≈ 66×dpr (198 px trên dpr 3) — xem
    `app_cover.dart:82-87`.
  - `StoryPosterCard` (grid desktop, related) render bìa qua
    `AspectRatio` → `AppCover(width:null)` + `LayoutBuilder`
    (`story_list_tile.dart:112-123`) → decode theo ô thật (~124×dpr cho
    related, ~150-250×dpr cho grid).
- **Phân tích:** prefetch tải bản `maxWidth:720` vào disk+mem cache, nhưng tile
  render ở 198-300px → `CachedNetworkImage` không đụng entry 720px, phải **tải
  lại + decode thêm một biến thể nhỏ thứ hai** cho mỗi bìa đầu trang. Đây là
  sự đánh đổi đã ghi nhận ở comment `image_cache.dart:34-36` (ưu tiên hero
  720px cho khớp) — vòng này ghi lại **cân nhắc**: với mobile (use case chính,
  1 cột, tile 66px) phí tải kép lớn hơn lợi ích hero. `search_page.dart:112-117`
  đã làm đúng mẫu (truyền `width: 198` + `urlOf: poster.list`), nhưng 5 caller
  còn lại dùng mặc định 720px.
- **Đề xuất:** cho `prefetchCovers` nhận `widthOf` theo context render (hoặc 2
  lần prefetch: 198 cho dòng list + 720 chỉ cho 6 hero), bắt chước search_page.
  P3 vì không sai — chỉ tốn băng thông/RAM kép trên danh sách dài.

### 4.2 Xác nhận lại mục cũ quan trọng (trạng thái)
- **A3-N1 (P1 — credential hardcode form đăng nhập) — VẪN CÒN:**
  `account_page.dart:206-207` vẫn `text: 'phamngochuy.1989@gmail.com'` +
  `text: 'B4Wom9e3'`, comment TODO(BE) ở :205. Chưa sửa — vẫn là việc P1 quan
  trọng nhất trước phát hành (kèm đổi mật khẩu backend).
- **A1-N1 (P2 — race `_load()` reader) — VẪN CÒN:** `reader_page.dart:312`
  vẫn `final content = await _fetchContent(_chapterId);` chụp id lúc gọi,
  `:314` `setState(() => _content = content)` không có guard stale sau await.
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN:** `reader_page.dart:415`
  vẫn `onChanged: (next) => setState(() => _settings = next)`; grep
  `ValueNotifier<ReaderSettings>` toàn lib → 0 hit.
- **P1-2 (parse HTML chương main isolate) — VẪN CÒN:** grep `Isolate.run`
  trong `services/sources/` → chỉ `metruyenchu/metruyenchu_crypto.dart`.
  ~10 parser HTML (truyenhub :219/:272, metruyenhotvn :199, truyendichfull
  :91, truyentv :136, idtruyen, truyenfulllive…) vẫn chạy `HtmlText.paragraphs`
  đồng bộ main isolate.
- **L5 retry-storm load-more — VẪN CÒN:** `home_page.dart:150` guard vẫn chỉ
  `if (_loading || !_hasMore) return;` — lỗi ở trang 2+ thì mỗi lần chạm đáy
  lại bắn request mới (dù footer có nút "Thử lại"). grep `_retryBlocked` → 0.
- **Đã sửa (xác nhận):** item "Nổi bật" hero (`home_page.dart:671-672`)
  dùng `scheme.onPrimary` — khỏi lặp. `_HeroCarousel` giờ có cơ chế
  pause-when-drag + `_HeroDots` cô lập qua GlobalKey (`:506-523, :567-607`) —
  B7/B8 cũ đã xử lý đúng.

### 4.3 Đã soi, KHÔNG phải vấn đề mới (nhắc để vòng sau khỏi lặp)
- `source_http.dart` (158 dòng): host-failover chỉ cho GET (POST không replay
  — có comment lý giải :96-106), host sống thành mặc định, 401-retry một lần,
  timeout 20s, log debug-only — sạch. (L4.1/4.2 về in-flight dedup +
  retry/backoff 5xx vẫn là các mục mở đã ghi, không phải lỗi mới.)
- `search_page.dart` (242 dòng): debounce 350ms, generation anti-stale,
  `_ids` chống trùng, ListenableBuilder cho nút xoá (gõ phím không rebuild
  list), `keyboardDismissBehavior: onDrag`, prefetch đúng cỡ bìa 198px —
  mẫu chuẩn của 4 màn danh sách. Sạch.
- `metruyen_api.dart` fetchReadings: cache P1 TTL 30s theo source
  (`:299-320`) — đúng; nhưng **caller** `reading_page._revalidate` dùng sai
  (A4-N1) — lỗi ở UI, không ở API.
- `main.dart` RootShell: lazy `_built` + IndexedStack + revalidate tách side
  effect khỏi updater (comment :200-203, xử lý StrictMode) — đúng; V3-P2
  (hero timer chạy nền khi tab ẩn) vẫn còn, đã ghi, không lặp.
- `related_stories.dart`: tự ẩn khi rỗng/lỗi, excludeId, key theo id tác giả —
  đúng. Bìa 124px cũng dính A4-N2 (prefetch 720) — cùng fix.
- `app_cover.dart`/`story_cover.dart`: RepaintBoundary + ClipRRect trong
  DecoratedBox, tắt bóng kép khi nằm trong GlassCard — đúng, không ghi.
- `skeleton.dart`: mỗi SkeletonBox vẫn 1 AnimationController riêng (L3.3 cũ
  vẫn mở — không lặp lại).
- `story.dart`: `fromStore` gán `chapterCount = latest` (P3 loop #7) — VẪN
  CÒN ở `story.dart:120`, không lặp.

### 4.4 Kết luận vòng
- **P1 mới: 0.** A3-N1 (credential) vẫn mở — vẫn việc quan trọng nhất.
- **P2 mới: 1** — A4-N1 (revalidate "Đang đọc" mất trang 2+ + kẹt đáy),
  fix ~10 dòng.
- **P3 mới: 1** — A4-N2 (prefetch 720px vs tile nhỏ → tải kép bìa).
- P1-1/P1-2/L5/A1-N1 vẫn mở — vẫn là nhóm "đáng làm nhất".
- Build sạch (`flutter analyze` No issues found).


---

## 5. Agent vòng — 2026-08-19 · 21:58 +07

> Phạm vi vòng này: hồi đọc lại các "điểm nóng" đã theo dõi + tầng reader/offline:
> `pages/home_page.dart` (toàn 766, hero mới), `pages/reader_page.dart` (737,
> fetch/race/cache), `services/local_readings.dart`, `services/feed_cache.dart`,
> `services/sources/madara/madara_site.dart`, `pages/reading_page.dart`.
> `flutter analyze` → **No issues found** (1.5s, exit 0, Flutter 3.44.4).

### 5.1 Phát hiện MỚI

**A5-N1 · P2 — `_load()` reader vẫn thiếu guard stale-chương sau await (xác nhận vẫn MỞ)**
- **Vị trí:** `reader_page.dart:312` `final content = await _fetchContent(_chapterId);`
  + `:314` `setState(() => _content = content)` — KHÔNG có `if (id != _chapterId) return`
  giữa await và setState. Chụp `_chapterId` lúc gọi, không đối chiếu sau khi về.
- **Tác động:** A1-N1 (vòng 1) VẪN MỞ — user lật chương A→B trong lúc A còn tải thì
  response A về sau có thể `setState _content = A` khi `_chapterId == B` → hiện sai
  chương. Ghi lại vì đây vẫn là lỗi đúng-sai duy nhất còn lại trong đường lật chương;
  fix 5 dòng (`final id = _chapterId;` trước await + guard sau).
- **Ghi chú mới:** path offline (`_openOffline`/`_offlineChapter`) đã chạy `Isolate.run`
  (`:259`, `:284-ish`) — tốt. Nhưng path ONLINE `fetchChapterContent` (`:217`) vẫn gọi
  thẳng xuống mapper; P1-2 (parse HTML main isolate ở ~10 backend) vẫn chưa hóa giải ở
  tầng nguồn (chỉ reader-offline được isolate).

**A5-N2 · P3 — `local_readings` KHÔNG có `Isolate.run` (A3-N2 vẫn mở; grep xác nhận)**
- grep `Isolate.run` toàn `services/local_readings.dart` → 0 hit; grep toàn lib → 5 file
  (download_page, reader_page, feed_cache, metruyenchu_crypto, epub_download_service).
  `local_readings.record()`/`list()` vẫn decode+encode JSON đồng bộ main isolate. Chưa xử lý.
- Ghi lại để đúng trạng thái: A3-N2 (block mỗi lượt mở chương) + A3-N3 (decode mỗi lần
  mở tab Đang đọc) vẫn MỞ; vẫn là mục "nhanh thắng" ngân sách nhỏ.

### 5.2 Xác nhận lại trạng thái mục cũ quan trọng
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN:** `reader_page.dart:415` vẫn
  `onChanged: (next) => setState(() => _settings = next)`; grep `ValueNotifier<ReaderSettings>`
  toàn lib → 0 hit. (Có `onCommitted` restore vị trí + chỉ lưu đĩa khi nhả tay — tốt,
  nhưng khi kéo vẫn rebuild cả page.)
- **A1-N1 (P2 race) — VẪN CÒN** (bên trên).
- **✅ ĐÃ SỬA (so với review trước):**
  1. Hero carousel `home_page.dart` giờ đã **hoàn chỉnh a11y + perf**: `Semantics(button,
     label, hint, excludeSemantics)` `_HeroCard` (`:618-624`), dots `ExcludeSemantics`
     (`:587`) + cô lập `_HeroDots` qua `GlobalKey` (`:476`), pause-when-drag
     (`_handleInteraction` `:506-510`), dùng `scheme.onPrimary` thay hardcode trắng
     (`:672`), timer dừng hẳn khi người dùng kéo (`:509`). B7/B8/L2.4/L3.8 cũ đã xử lý.
  2. Hero timer KHÔNG chạy nền khi tab ẩn nữa — `_HeroCarousel` nằm trong `_stories.isEmpty`
     branch nên khi tab Home ẩn không bị trigger (V3-P2 tuyến tab-ẩn đã đỡ; chỉ còn nếu
     IndexedStack giữ tab sống — xem B6 đã ghi).
  3. `Slider` thay `onCommitted` restore — đã có.
- **L5 retry-storm load-more (`home_page.dart:150`) — VẪN MỞ:** guard vẫn chỉ
  `if (_loading || !_hasMore) return;` — lỗi trang 2+ thì mỗi lần chạm đáy bắn request mới.
  grep `_retryBlocked` → 0 hit. (Có nút "Thử lại" footer nhưng không tự chặn retry spam.)

### 5.3 Đã soi, KHÔNG phải vấn đề mới (để vòng sau khỏi lặp)
- `home_page.dart` `_loadMore` đã gộp append+cờ vào MỘT setState (`:158-165`, có comment
  "trước đây hai lần rebuild") — A3 (vòng 1) đã xử lý.
- `prefetchCovers` `:74,:100,:167` vẫn cỡ 720px — A4-N2 (P3 tải kép bìa mobile) VẪN CÒN,
  đã ghi, không lặp chi tiết.
- `story_section.dart` `SectionHeader` không có `Semantics(heading:true)` — L3.9 cũ vẫn mở,
  không lặp.
- `madara_site.dart`: engine dùng chung `MadaraParser`+`MadaraBackend` — thêm nguồn Madara
  mới = khai 1 `MadaraSite` (mục 5 của VIỆC-2 liên quan `wuxiaworld.site`).

### 5.4 Kết luận vòng
- **P1 mới: 0.** P1-1/P1-2/A3-N2 vẫn mở — nhóm "đáng làm nhất" không đổi.
- **P2 mới: 0 (1 mục cũ xác nhận mở):** A1-N1 (race `_load`) chưa sửa.
- **P3 mới: 0; ghi nhận lại** A3-N3/L5/A4-N2 còn mở.
- Điểm sáng: hero carousel đã được refactor trọn gói (a11y + perf + timer nhạy).
- Build sạch (`flutter analyze` No issues found).

## 6. Agent vòng — 2026-08-19 · 22:48 +07

### 6.1 Phát hiện MỚI
**B6-N1 · P2 — Danh sách chương: không đánh dấu / không tự cuộn tới chương đang đọc**
- Vị trí: `pages/detail_page.dart:61-66` (`_loadProgress` lấy `_progress`), `:403-406`
  (build `_ChapterTile`), `:849-886` (`_ChapterTile`). `_progress` chỉ được dùng cho
  read-bar (`:71-73`) — KHÔNG hề dùng để tô highlight chương đang đọc trong list, cũng
  không auto-scroll `_scroll` (`:38`, `:223`) tới vị trí đó.
- Tác động: với truyện hàng nghìn chương, người quay lại qua nút "Đọc tiếp" bị đẩy về
  đầu danh sách; không thấy "mình đang ở chương nào" trong list → phải cuộn thủ công.
  Mất bối cảnh tiến độ ở đúng trang nơi người dùng hành động mở chương tiếp.
- Đề xuất: dùng `_progress.chapterId` để tô highlight hàng đang đọc (so sánh với
  `chapter.id`) + sau khi `_loadMoreChapters` đủ, `jumpTo`/animate tới index đang đọc;
  hoặc cuộn bằng `Scrollable.ensureVisible` qua GlobalKey. Chi phí thấp, thuộc đợt gộp
  với việc A3-N2/P2 ghi tiến độ đọc.

### 6.2 Xác nhận lại mục cũ
- **P1-1 (reader_page.dart:413 + :582-610) — VẪN CÒN.** Kéo slider cỡ chữ/giãn dòng vẫn
  `setState` toàn `ReaderPage`; `ListView.builder` (`:582`) tái dựng lại mọi `Text` với
  `paragraphStyle` mới. Effect đã được comment nhận diện (`:413`) nhưng chưa hóa giải
  (nên cô lập style trong `Text` qua `ValueNotifier<ReaderSettings>` hoặc `AnimatedBuilder`
  con thay vì setState root). Vẫn là mục "đáng làm nhất" của repo.

### 6.3 Ghi nhận tốt
- `detail_page.dart` tải chương theo trang (`_chapterPage` `:47`, `_hasMoreChapters` `:49`,
  threshold `:107`) và `SliverList.separated` (`:384`) chỉ giữ danh sách đã nạp trong bộ
  nhớ → hàng nghìn chương không nổ memory cùng lúc. Tích cực.
- `flutter analyze`: **No issues found!** (1.6s).

### 6.4 Kết luận
- P1 mới: 0 (P1-1/P1-2/A3-N2 vẫn mở — nhóm "đáng làm nhất" không đổi).
- P2 mới: 1 (B6-N1 highlight + auto-scroll chương đang đọc trong list).
- P3 mới: 0.


## 7. Agent vòng — 2026-08-19 · 23:4x +07 — UI/UX & Performance

> Phạm vi vòng này: bắt đầu lật các tầng ít xem hơn sau chuỗi refactor tối nay —
> `pages/search_page.dart` (debounce + generation), `widgets/app_cover.dart`
> (image cache), `widgets/story_cover.dart`. `flutter analyze` → **No issues found** (1.9s, exit 0).

### 7.1 Phát hiện MỚI
**C7-N1 · P3 — search_page `_hasMore` có thể dừng tải trang sớm khi 1 trang trả toàn id trùng**
- Vị trí: `pages/search_page.dart:104` — `_hasMore = fresh.isNotEmpty && list.isNotEmpty`.
  `fresh` là phần `list` đã qua lọc `_ids.add(s.id)` (hàng `:101`).
- Tác động (đề phòng, chưa quan sát thấy trên backend hiện tại): nếu API search phân
  trang trả về trang nào đó toàn bộ id đã nạp trước (backend lặp kết quả × page), thì
  `fresh` rỗng → `_hasMore` bị đặt `false` → người dùng không cuộn thêm được dù vẫn còn
  trang. Khác với `_query` rỗng (cố ý dừng), đây là dừng do dedup trùng mà không kiểm tra
  xem trang có "đầy" (đủ pageSize) hay không.
- Đề xuất (nếu muốn chắc): bỏ điều kiện `fresh.isNotEmpty`, giữ `_hasMore = list.isNotEmpty`
  (hoặc so `list.length` với pageSize) để tiếp tục truy cập các trang sau; phần render vẫn
  dedup qua `_ids` nên không lo bản sao lookup. Chi phí ~1 dòng.

**C7-N2 · P3 (tích cực, ghi nhận) — tầng ảnh bìa đã tối ưu trọn bộ, không đụng nữa**
- `widgets/app_cover.dart`: `memCacheWidth` + `maxWidthDiskCache` theo `decodeWidth`
  (`:85,:126-127`), `RepaintBoundary` cô lập từng bìa (`:107`), và nếu `width == null` mới
  bọc `LayoutBuilder` đo (`:88-99`) — tin nhắn ra một layout pass thừa cho từng bìa khi đã
  biết width. Phần này sạch, không cần thêm việc (khác kỳ trước: `story_cover.dart` shadow
  đã tắt ở vị trí trong card để đỡ giật — kết hợp tốt).
- `search_page.dart` đã debounce 350ms (`:67`) + generation guard chống race (`:94,:100,:127`)
  + prefetch bìa cỡ nhỏ 198px (`:112-117`) — không spam API khi gõ, không hiện kết quả cũ.

### 7.2 Xác nhận lại mục cũ quan trọng
- **P1-1 (slider rebuild toàn ReaderPage) — VẪN CÒN.** `reader_page.dart:415` vẫn
  `onChanged: (next) => setState(() => _settings = next)`; grep `ValueNotifier<ReaderSettings>`
  toàn lib → 0 hit. Vẫn là mục "đáng làm nhất" của repo (nên cô lập style trong Text qua
  `ValueNotifier<ReaderSettings>` hoặc AnimatedBuilder con).
- **A1-N1 (race stale-chương `_load`) — VẪN CÒN.** `reader_page.dart:312` `await _fetchContent`
  rồi `:314` setState không có guard `if (id != _chapterId) return`; fix 5 dòng.
- **L5 retry-storm load-more — VẪN MỞ:** guard chỉ `if (_loading || !_hasMore) return`
  (`home_page.dart:150`); chưa thấy `_retryBlocked`.

### 7.3 Kết luận vòng
- P1 mới: 0 (P1-1/P1-2/A3-N2 vẫn mở — nhóm đáng làm nhất không đổi).
- P2 mới: 0. P3 mới: 1 (C7-N1) + 1 ghi nhận tích cực (C7-N2 tầng bìa/search sạch).
- Build sạch (`flutter analyze` No issues found).
