# Điều tra: tại sao hay bị đăng xuất

> Rà lại toàn bộ đường đi của phiên đăng nhập ngày `2026-07-24`. Có **hai**
> nguyên nhân độc lập, một do code (đã sửa), một do cách cài app lên máy
> (không phải lỗi code, nhưng là thứ gây khó chịu nhiều nhất lúc đang phát
> triển).

## Tóm tắt

| # | Nguyên nhân | Mức | Trạng thái |
|---|-------------|-----|------------|
| 1 | Mở app lúc mạng chập chờn → **xoá luôn** phiên đã lưu | Nặng | ✅ Đã sửa |
| 2 | `flutter install` gỡ app cũ trước khi cài → bay sạch dữ liệu máy | Nặng | ⚠️ Đổi cách cài |
| 3 | MeTruyenCV không có refresh token → token hết hạn là phải đăng nhập lại | Vừa | Hạn chế của nguồn |

---

## 1. Lỗi code: mạng hỏng một nhịp là mất phiên vĩnh viễn

### Chuyện gì xảy ra

Lúc mở app, `AuthController.restore()` lấy token đã lưu rồi gọi `user/me` để
lấy hồ sơ. Đoạn bắt lỗi cũ:

```dart
try {
  _user = await api.fetchAccount();
} on ApiException {
  await logout();   // <- xoá cả token trong máy
}
```

`logout()` gọi `prefs.clearSession(...)` — **xoá token khỏi máy**, không phải
chỉ ẩn đi trên màn hình. Mà `ApiException` thì lớp HTTP ném ra cho **mọi** loại
hỏng, không riêng gì token sai:

```dart
// source_http.dart — mất mạng, DNS hỏng, wifi bắt đăng nhập, quá 20 giây
throw const ApiException('Không kết nối được máy chủ. Kiểm tra mạng.');
```

Nên chuỗi sự kiện là:

```
Mở app lúc sóng yếu / server ho một cái / wifi khách sạn chưa nhận
        -> fetchAccount ném ApiException (không phải 401)
        -> logout() -> clearSession()
        -> refresh token bay luôn -> phải gõ lại mật khẩu
```

Chỉ cần **một** request hỏng đúng lúc mở app là mất phiên, dù token vẫn còn hạn
và vẫn dùng tốt. Đây là lý do "tự nhiên bị logout".

### Đã kiểm chứng

`test/auth_restore_test.dart` dựng backend giả rồi ép `fetchAccount` hỏng theo
từng kiểu. Chạy trên code **cũ**:

```
✗ mở app lúc mất mạng -> giữ nguyên phiên đã lưu     Expected: not null  Actual: <null>
✗ máy chủ 500 -> giữ nguyên phiên đã lưu             Expected: not null  Actual: <null>
✓ token bị từ chối (401) -> mới xoá phiên
```

### Cách sửa

Chỉ xoá phiên khi máy chủ **thật sự từ chối token** (401 — lúc đó lớp HTTP đã
thử làm mới token và thất bại rồi). Các lỗi khác giữ nguyên token:

```dart
} on ApiException catch (e) {
  if (e.statusCode == 401) {
    await logout();
    return;
  }
  notifyListeners();   // giữ token, chỉ là chưa lấy được hồ sơ
}
```

Kèm theo: mở tab "Đang đọc" / "Tài khoản" mà đang ở trạng thái *có token nhưng
chưa lấy được hồ sơ* thì tự thử khôi phục lại (`AuthController.canRetryRestore`),
thay vì bắt người dùng gõ lại mật khẩu.

---

## 2. `flutter install` xoá sạch dữ liệu app

Không phải lỗi code, nhưng trong lúc phát triển thì đây là thủ phạm hay gặp
nhất. Xem log lúc cài:

```
Installing com.metruyen.metruyenMoi to HuyPham ip13...
Uninstalling old version...        <-- gỡ app cũ = xoá luôn container dữ liệu
```

Gỡ app trên iOS là mất toàn bộ vùng dữ liệu, trong đó có `SharedPreferences` —
tức là **token đăng nhập, cỡ chữ, nền đọc và chỗ đọc dở đều bay**. Mỗi lần cài
bản mới bằng `flutter install` là một lần đăng xuất.

Muốn giữ dữ liệu thì cài đè bằng `devicectl` (đúng đường mà App Store /
TestFlight cập nhật app — thay bundle, giữ nguyên vùng dữ liệu):

```bash
flutter build ios --release
xcrun devicectl device install app \
  --device 00008110-000228691E28401E \
  build/ios/iphoneos/Runner.app
```

Đã kiểm chứng trên máy thật: lệnh trên **không** có bước "Uninstalling old
version", và vùng dữ liệu vẫn là vùng cũ chứ không bị dựng lại — thư mục vẫn
giữ nguyên giờ tạo lúc trước khi cài:

```
$ xcrun devicectl device info files --domain-type appDataContainer \
    --domain-identifier com.metruyen.metruyenMoi ...
Documents            Directory   24/7/26, 10:13      <- tạo từ lần cài trước
Library/Preferences  Directory   24/7/26, 10:13      <- còn nguyên sau lần cài 10:22
```

Chạy từ Xcode (Product ▸ Run) cũng giữ dữ liệu. Chỉ cần chữ ký và bundle id
không đổi.

---

## 3. MeTruyenCV: hết hạn là phải đăng nhập lại

Hai nguồn xác thực khác nhau:

| Nguồn | Kiểu | Làm mới token |
|-------|------|---------------|
| Mê Truyện Chữ | Firebase idToken (sống ~1 giờ) | ✅ có `refreshExpiredToken()` — tự làm mới bằng refresh token rồi thử lại |
| MeTruyenCV | Laravel Sanctum | ❌ không có API làm mới |

`MetruyenCvBackend` không cài đè `refreshExpiredToken()` nên dùng mặc định
(`=> false`). Sanctum hết hạn hoặc bị thu hồi phía server → 401 → xoá phiên →
đăng nhập lại. Đây là hành vi **đúng**, không phải lỗi; muốn khá hơn thì phải
có endpoint làm mới từ phía nguồn.

Lưu ý là phiên của hai nguồn được lưu **tách riêng** theo `NovelSource.id`
(`prefs.dart`), nên đổi nguồn qua lại không làm mất đăng nhập của nguồn kia —
phần này đã đúng sẵn, có `test/session_per_source_test.dart` giữ.

---

## Còn lại: chưa thấy vấn đề

Rà thêm mấy chỗ hay hỏng, kết quả đều ổn:

- **Callback lưu token mới**: `MeTruyenApi.onSessionRefreshed` được gán lại mỗi
  lần dựng backend (kể cả khi đổi nguồn), nên token vừa làm mới luôn được ghi
  xuống máy.
- **Chỗ gọi `logout()`**: chỉ còn đúng hai chỗ — người dùng tự bấm đăng xuất
  (`account_page.dart`) và nhánh 401 vừa sửa. Không có chỗ nào âm thầm đăng
  xuất nữa.
- **Nhiều request 401 cùng lúc lúc mở app** (hồ sơ + "Đang đọc" cùng bắn): mỗi
  request tự làm mới token riêng nên có thể gọi Firebase 2–3 lần thừa. Firebase
  chấp nhận refresh token dùng song song nên không sai, chỉ hơi phí. Nếu sau
  này thấy dính `TOO_MANY_ATTEMPTS` thì gom lại thành một lần làm mới dùng
  chung.
