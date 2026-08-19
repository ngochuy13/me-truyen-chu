# Review — SourcePage / GoogleLogin / Reader-theme (19-08)

Bổ sung phần còn sót chưa cover trong các review trước: `source_page.dart`,
`google_login_page.dart`, và 3 file theme reader (`reader_font.dart`,
`reader_settings.dart`, `reader_theme.dart`).

## Kết luận chung

Cả 5 file **sạch, không có bug chặn**. Đây là những vùng ít đụng tới, không có
điểm nào đáng sửa gấp.

## `source_page.dart` — ✅ sạch

- `SourcePage` stateless, liệt kê thẳng từ `SourceRegistry.all` → thêm nguồn
  mới tự hiện, không cần sửa file này. Đúng DRY.
- `_switchSource` gọi `prefs.saveSource` + `api.switchSource` — việc khôi phục
  phiên do `switchSource` lo. Không có side-effect rò.
- `_SourceTile`: `onTap: selected ? null : onTap` → tự vô hiệu tile đang chọn.
  Icon radio thay đổi rõ trạng thái. OK.
- Micro-nit (không bắt buộc): tile không có `Semantics(liveRegion)` thông báo
  cho screen-reader khi đổi nguồn; thêm được nhưng impact thấp.

## `google_login_page.dart` — ✅ chặt chẽ (không rò pop hai lần)

- `_handled` guard trong cả `_intercept` + `_finish` → không nhân đôi
  `Navigator.pop` dù redirect bị bắt kép (`onNavigationRequest` + fallback
  `onPageStarted`). Đúng.
- Bắt token ở `uri.queryParameters[config.tokenParam]`; về host không token mà
  có `error` → `_finish(null)`. Đủ tình huống.
- User-Agent Safari thật để né Google chặn OAuth WebView — đã có comment.
- Micro-nit: `_intercept` không span loading khi lỗi mạng ở WebView (màn trắng
  nếu trang load fail) — có thể thêm `onWebResourceError` để snackbar, nhưng
  webview_flutter build đủ ổn định, impact thấp.
- `_controller` không dispose — stateless route pop là đủ, không rò (WebView
  tự dọn khi route unmount). OK.

## Reader-theme (3 file) — ✅ sạch, thiết kế tốt

- **`reader_theme.dart`**: 8 tông nền sáng→tối, mỗi tông **đã chốt sẵn màu
  chữ tương phản** (không ghép chéo). `readerThemeById` fallback tông đầu. Giữ
  `id` thay vì index → chèn tông mới không lệch settings đã lưu. Đúng chuẩn.
- **`reader_font.dart`**: font bundle **trong assets** (bỏ hẳn `google_fonts`
  tải runtime) → đổi font không chờ mạng, offline vẫn đúng font. Cải tiến đã
  hoàn tất, đáng khen.
- **`reader_settings.dart`**: `layoutSignature(width)` = `font|size|lineHeight|
  width` — đây là "chữ ký" để biết vị trí đọc dở theo pixel có còn trỏ đúng
  chương không. `==`/`hashCode` override đúng (so cả 4 trường). Đúng thiết kế
  cho chức năng "tiếp tục đọc đúng đoạn".

## Khuyến nghị

- Không có việc bắt buộc từ review này.
- 2 micro-nit (Semantics liveRegion ở source tile, onWebResourceError ở login)
  nếu muốn làm cho đủ a11y/UX triệt để; ưu tiên thấp, gộp vào đợt accessibility
  cuối.
