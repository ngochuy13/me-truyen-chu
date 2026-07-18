# Style Guide — Hệ thống thiết kế "Aurora Glass"

> Lấy cảm hứng từ giao diện **Autonomous Intern** (`auto-web-v2/ InternManagement`)
> và đã **áp dụng vào app**. Tinh thần: nền *aurora* dịu, bề mặt **kính mờ** frosted,
> accent **indigo → violet**, nút **bo tròn viên thuốc (pill)**, chữ nét, khoảng thở rộng.
> Nguồn: [`app_theme.dart`](../metruyen_moi/lib/theme/app_theme.dart) · [`glass.dart`](../metruyen_moi/lib/widgets/glass.dart).

## 1. Màu sắc

### Accent thương hiệu (indigo → violet)

| Vai trò | Hex | Token |
|---------|-----|-------|
| Seed / primary | `#6366F1` | `_seed` (sinh `ColorScheme`) |
| Indigo sáng | `#818CF8` | `brandColors[0]` |
| Indigo | `#6366F1` | `brandColors[1]` |
| Violet | `#8B5CF6` | `brandColors[2]` |

`brandGradient` = indigo sáng → indigo → violet, hướng `topLeft → bottomRight`.
Dùng cho: logo, hero, mục **được chọn** (category), nút nổi bật.

### Accent "Pro" (blue → cyan)

| Stop | Hex |
|------|-----|
| Blue | `#2563EB` |
| Cyan | `#06B6D4` |

`proGradient` — cho trạng thái nổi bật/"pro" (badge cao cấp, highlight đặc biệt).

### Nền aurora (desaturated, rất dịu)

Base sáng: `linear-gradient(180°, #F6F7FA → #F1F2F6 → #F4F1F7)`.
3 đốm màu (`blobColors`) mờ trôi phía sau, alpha thấp (~0.3):

| Blob | Hex | Tông |
|------|-----|------|
| 1 | `#96AFD2` | xanh mờ |
| 2 | `#C8B4CD` | mauve |
| 3 | `#A5A5C8` | slate-violet |

> Nguyên tắc aurora: **desaturated + low-alpha** — chỉ là lớp wash gợi cảm giác
> "sống động nhẹ", tuyệt đối không chói/gắt.

### Màu trạng thái (badge / chấm)

| Tông | Nền | Chữ | Token |
|------|-----|-----|-------|
| success | `#DCFCE7` | `#15803D` | `successBg/Fg` |
| info | `#DBEAFE` | `#1D4ED8` | `infoBg/Fg` |
| warning | `#FEF3C7` | `#B45309` | `warningBg/Fg` |
| danger | `#FEF2F2` | `#B91C1C` | `dangerBg/Fg` |

## 2. Glassmorphism (frosted glass)

Chuẩn từ hệ Intern (`--glass-*`), áp dụng trong [`GlassContainer`](../metruyen_moi/lib/widgets/glass.dart):

| Thuộc tính | Sáng | Tối |
|-----------|------|-----|
| Nền (fill) | trắng alpha **0.55** | trắng alpha 0.10 (phẳng) |
| Viền | trắng alpha **0.7** | alpha 0.14 |
| Blur | **20px** (kèm cảm giác `saturate 180%`) | không blur |
| Bóng | `0 10px 30px rgba(15,23,42,.06)` + highlight trong | không |

- Web gốc: `--glass-blur: blur(20px) saturate(180%)`; dark = **phẳng, không blur**
  (bề mặt đục `#1B1C1F` / `#25272B`).
- App bar / panel nổi luôn có lớp kính để chữ đọc rõ khi cuộn.

## 3. Bo góc & hình khối

| Thành phần | Bo góc |
|-----------|--------|
| Card / panel kính | **18** |
| Input | **12** |
| Tab / ô nhỏ | 12 |
| **Nút chính (Filled/Outlined)** | **pill** (`StadiumBorder`) |
| Chip / badge / status | **pill** (999) |

- Nút chính là **viên thuốc** — chữ ký nhận diện của hệ Intern (`createBtn` bo 100px).
- Card phẳng (`elevation: 0`), nền `surfaceContainerLow`, cắt `antiAlias`.
- Icon chip: ô ~26–40px bo 8–10px, nền glass mờ, sáng lên khi active.

## 4. Typography

| Dùng cho | Font | Cỡ / weight | Letter-spacing |
|----------|------|-------------|----------------|
| Tiêu đề lớn | Be Vietnam Pro | 28–32 / 600–700 | **−0.02 → −0.025em** |
| App bar title | Be Vietnam Pro | 20 / w700 | −0.4 |
| Tên mục / card | Be Vietnam Pro | 16 / 600 | −0.32px |
| Phụ đề | Be Vietnam Pro | 16 / 400 (muted) | −0.02em |
| Badge | Be Vietnam Pro | 12 / 600 | — |
| Trình đọc | Noto Serif | chỉnh được (mặc định 19) | height 1.75 |

> Đặc trưng: **letter-spacing âm** trên tiêu đề → chữ đanh, gọn, "premium".

## 5. Chuyển động (motion)

- Transition mượt `0.15–0.28s`, easing `cubic-bezier(0.34, 1.4, 0.64, 1)` (hơi nảy).
- Aurora trôi chậm (7–10s, `ease-in-out alternate`); tôn trọng `prefers-reduced-motion`.
- Hover: nhấc nhẹ (`translateY(-1px)`) + sheen quét qua; active: pop icon.

## 6. Responsive (giữ nguyên hệ Breakpoints app)

| Form factor | Bề rộng | Điều hướng | Lưới |
|-------------|---------|-----------|------|
| compact | `< 720` | NavigationBar dưới | 1 cột |
| medium | `720–1079` | NavigationRail | 2–3 cột |
| expanded | `≥ 1080` | NavigationRail | 4–5 cột |

`ContentWidth` giới hạn 1100–1200px, canh giữa trên màn rộng
(web gốc: container `max-width: 1100px`).

## 7. Quy ước code

- Ưu tiên **token màu ngữ nghĩa** (`scheme.primary`, `surfaceContainer*`),
  chỉ hardcode ở gradient thương hiệu + màu status.
- Bề mặt nổi dùng `GlassContainer`; nền trang dùng `LiquidBackground(blobs: AppTheme.blobColors)`.
- Comment tiếng Việt, ngắn, nói *tại sao*.
- Mục được chọn = `brandGradient` + glow nhẹ; **để `Clip.none`** cho hàng cuộn ngang
  chứa phần tử có bóng/glow (tránh cắt cụt — xem bug đã sửa ở `_CategoryRow`).

## Bảng tham chiếu nhanh

```
Seed / primary   #6366F1  (indigo)
Brand gradient   #818CF8 → #6366F1 → #8B5CF6   (indigo→violet)
Pro gradient     #2563EB → #06B6D4             (blue→cyan)
Aurora base      #F6F7FA → #F1F2F6 → #F4F1F7
Aurora blobs     #96AFD2 · #C8B4CD · #A5A5C8   (desaturated, alpha ~0.3)
Status           success #DCFCE7/#15803D · info #DBEAFE/#1D4ED8
                 warning #FEF3C7/#B45309 · danger #FEF2F2/#B91C1C
Glass (sáng)     fill trắng .55 · viền trắng .7 · blur 20 · shadow 0 10 30 /.06
Radius           card 18 · input 12 · nút pill · chip/badge pill
Fonts            UI: Be Vietnam Pro (letter-spacing âm) · Đọc: Noto Serif
```
