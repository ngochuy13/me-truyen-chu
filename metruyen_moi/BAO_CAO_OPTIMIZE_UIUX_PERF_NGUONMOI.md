# Báo cáo nghiên cứu — Tối ưu UI/UX/Performance & Nguồn truyện mới

**App:** Mê Truyện Chữ (Flutter, đa nguồn ~39 nguồn truyện chữ Việt)
**Ngày:** 2026-08-20 · **Phạm vi:** nghiên cứu + khuyến nghị (không sửa code)

---

## 1. Tóm tắt điều hành

App đã được xây rất kỷ luật và đạt chuẩn "senior": `flutter analyze` → **No issues found (2.7s)**;
có **74 file test**; kiến trúc tách lớp sạch (`pages`/`services`/`sources`/`theme`/`utils`). Những
điểm "khó" nhất trong app đọc truyện đều đã giải quyết tốt:
- Cache bìa theo **cỡ decode** (`decodeWidth` + `prefetchCovers`) — tiết kiệm RAM + bớt giật khi cuộn.
- Trang chủ **stale-while-revalidate** qua `FeedCache` — mở app là hiện data cũ ngay, không chờ mạng.
- Trình đọc: `ListView.builder` (virtualize), cache chương **LRU**, `ReaderScrollKeeper` khôi phục
  chỗ đọc kể cả khi đổi cỡ chữ/font (khớp theo *layout signature*), skeleton thay spinner.
- Tìm kiếm: **debounce 350ms + thế hệ (generation)** để bỏ kết quả cũ, không ghi đè state.
- Nguồn hoá: `SourceRegistry` + `NovelSource` + `SourceCapabilities` — thêm nguồn = 1 dòng mới.

Vì vậy đây **không phải báo cáo "đập đi xây lại"**. Các khuyến nghị dưới đây là **gia tăng**,
xếp theo mức ảnh hưởng. Bạn cân nhắc theo nhóm P0/P1/P2 ở mục 8.

---

## 2. Sức khoẻ code (đã kiểm chứng)

- `flutter analyze` → 0 lỗi, 0 warning.
- 74 file test trong `test/` (mapped theo cấu trúc `services/`, `sources/`, `theme/`, `pages/`).
- Không dùng state-management lib; dùng `setState` + `ChangeNotifier` (`AuthController`) thuần —
  **phù hợp** với quy mô app, không bắt buộc thêm Bloc/Riverpod.
- README **lỗi thời**: `README.md` chỉ mô tả nguồn `metruyencv` + bearer token tay; kiến trúc
  đa nguồn hiện tại chưa được ghi. → **nên cập nhật README** (P2).
- `docs/style-guide-grid-app.md` được `theme/tokens.dart` nhắc tới nhưng **không còn trong repo**
  → nguồn "sự thật" về token hiện nằm ở chính `tokens.dart`, nên gỡ tham chiếu hoặc bổ sung doc (P2).

---

## 3. Điểm mạnh cần giữ nguyên (đừng phá khi tối ưu)

- `image_cache.dart`: decode đúng cỡ hiển thị × DPR, cap 720px, prefetch đúng biến thể (cover/list).
- `FeedCache` + `_refreshInBackground`: giữ danh sách cũ khi tải nền, không nháy skeleton.
- Reader `_intervalPageCache` LRU 12 chương; `_nav` từ select-list để prev/next chuẩn.
- `ReaderScrollKeeper`: lưu theo `layoutSignature` (font|size|lineHeight|width) → đổi font không
  mất chỗ đọc; save throttled 500ms; `ratio` chỉ báo khi đổi ≥0.005.
- Search debounce + generation; Reading page `_revalidate` giữ vị trí cuộn.
- Token hệ thống có ý thức WCAG (accent-on-surface tách khỏi accent-fill; surface dark theme).
- Font **nhúng cục bộ** (NotoSerif/Lora/Merriweather/BeVietnamPro/Inter/Nunito) → đọc offline,
  không chờ `google_fonts` runtime. (Đáng khen — đúng hướng performance.)
- `_ReaderSkeleton`/`skeleton.dart` định hướng skeleton thay spinner — UX tốt.

---

## 4. Đánh giá UI/UX theo màn hình

