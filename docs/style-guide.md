# Style Guide — Hệ thống thiết kế

Phong cách: **Material 3** + **liquid glass (glassmorphism kiểu iOS)** — gradient tươi,
bề mặt kính mờ, bo góc mềm. Nguồn cấu hình: [`app_theme.dart`](../metruyen_moi/lib/theme/app_theme.dart).

## 1. Màu sắc

### Màu thương hiệu

| Vai trò | Hex | Ghi chú |
|---------|-----|---------|
| Seed | `#7C4DFF` | Sinh toàn bộ `ColorScheme` (light + dark) qua `ColorScheme.fromSeed`. |

`ColorScheme` được sinh tự động → dùng token ngữ nghĩa, **không** hardcode màu:
`scheme.primary`, `surface`, `surfaceContainerLow/High/Highest`, `onSurface`, `outlineVariant`…

### Gradient thương hiệu (`brandGradient`)

Dùng cho hero, logo, nút nổi bật, mục được chọn. Tím → xanh dương → mint,
hướng `topLeft → bottomRight`:

| Stop | Hex |
|------|-----|
| 1 | `#9B5CFF` (tím) |
| 2 | `#5C8CFF` (xanh dương) |
| 3 | `#43E0C8` (mint) |

### Blob nền "liquid glass" (`blobColors`)

3 đốm màu mờ trôi phía sau nội dung (`LiquidBackground`):

| Blob | Hex |
|------|-----|
| 1 | `#9B5CFF` (tím) |
| 2 | `#43E0C8` (mint) |
| 3 | `#FF6FB5` (hồng) |

## 2. Glassmorphism

Hai khối tái sử dụng trong [`widgets/glass.dart`](../metruyen_moi/lib/widgets/glass.dart):

- **`GlassContainer`** — `BackdropFilter` (blur ~20) + bề mặt bán trong suốt
  (`surface.withValues(alpha: 0.72)`) + viền mảnh. Dùng cho app bar, thẻ lọc, panel.
- **`LiquidBackground`** — gradient nền + 3 blob mờ; đặt dưới cùng trong `Stack`.

**Nguyên tắc:** app bar và panel nổi luôn có lớp kính mờ để nội dung bên dưới không
làm chữ khó đọc khi scroll (bài học từ bug top bar trong suốt).

## 3. Typography

| Dùng cho | Font | Lý do |
|----------|------|-------|
| Toàn bộ UI | **Be Vietnam Pro** (`google_fonts`) | Hỗ trợ dấu tiếng Việt đẹp. |
| Trình đọc | **Noto Serif** | Cảm giác đọc sách, `height: 1.75`. |

- Tiêu đề app bar: `w700`, size 20.
- Cỡ chữ đọc: chỉnh được, mặc định **19**, lưu qua `Prefs`.
- Dùng `AppTheme.readerFont(fontSize:, color:, height:)` cho phần văn bản chương.

## 4. Hình khối & khoảng cách

| Thành phần | Bo góc |
|-----------|--------|
| Card | 18 |
| Input / Button | 14 |
| Chip | 10 |

- **Card:** phẳng (`elevation: 0`), nền `surfaceContainerLow`, cắt `antiAlias`.
- **Button:** `FilledButton`/`OutlinedButton` cao tối thiểu 50px (dễ bấm), chữ `w600`.
- **Input:** nền `surfaceContainerHighest`, viền ẩn, focus mới hiện viền `primary` 1.5px.
- **Divider:** mảnh, `outlineVariant` alpha 0.4.

## 5. Bìa truyện

- Tỉ lệ **3:4** cố định (`AspectRatio`) — tránh nhảy chiều cao trong lưới.
- `Poster` có 3 cỡ: `thumb` (150) / `medium` (300) / `large` (600).
  - Danh sách dùng `poster.list` (nhỏ), chi tiết dùng `poster.cover` (lớn).

## 6. Responsive (Breakpoints)

| Form factor | Bề rộng | Điều hướng | Lưới truyện |
|-------------|---------|-----------|-------------|
| compact | `< 720` | NavigationBar (dưới) | 1 cột (list) |
| medium | `720–1079` | NavigationRail | 2–3 cột |
| expanded | `≥ 1080` | NavigationRail | 4–5 cột |

- `storyColumns(width)`: 5 (≥1500) / 4 (≥1200) / 3 (≥900) / 2 (≥720) / 1.
- Chi tiết truyện ở desktop: **2 pane** (thông tin trái | chương phải).
- `ContentWidth` giới hạn 1200px, canh giữa trên màn siêu rộng.

## 7. Iconography / Launcher

- Logo & icon: nền gradient bo góc + sách mở trắng, sinh qua `flutter_launcher_icons`.
- Nền adaptive Android: `#7C4DFF`.

## 8. Quy ước code

- **Comment tiếng Việt**, ngắn gọn, giải thích *tại sao* (không mô tả lại code).
- Model **bất biến** (`final` + `const` constructor) + factory `fromJson` **khoan dung**
  (chấp nhận thiếu trường / sai kiểu — API không ổn định).
- Lỗi hiển thị cho người dùng gói trong `ApiException` với thông điệp tiếng Việt thân thiện.
- State: `ChangeNotifier` cho phiên đăng nhập; `setState` cục bộ cho từng page.
- Tách UI tái dùng ra `widgets/`; không lặp bố cục giữa các page.
- Ưu tiên token màu ngữ nghĩa (`scheme.*`), chỉ hardcode màu ở gradient thương hiệu.

## Bảng màu tham chiếu nhanh

```
Seed        #7C4DFF
Brand       #9B5CFF → #5C8CFF → #43E0C8
Blobs       #9B5CFF · #43E0C8 · #FF6FB5
Glass       surface @ alpha 0.72 + blur 20
Fonts       UI: Be Vietnam Pro · Đọc: Noto Serif
Radius      card 18 · button/input 14 · chip 10
```
