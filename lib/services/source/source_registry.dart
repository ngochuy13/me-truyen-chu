import '../sources/metruyencv/metruyencv_backend.dart';
import '../sources/metruyenchu/metruyenchu_backend.dart';
// truyendoc (kTruyenDocSource) đã gỡ khỏi [all] — site rebuild thành Laravel
// skeleton rỗng, không còn nội dung cào được. Xem doc/sources/CHANGELOG.md
// 2026-09-04 (lượt 6).
import '../sources/truyendichfull/truyendichfull_backend.dart';
import '../sources/truyenfull/truyenfull_backend.dart';
import '../sources/hangtruyenchu/hangtruyenchu_backend.dart';
import '../sources/truyendocviet/truyendocviet_backend.dart';
import '../sources/truyenfullz/truyenfullz_backend.dart';
import '../sources/truyentv/truyentv_backend.dart';
import '../sources/truyendichfree/truyendichfree_source.dart'
    show kTruyenDichFreeSource;
import '../sources/truyenchu_net/truyenchu_net_source.dart'
    show kTruyenChuNetSource;
import '../sources/truyenngontinhhay/truyenngontinhhay_source.dart'
    show kTruyenNgontinhHaySource;
import '../sources/mtruyen/mtruyen_backend.dart' show kMtruyenSource;
import '../sources/tieuthuyet/tieuthuyet_backend.dart' show kTieuthuyetSource;
import '../sources/truyenchufun/truyenchufun_backend.dart'
    show kTruyenChuFunSource;
import '../sources/truyenmoiaz/truyenmoiaz_backend.dart' show kTruyenMoaZSource;
import '../sources/truyenfullmoi/truyenfullmoi_backend.dart'
    show kTruyenFullMoiSource;
import '../sources/metruyenhotvn/metruyenhotvn_backend.dart'
    show kMetruyenHotVNSource;
import '../sources/yeutruyen/yeutruyen_backend.dart' show kYeuTruyenSource;
import '../sources/sautruyen/sautruyen_backend.dart' show kSauTruyenSource;
import '../sources/truyenmoi/truyenmoi_backend.dart' show kTruyenMoiSource;
import '../sources/idtruyen/idtruyen_backend.dart' show kIdtruyenSource;
import '../sources/etruyen/etruyen_backend.dart' show kEtruyenSource;
import '../sources/truyenhot/truyenhot_backend.dart' show kTruyenHotSource;
import '../sources/truyenfulllive/truyenfulllive_backend.dart'
    show kTruyenFullLiveSource;
import '../sources/ztruyen/ztruyen_backend.dart' show kZtruyenSource;
import '../sources/truyenhaynhat/truyenhaynhat_source.dart'
    show kTruyenHayNhatSource;
import '../sources/truyenchuvip/truyenchuvip_backend.dart'
    show kTruyenChuVipSource;
import '../sources/rungtruyen/rungtruyen_backend.dart' show kRungTruyenSource;
import '../sources/truyenkimdung/truyenkimdung_backend.dart'
    show kTruyenKimDungSource;
import '../sources/metruyen/metruyen_backend.dart' show kMetruyenSource;
import '../sources/truyenyy/truyenyy_backend.dart' show kTruyenYySource;
import '../sources/truyenchutop/truyenchutop_backend.dart'
    show kTruyenChuTopSource;
import '../sources/truyendocmoi/truyendocmoi_backend.dart'
    show kTruyenDocMoiSource;
import '../sources/doctruyenvn/doctruyenvn_backend.dart'
    show kDocTruyenVnSource;
import '../sources/truyenhub/truyenhub_backend.dart' show kTruyenHubSource;
import '../sources/truyendichspace/truyendichspace_backend.dart'
    show kTruyenDichSpaceSource;
import '../sources/aztruyen/aztruyen_backend.dart' show kAzTruyenSource;
import '../sources/shinigamilnteam/shinigamilnteam_backend.dart'
    show kShinigamiLnSource;
import '../sources/gaumeoteam/gaumeoteam_source.dart' show kGauMeoTeamSource;
import '../sources/khotruyenchu/khotruyenchu_backend.dart'
    show kKhoTruyenChuSource;
import 'novel_source.dart';

/// Danh bạ các nguồn truyện app hỗ trợ.
///
/// **Thêm nguồn mới**: viết `xxx_backend.dart` + `xxx_mapper.dart`, khai một
/// `NovelSource` trong file backend, rồi thêm đúng một dòng vào [all]. UI, lưu
/// trữ và facade tự chạy theo.
class SourceRegistry {
  SourceRegistry._();

  static const List<NovelSource> all = [
    kMetruyenChuSource,
    kMetruyenCvSource,
    kTruyenDichFullSource,
    kTruyenHoanSource,
    kTruyenFullSource,
    kTruyenTvSource,
    kTruyenDocVietSource,
    kHangTruyenChuSource,
    kTruyenFullzSource,
    kTruyenDichFreeSource,
    kTruyenChuNetSource,
    kTruyenNgontinhHaySource,
    kMtruyenSource,
    kTieuthuyetSource,
    kEtruyenSource,
    kTruyenHotSource,
    kTruyenFullLiveSource,
    kTruyenChuFunSource,
    kTruyenMoaZSource,
    kTruyenFullMoiSource,
    kMetruyenHotVNSource,
    kYeuTruyenSource,
    kSauTruyenSource,
    kTruyenMoiSource,
    kIdtruyenSource,
    kZtruyenSource,
    kTruyenHayNhatSource,
    kTruyenChuVipSource,
    kRungTruyenSource,
    kTruyenKimDungSource,
    kTruyenFullWinSource,
    kMetruyenSource,
    kTruyenYySource,
    kTruyenChuTopSource,
    kDocTruyenVnSource,
    kTruyenDocMoiSource,
    kTruyenHubSource,
    kTruyenDichSpaceSource,
    kAzTruyenSource,
    kShinigamiLnSource,
    kGauMeoTeamSource,
    kKhoTruyenChuSource,
  ];

  /// Nguồn dùng khi chưa có lựa chọn nào được lưu.
  static const NovelSource fallback = kMetruyenChuSource;

  /// Tra nguồn theo [id], `null` nếu không có. Khác [byId] ở chỗ **không** lùi
  /// về [fallback] — dùng khi id lạ phải bị bỏ qua chứ không được đoán bừa
  /// (vd trộn file sao lưu: đổ tiến độ của nguồn đã gỡ vào nguồn mặc định là
  /// làm hỏng dữ liệu).
  static NovelSource? find(String? id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Tra nguồn theo [id] đã lưu. Id lạ (nguồn bị gỡ) -> [fallback].
  static NovelSource byId(String? id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return fallback;
  }
}