### 4.1 Trang chủ (`lib/pages/home_page.dart`)
Điểm tốt: hero + filter (loại/trạng thái/sort), infinite scroll, skeleton, cache render tức thì.
- **[High] Filter chưa có hiển thị "đang tải/xoá" rõ ràng khi đổi filter**: đổi thể loại/sort
  trong `_filterChanged` (xuống dòng ~200) → `_loadFirstPage` xoá list + `_loading=true`. Cân nhắc
  thêm một chip "đang lọc theo X" + Ctrl/Cmd để không làm rối khi lọc nhanh.
- **[Med] Hero+categories cuộn chung với list**: khi cuộn xuống, hero chiếm diện tích. Đề xuất
  `SliverAppBar`/collapse để hero thu gọn khi cuộn (desktop & mobile) — tăng mật độ thông tin.
- **[Low] Không có "pull-to-refresh" trên mobile**: hiện refresh chỉ ở tab/`_refreshInBackground`.
  Thêm `RefreshIndicator` để người dùng ép làm mới thủ công (giữ skeleton nhẹ).
- **[Low] Empty state của filter**: khi filter không có kết quả, kiểm tra `status_views` có bản
  thân thiện (Ảnh minh hoạ + nút "Xoá bộ lọc") — đảm bảo có CTA xoá thay vì văn bản trống.

### 4.2 Trang chi tiết (`lib/pages/detail_page.dart`)
- **[Med] CTA "Đọc tiếp/Đọc từ đầu" không sticky**: người dùng cuộn xuống danh sách chương rồi
  muốn quay lại đọc phải cuộn lên. Đề xuất một **sticky bottom bar** (hoặc FloatingActionButton
  "Đọc tiếp") — tăng tập trung vào hành động chính.
- **[Med] Thiếu "liên quan/truyện cùng tác giả" ở cuối trang** (widget `related_stories.dart`
  có nhưng kiểm tra có hiện receiver ở mọi nguồn không; nguồn không trả related thì nên ẩn hẳn
  để tránh khoảng trống).
- **[Low] Số liệu/category có thể không nhất quán giữa người gốc**: `fillGapsFrom` xử lý tốt; giữ
  nguyên. Chỉ lưu ý hiển thị giới thiệu "mở rộng/thu gọn" — đã có trong code.

### 4.3 Trình đọc (`lib/pages/reader_page.dart` + `reader/`)
Xem thêm phần 5.3. UX:
- **[Med] Nhận diện tương tác màn hình**: chương dài, chỉ có nav bar dưới. Đề xuất tap-zone
  (giữa = toggle UI, mép trái/phải = prev/next chương) tương tự app đọc truyện phổ biến. Hiện
  keyboard nav đã có cho desktop; mobile chưa có tap-zone.
- **[Low] Hiển thị tiến độ đọc**: `ratio` đã có (số % cạnh header). Có thể thêm thanh progress
  mảnh dưới topbar để trực quan.
- **[Low] Điểm dừng chương giữa màn**: phần lớn app truyện thêm dòng "— Hết chương X —" + nút
  "Chương sau" ở cuối nội dung thay vì phải cuộn hết rồi bấm nav dưới. Thêm một CTA cuối bài.

### 4.4 Tìm kiếm (`lib/pages/search_page.dart`)
- Tốt: debounce, generation, skeleton, prefetch bìa nhỏ.
- **[Low] Thiếu lịch sử tìm kiếm & "đang tìm hot"**: lưu history vào `Prefs`, hiển thị chips
  truyện hot khi `_query` rỗng — tăng khả năng khám phá, giảm khoảng trống đầu màn.
- **[Low] Không có "tìm kiếm bỏ theo category/trạng thái"**: search dùng từ khoá đơn. Có thể thêm
  filter nhỏ đi kèm (P2).

### 4.5 Trang chọn nguồn (`lib/pages/source_page.dart`)
- **[Med] Chỉ hiện label + radio, thiếu thông tin về nội dung/nguồn gốc**: đã có `description` và
  `host` trong `NovelSource` nhưng `_SourceTile` chỉ render `label`. Hiển thị `host` + `description`
  (1 dòng) giúp người dùng chọn đúng nguồn có nội dung họ muốn (ngôn tình/wuxia/đam mỹ...).
