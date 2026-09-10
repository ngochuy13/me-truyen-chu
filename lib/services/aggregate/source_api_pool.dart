import '../metruyen_api.dart';
import '../prefs.dart';

/// Kho facade theo nguồn: mỗi `NovelSource.id` một [MeTruyenApi] dựng sẵn,
/// đã khôi phục phiên đăng nhập đã lưu của đúng nguồn đó.
///
/// Trước đây mỗi màn cần đọc nguồn khác nguồn đang chọn lại tự dựng một facade
/// tạm rồi tự nhớ giải phóng (màn "Đang đọc" có `_apiForSource` + `_probeApis`
/// riêng). Giờ trang chủ, tìm kiếm và trang chi tiết đều đọc **cùng lúc** hàng
/// chục nguồn, nên chỗ giữ facade phải là một: dựng lại facade là mất sạch bộ
/// nhớ đệm chi tiết/chương/thể loại của nguồn đó.
///
/// [primary] là facade của nguồn đang đăng nhập — trả thẳng ra chứ không nhân
/// bản, để phiên đăng nhập và cache của nó chỉ có một bản duy nhất.
class SourceApiPool {
  SourceApiPool({required Prefs prefs, required MeTruyenApi primary})
    // ignore: prefer_initializing_formals — tham số public, field private
    : _prefs = prefs,
      // ignore: prefer_initializing_formals — tham số public, field private
      _primary = primary;

  final Prefs _prefs;
  MeTruyenApi _primary;

  final Map<String, MeTruyenApi> _apis = {};

  /// Nguồn đang đăng nhập — các màn gom dùng làm **nguồn ưu tiên** khi một
  /// truyện có mặt ở nhiều nguồn.
  NovelSource get primarySource => _primary.source;

  /// Đổi nguồn đăng nhập: facade chính trỏ sang nguồn khác, nên bản dựng riêng
  /// cho nguồn đó (nếu có) phải bỏ đi, kẻo hai facade cùng một nguồn chạy song
  /// song với hai phiên lệch nhau.
  void rebind(MeTruyenApi primary) {
    _primary = primary;
    _apis.remove(primary.source.id)?.dispose();
  }

  /// Facade của [source]. Đây là lối vào **chuẩn**: người gọi đã cầm sẵn
  /// `NovelSource` thì không việc gì phải đi vòng qua id rồi tra ngược lại —
  /// tra ngược là chỗ id lạ bị lùi về nguồn mặc định (xem [of]).
  MeTruyenApi forSource(NovelSource source) {
    if (source.id == _primary.source.id) return _primary;
    return _apis.putIfAbsent(source.id, () => _build(source));
  }

  /// Facade theo [sourceId] — cho nơi chỉ còn cái id (bản ghi "Đang đọc" lưu
  /// trên đĩa, [Story.sourceId] đọc lên từ cache).
  ///
  /// Id rỗng = bản của nguồn đang đăng nhập (đường một-nguồn cũ). Id lạ (nguồn
  /// đã gỡ khỏi bản build) lùi về nguồn mặc định theo `SourceRegistry.byId` —
  /// giữ đúng hành vi cũ của màn "Đang đọc", nhưng **chỉ** dùng khi thật sự
  /// không có `NovelSource` trong tay.
  MeTruyenApi of(String sourceId) {
    if (sourceId.isEmpty) return _primary;
    return forSource(SourceRegistry.byId(sourceId));
  }

  MeTruyenApi _build(NovelSource source) {
    final api = MeTruyenApi(
      source: source,
      localReadings: _prefs.localReadings,
    );
    final session = _prefs.session(source);
    if (session != null) {
      // Khôi phục phiên để đọc truyện lạ nguồn vẫn ghi được tiến độ lên đúng
      // máy chủ của nguồn đó, và facade lưu lại token vừa làm mới.
      api.onSessionRefreshed = (token, refresh, uid) => _prefs.saveSession(
        source,
        Session(token: token, refreshToken: refresh, userId: uid),
      );
      api.restoreSession(
        token: session.token,
        refreshToken: session.refreshToken,
        userId: session.userId,
      );
    }
    return api;
  }

  /// Giải phóng mọi facade phụ. **Không** đụng [primary] — nó thuộc về app,
  /// không thuộc về kho này.
  void dispose() {
    for (final api in _apis.values) {
      api.dispose();
    }
    _apis.clear();
  }
}