- **[Low] Thiếu badge "đồng bộ tiến độ" / "đăng nhập Google"**: filter theo `capabilities`
  (`readingSync`, `register`) → thêm badge nhỏ, đúng tinh thần capability-driven UI app đã có.
- **[Low] Không có tìm kiếm nguồn khi danh sách dài** (~39 mục): thêm ô filter theo tên (P2).

### 4.6 Tài khoản / Đang đọc (`account_page.dart`, `reading_page.dart`)
- **[Med] Timestamp/status rời rạc**: `_revalidate` giữ list cũ tốt. Kiểm tra có thông báo rõ
  "chưa đăng nhập -> chỉ lịch sử cục bộ" không (code có nhánh local). Đảm bảo Empty state có CTA
  đăng nhập.
- **[Low] Responsive 2 cột trên desktop** cho "Đang đọc" tương tự home (khi rộng ≥720). Hiện
  `StoryListTile` đơn cột.

### 4.7 Toàn cục / Theme
- Tốt: token hoá đầy đủ, dark/light song hành, radius system (8/12/6), `ContentWidth` canh giữa.
- **[Med] Không có animation chuyển trang tuỳ biến**: mặc định Material. Với triết lý "calm/Glass",
  thêm transition nhẹ (fade+slide 200–250ms) cho `MaterialPageRoute` giúp cảm giác mượt mà, nhất
  là reader ↔ detail.
- **[Low] Accessibility/semantics**: code rất quan tâm contrast; bổ sung `Semantics(label:)` cho
  các icon-only control (nav bar reader, nút xoá search) để screen-reader gọi đúng tên.
- **[Low] Haptic feedback** cho hành động chính (đổi chương, hoàn tất cài đặt font) trên mobile.

---

## 5. Đánh giá Performance

### 5.1 Ảnh
- Đã tốt: decode theo cỡ, cap, prefetch đúng biến thể, disk cache `cached_network_image`.
- **[Med] Đổi nguồn xoá toàn bộ memory cache (`PaintingBinding.imageCache.clear()`)** — chấp nhận
  được, nhưng nếu đổi nguồn liên tục sẽ thấy ảnh reload. Giữ nguyên vì đúng; chỉ lưu ý.
- **[Low] Không retry khi ảnh lỗi**: `cached_network_image` nếu URL chết thì placeholder mãi. Cân
  nhắc fallback `StoryCover` (đã có `_error` state ư? kiểm tra widget) hiện khung bìa đẹp thay vì
  ô trắng.

### 5.2 Mạng / API
- Tốt: `MeTruyenApi` facade + `_detailCache`/`_chapterListCache`/`_relatedCache` theo nguồn, TTL ngắn.
- **[Med] Không giới hạn song song & không timeout cấu hình cho từng nguồn**: `source_http.dart`
  — kiểm tra có set timeout không; nguồn chậm (truyenfull clone / wp) có thể treo UI feel.
- **[Low] Không dựng sẵn offline chapter cache (ngoài EPUB)**: đọc lại chương cũ vẫn gọi mạng mỗi
  lần (trừ EPUB). Nếu muốn đọc nhanh trên mạng kém, thêm cache cục bộ nội dung chương gần nhất
  (P2 — cần cân nhắc dung lượng).

### 5.3 Trình đọc
- Exceptionally tốt: `ListView.builder`, LRU 12 chương, scroll keeper, layout signature, skeleton.
- **[Med] Một `Text` widget/paragraph + `ListView.builder` cho chương rất dài**: với chương có hàng
  trăm đoạn vẫn OK (virtualize), nhưng **nếu nội dung là 1 khối dài** thì lợi ích virtualize mất.
  Kiểm tra parser có tách paragraph không; nếu có đoạn khổng lồ, ngắt theo độ dài để `SelectableText`
  / đoạn render hiệu quả hơn.
- **[Low] Không dùng `SelectableText` mặc định**: đọc truyện thường cần copy. Nếu muốn copy, thử
  bật selectable (đổi `Text` → `SelectableText`) — cân nhắc chi phí selection so với mượt cuộn.

### 5.4 Khởi động & State
- `main.dart` đã chủ động không `await Prefs.load()` trước frame đầu → splash ngay. Tốt.
- **[Low] `_epoch` remount toàn app khi đổi nguồn**: đúng & cần thiết; nhưng remount cả `RootShell`
  có thể tạo chớp. Đã có snackbar ổn định qua GlobalKey — giữ nguyên.
- **[Low] Không có isolate cho thao tác nặng ngoài EPUB scan**: git log cho thấy đã đưa EPUB scan
  sang isolate. Nếu thêm chức năng "import nhiều epub" thì giữ isolate.

### 5.5 Bộ nhớ
- Đã quản lý tốt: dispose controller/listener, ImageCache clear khi đổi nguồn, LRU cache chương.
- No diagnostic thêm cần thiết.

---

## 6. Nguồn truyện hiện có (39 nguồn trong `SourceRegistry.all`)

| Nguồn (id) | Domain | Ghi chú loại (suy từ code) |
|---|---|---|
| metruyenchu (fallback) | metruyenchu.com | nguồn gốc, đầy đủ capability (đồng bộ tiến độ) |
| metruyencv | metruyencv.com | API chính (crypto), đầy đủ |
| truyenfull | truyenfull.com | clone truyenfull (WP-* ) |
| truyenhoan | truyenhoan.com | clone truyenfull family |
| truyenfullz | truyenfullz.com | HTML tĩnh convert/dịch |
| truenfull.live | truyenfull.live | clone truyenfull family |
| truyenfullmoi | truyenfullmoi.net | clone family |
| truyenfullwin+(git) | truyenfull.win | clone family (đã thêm gần đây) |
| truyendichfull | truyendichfull | dịch full |
| hangtruyenchu | hangtruyenchu.com | — |
| truyendoc | truyendoc.vn | — |
| truyendocviet | truyendocviet.shop | — |
| truyendocmoi | truyendocmoi.com | WordPress sottheme, chương đầy đủ |
| doctruyenvn | doctruyenvn.com | Laravel SSR |
| truyentv | tvtruyen.vip | — |
| truyenchutop | truyenchu.top | vdtnovel WP SSR + AJAX chương |
| truyenhub | truyenhub.net | — |
| truyenhaynhat | truyenhaynhat.com | — |
| truyenngontinhhay | truyenngontinhhay.net | ngôn tình |
| sogi: tieuthuyet | tieuthuyet.vn | tiểu thuyết |
| mtruyen | mtruyen.net | — |
| etruyen | etruyen.online | — |
| truyenhot | truyenhot.net | — |
| truyenchufun | truyenchu.fun | — |
| truyenmoiaz | truyenmoiaz.com | — |
| truyenchuvip | truyenchuvip.com | — |
| rungtruyen | rungtruyen.com | WordPress SSR |
| truyenkimdung | truyenkimdung.net | thư viện võ hiệp |
| metruyen | metruyen.org | WordPress (init-manga) |
| metruyenhotvn | metruyenhotvn.com | — |
| truyenyy | truyenyy.mobi | — |
| idtruyen | idtruyen.com | — |
| ztruyen | ztruyen.vn | — |
| sautruyen | sautruyen.com | — |
| yeutruyen | yeutruyen.me | — |
| truyenmoi | truyenmoi.app | — |
| madara (truyendichfree) | truyendichfree.com | WordPress Madara |
| madara (truyenchu.net) | truyenchu.net | WordPress Madara |

> Lưu ý: bảng trên phần "tên" rút từ id/label trong code; chỉ `baseUrl` là chắc chắn. Một số domain
> có thể đổi/chết theo thời gian — cần **verify sống/chết** trước khi giữ làm nguồn mặc định.

---

## 7. Nguồn truyện mới đề xuất

### 7.1 Khuyến nghị chiến lược (quan trọng nhất)
Không nên "thêm 1 nguồn = 1 file parse". Cách đúng đang có sẵn trong repo: **mỗi **theme/khung**
HTML phủ được **nhiều domain** — như `madara_backend.dart` (WP Madara) đang phủ 2 nguồn, hoặc
nhóm clone truyenfull phủ nhiều domain. Nên:
1. **Ưu tiên mở rộng backend kiểu "family"** thay vì viết mới từng cái.
2. Với mỗi nguồn mới, khai **1 dòng** trong `SourceRegistry.all` — UI/tự động cho hết.

### 7.2 Nhóm nguồn đáng thêm (xếp ưu tiên)
**Prio cao — family clone truyenfull (rất nhiều domain có cùng giao diện):**
- `truyenfull.vn` / `truyenfull.vip` / `truyenfull.info` — nếu vẫn còn, thường là clone truyenfull
  nên **tái sử dụng parser clone-family** đã có (mức khó: Dễ).
- cần **verify sống** sớm; nếu domain gốc chết thì nguồn clone mới sẽ thay thế rẻ.

**Prio cao — WordPress/Madara (1 backend phủ nhiều domain):**
- `dtruyen.com`, `truyenvi.net`, `doctruyen3q.com`, `truyenfull.vip` (nếu là WP Madara), `thuvienpdf`
  — nhiều site truyện chữ Việt chạy WP/Madara. Peak: kiểm tra `madara`/WP `init-manga` parser,
  thử với domain đang sống (khó: Dễ→TB).

**Prio trung bình — nguồn ngách/nội dung đặc thù:**
- Thư viện **võ hiệp/kim dung**: `truyenvh.com`, `vietkiem.com` — bổ sung cho `truyenkimdung`.
- **Ngôn tình/đam mỹ**: `truyenngontinhclub`, `wattpad`-kiểu VN ít có; ưu tiên các WP ngôn tình
  nhiều.
- **Tiểu thuyết/light novel / Trung**: `tieuthuyet.vn` đã có; thêm `lnfull`, `truyenfullbox`.

**Prio thấp / thử nghiệm:**
- Nguồn **RSS/API** (nếu có) tránh parse HTML — bền hơn nhưng ít site cung cấp.
- Các domain "mới nổi" — nên thêm hàng loạt qua cơ chế family + kiểm tra ổn định định kỳ.

### 7.3 Checklist khi thêm nguồn mới (quy trình gợi ý)
1. Xác định **theme/khung** (WP init-manga / Madara / vdtnovel / Laravel / HTML tĩnh / clone truyenfull).
2. Nếu khung đã có backend → chỉ thêm domain + `NovelSource` mới (1 dòng registry).
3. Nếu khung mới → viết `_site.dart` + `_backend.dart` + `_mapper.dart` + `_parser.dart` theo mẫu có sẵn.
4. Khai đúng `SourceCapabilities` (`sorts/register/ranking/statusFilter/categoryFilter/readingSync`)
   để UI tự ẩn/hiện — **không cần sửa UI**.
5. `flutter analyze` + test; kiểm tra nguồn sống (fetch thử trang list + chương).

### 7.4 Rủi ro / yếu tố cần lưu ý
- **Pháp lý & robots.txt**: nhiều site cấm scrape. Giữ tốc độ gọi vừa phải, kèm `user-agent`
  xác thực (repo đã set UA — tốt).
- **Domain chết thay đổi nhanh**: nguồn clone rẩt vô thường → nên có cơ chế **health-check nguồn**
  (đánh dấu nguồn lỗi trong UI) thay vì chỉ fallback âm thầm (P2, phần performance/UX).
- **Ổn định tiến độ**: chọn nguồn `readingSync:false` thì tiến độ lưu cục bộ — dễ mất khi thay
  máy. Nên ưu tiên nguồn có đồng bộ (metruyenchu/metruyencv) làm mặc định.

---

## 8. Lộ trình đề xuất (ưu tiên theo P0/P1/P2)

**P0 — ảnh hưởng trải nghiệm ngay, công sức nhỏ:**
- Sticky CTA "Đọc tiếp" ở trang chi tiết (`detail_page`).
- Hiển thị `host` + `description` trong `_SourceTile` (`source_page`).
- Empty/refresh state cho filter home + CTA xoá lọc.
- Tap-zone prev/next ở trình đọc (mobile).

**P1 — tăng hiệu quả & độ bền:**
- Health-check / báo nguồn lỗi trong UI (thay fallback âm thầm).
- Timeout + giới hạn ngữ cảnh cho `source_http` từng nguồn.
- Search history + chips hot (giảm khoảng trống, tăng khám phá).
- SliverAppBar thu gọn hero trên home.
- Custom page transition nhẹ (calm/glass).

**P2 — nền tảng lâu dài:**
- Cập nhật README; gỡ/bổ sung doc style-guide.
- Offline chapter cache opt-in (ngoài EPUB).
- `SelectableText` cho chương (user muốn copy).
- Thêm nguồn mới theo 7.2 (ưu tiên family clone + WP/Madara).
- Haptic feedback + semantics cho control icon-only.

---

## 9. Đề xuất hành động tiếp theo

Nếu bạn muốn tôi **thực hiện** (không chỉ khuyến nghị), tôi có thể bắt đầu từ nhóm P0 (nhỏ, rõ
ràng, an toàn, có test) rồi tới P1. Trước khi sửa từng symbol tôi sẽ chạy `impact` (theo quy tắc
GitNexus) và `flutter analyze`/test để đảm bảo **0 lỗi**. Bạn chốt ưu tiên nào trước thì tôi làm.

> Ghi chú: mục 7.2 liệt kê domain gợi ý **chưa được verify sống/chết** (môi trường hiện không có
> mạng). Trước khi thêm nguồn mới hãy fetch thử để xác nhận khung + kết nối.

---
## 10. Trạng thái thực thi đêm nay (2026-08-20 17:23 +07)

> Cập nhật sau khi đã **bootstrap hệ thống night-loop** vào macOS launchd — để máy tự chạy
> nghiên cứu/regression xuyên đêm cho tới sáng bạn vào kiểm tra.

### 10.1 Night-loop đã HOẠT ĐỘNG (trước đó chưa load)
- 2 job đã **bootstrap** vào `launchctl` (gui domain), đều `state = active`, `last exit code = 0`:
  - `com.metruyen.nightloop` → `scripts/night_loop.sh`, chạy mỗi **45 phút** (flutter analyze + probe nguồn + ghi nguồn blocked).
  - `com.metruyen.research` → `scripts/night_research.sh`, chạy mỗi **90 phút** (rota UI/UX claude review + fingerprint nguồn mới).
- Đã **kickstart thử 1 chu kỳ** `night_loop.sh` → thành công: `flutter analyze` = **0 lỗi / 0 warning**, cả 11 nguồn probe đều **HTTP 200**. Log tại `docs/research-loop-log-2026-08-20.md`.
- ⚠️ Lưu ý: launchd `StartInterval` chỉ chạy khi **máy thức & có phiên đăng nhập**. Để chạy chắc xuyên đêm, giữ máy cắm sạc + không sleep, hoặc dùng `caffeinate`.

### 10.2 Sửa nguồn lỗi (đã verify bằng curl live, chưa commit)
- **MeTruyenCV** (`lib/services/sources/metruyencv/metruyencv_backend.dart`): xếp `https://ios.lonoapp.net/api` lên **đầu** `_kBaseUrls`. Lý do: `worker`/`backend.metruyencv.com` trả **301 tự-redirect** (host chết) — `SourceHttp` chỉ nhảy host khi **lỗi kết nối**, còn 3xx là "có response" nên không failover → kẹt host chết. `ios.lonoapp.net/api/books` trả **200** JSON thật (70KB).
- **truyenyy** (`lib/services/sources/truenyy/truenyy_site.dart`): đổi `https://truyenyy.mobi` → `http://truyenyy.mobi` (cert SSL không khớp hostname — curl:60; http sống, list parse được).
- **Test** (`test/source_host_failover_test.dart`): cập nhật thứ tự host mới (primary = `ios.lonoapp.net`) cho khớp.

### 10.3 Kết quả probe nguồn (chạy thực địa, có mạng)
- 33/35 nguồn hiện có **sống**; 2 hỏng là: truyenyy (cert), metruyencv-host (301) — đã chữa ở 10.2.
- Đa số nguồn mới đề xuất **chết/parked** (truyenfull.*, dtruyen.com, doctruyen3q, truyenchu.*, truyencv.net... → 000). App đã phủ gần hết hệ sinh thái còn sống → ưu tiên **chữa nguồn hỏng + ổn định backbone** hơn thêm nguồn mới.
- Nguồn mới còn hứa hẹn (alive, chưa tích hợp): `truyennet.org`, `wikicv.org`, `docln.sbs`, `metruyenhot.me`, `sangtacviet.com`, `truyenaz.net`, `novgo.net`, `novelbin.net`, `bestlightnovel.com` — research job đang fingerprint dần mỗi chu kỳ.
