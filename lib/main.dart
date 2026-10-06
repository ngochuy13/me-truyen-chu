import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'pages/home_page.dart';
import 'pages/reading_page.dart';
import 'pages/settings_page.dart';
import 'pages/source_page.dart';
import 'services/aggregate/source_api_pool.dart';
import 'services/auth.dart';
import 'services/credential_vault.dart';
import 'services/epub/epub_auto_resume.dart';
import 'services/epub/epub_download_service.dart';
import 'services/epub/epub_paths.dart';
import 'services/metruyen_api.dart';
import 'services/prefs.dart';
import 'services/sync/sync_service.dart';
import 'theme/app_theme.dart';
import 'utils/responsive.dart';
import 'utils/route_observer.dart';
import 'widgets/app_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  EpubPaths.init(); // giải thư mục lưu EPUB mặc định theo nền tảng (đồng bộ, rẻ)
  // Không `await Prefs.load()` trước frame đầu — prefs (I/O nền tạng) đọc
  // sau frame đầu để app vẽ splash ngay, tránh màn hình trắng chờ.
  runApp(const MeTruyenApp());
}

/// Cho phép kéo cuộn bằng chuột & trackpad (mặc định desktop chỉ cho touch),
/// nhờ đó carousel/PageView vuốt ngang được trên Windows.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class MeTruyenApp extends StatefulWidget {
  const MeTruyenApp({super.key});

  @override
  State<MeTruyenApp> createState() => _MeTruyenAppState();
}

class _MeTruyenAppState extends State<MeTruyenApp> with WidgetsBindingObserver {
  Prefs? _prefs;
  bool _ready = false;
  late final MeTruyenApi _api;
  late final AuthController _auth;

  /// Facade của **mọi** nguồn: trang chủ và tìm kiếm gom truyện từ tất cả các
  /// nguồn đang bật, không chỉ nguồn đang đăng nhập.
  late final SourceApiPool _pool;
  int _epoch = 0; // đổi để dựng lại toàn bộ khi chuyển nguồn

  /// Sống ngoài RootShell (vốn bị dựng lại khi đổi nguồn) nên snackbar báo nguồn
  /// mới không biến mất ngay sau khi remount toàn app.
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  /// App quay lại foreground -> kéo về xem máy khác đã đọc tới đâu.
  ///
  /// Đây là nửa còn thiếu của đồng bộ: nửa "đẩy" đã có hẹn giờ sau mỗi chương,
  /// nhưng lúc đó máy này đang là máy đang đọc. Cái người dùng thực sự thấy là
  /// mở app lên và truyện đã ở đúng chương vừa đọc dở trên máy kia.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!SyncService.instance.enabled) return;
    SyncService.instance.syncNow().catchError((_) => SyncResult.nothing);
  }

  /// Tải prefs nền rồi dựng khung ứng dụng — không chặn frame đầu.
  Future<void> _bootstrap() async {
    final prefs = await Prefs.load();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _ready = true;
      _api = MeTruyenApi(
        source: prefs.source,
        localReadings: prefs.localReadings,
      );
      _auth = AuthController(
        api: _api,
        prefs: prefs,
        vault: CredentialVault.forPlatform(),
      );
      _pool = SourceApiPool(prefs: prefs, primary: _api);
      EpubDownloadService.instance.configure(api: _api, prefs: prefs);
      SyncService.instance.configure(prefs: prefs);
      // Một lượt lúc mở app: đây là lúc dễ lệch nhất (máy khác đọc trong khi
      // máy này đang tắt). Chạy nền, hỏng thì thôi — bấm "Đồng bộ ngay" trong
      // trang Tải xuống sẽ báo lỗi tử tế.
      if (SyncService.instance.enabled) {
        SyncService.instance.syncNow().catchError((_) => SyncResult.nothing);
      }
      // Đổi nguồn -> khôi phục phiên nguồn mới + dựng lại danh sách.
      _api.onSourceChanged = () {
        // Không huỷ "tự tải": hàng đợi đã gắn nguồn từng truyện nên vẫn tải
        // tiếp bất kể nguồn đang chọn trên app.
        // Bìa thuộc nguồn cũ -> thải memory cache để đổi nguồn không hiện lẫn
        // ảnh cũ một frame, và giải phóng RAM cho bìa nguồn mới. Disk cache
        // (cached_network_image) khoá theo URL nên tự lo, không cần đụng.
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        // Facade chính vừa trỏ sang nguồn mới -> bỏ bản dựng riêng của nguồn
        // đó trong kho, kẻo hai facade cùng nguồn chạy với hai phiên lệch nhau.
        _pool.rebind(_api);
        _auth.reloadForSource();
        if (mounted) {
          setState(() => _epoch++);
          // Snackbar treo ở MaterialApp — sống sót qua remount RootShell nên
          // người dùng thấy rõ "đã đổi nguồn" thay vì app lặng lẽ reset.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _messengerKey.currentState?.showSnackBar(
              SnackBar(
                content: Text('Đã chuyển sang nguồn "${_api.source.label}".'),
              ),
            );
          });
        }
      };
      _auth.restore(); // khôi phục phiên đăng nhập nếu có token đã lưu
    });
    // Tải nốt truyện dở + chương mới ra của truyện đã tải. Chạy nền, hỏng thì
    // thôi — lần mở sau chạy lại, hoặc bấm "Tải tiếp" trong Cài đặt.
    EpubAutoResume(prefs: prefs, pool: _pool).run().catchError(
      (Object e) => debugPrint('Tự tải lúc mở app thất bại: $e'),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Chỉ dispose nếu bootstrap đã khởi tạo xong api/auth.
    if (_ready) {
      _auth.dispose();
      _pool.dispose();
      _api.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    // Prefs chưa sẵn sàng (vài chục ms đầu) -> splash nhẹ, không trắng hình.
    final home = prefs == null
        ? const _PrefSplash()
        : RootShell(
            key: ValueKey(_epoch),
            api: _api,
            pool: _pool,
            prefs: prefs,
            auth: _auth,
          );
    return MaterialApp(
      title: 'Mê Truyện Chữ',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      scrollBehavior: const AppScrollBehavior(),
      navigatorObservers: [appRouteObserver],
      home: home,
    );
  }
}

/// Màn chờ nhẹ trong vài chục ms khi đang đọc prefs — tránh màn hình đen/trắng.
class _PrefSplash extends StatelessWidget {
  const _PrefSplash();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 72),
            const SizedBox(height: 20),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Khung điều hướng chính với thanh dưới cùng.
class RootShell extends StatefulWidget {
  final MeTruyenApi api;

  /// Kho facade theo nguồn — các màn gom đa nguồn (Trang chủ, Tìm kiếm, Đang
  /// đọc) đọc nguồn khác nguồn đang đăng nhập qua đây.
  final SourceApiPool pool;
  final Prefs prefs;
  final AuthController auth;
  const RootShell({
    super.key,
    required this.api,
    required this.pool,
    required this.prefs,
    required this.auth,
  });

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  /// Bấm vào tab "Đang đọc" -> ReadingPage revalidate ngầm giữ list + scroll
  /// (thay cho đổi key cũ: dựng lại cả State -> mất vị trí cuộn, flash skeleton).
  final ValueNotifier<int> _readingRefresh = ValueNotifier(0);
  final Set<int> _built = {0}; // chỉ dựng tab đã mở -> đỡ gọi API tab chưa xem

  /// Hai tab này cần đăng nhập (Đang đọc, Tài khoản).
  static const _needsAuth = {1, 2};

  /// Vị trí tab "Đang đọc" — chỗ treo chấm đỏ báo có chương mới.
  static const _readingTab = 1;

  @override
  void initState() {
    super.initState();
    // Kho "Đang đọc" bị ghi từ nhiều phía (đọc chương, đồng bộ, lượt soát
    // chương mới) — nghe thẳng kho thay vì đoán lúc nào cần vẽ lại chấm đỏ.
    widget.prefs.localReadings.addListener(_onReadingsChanged);
  }

  void _onReadingsChanged() {
    if (mounted) setState(() {});
  }

  void _select(int i) {
    // Lần khôi phục phiên lúc mở app có thể hỏng vì mạng — thử lại ở đây thay
    // vì bắt người dùng gõ lại mật khẩu.
    if (_needsAuth.contains(i) && widget.auth.canRetryRestore) {
      widget.auth.restore();
    }
    // Mở lại tab "Đang đọc" -> revalidate ngầm để thấy truyện vừa đọc.
    // Tính TRƯỚC setState: `_readingRefresh.value++` bắn notifyListeners đồng bộ,
    // để trong updater là chạy side effect giữa lúc dựng lại state (updater còn
    // chạy hai lần dưới StrictMode) — tách ra cho mạch rõ và không dội đôi.
    final revalidateReading = i == 1 && _index != 1;
    setState(() {
      _built.add(i);
      _index = i;
    });
    if (revalidateReading) _readingRefresh.value++;
  }

  static const _destinations = [
    (icon: Icons.home_outlined, active: Icons.home, label: 'Truyện mới'),
    (
      icon: Icons.auto_stories_outlined,
      active: Icons.auto_stories,
      label: 'Đang đọc',
    ),
    (icon: Icons.storage_outlined, active: Icons.storage, label: 'Nguồn'),
    (icon: Icons.settings_outlined, active: Icons.settings, label: 'Cài đặt'),
  ];

  Widget _pageAt(int i) => switch (i) {
    0 => HomePage(api: widget.api, pool: widget.pool, prefs: widget.prefs),
    1 => ReadingPage(
      api: widget.api,
      pool: widget.pool,
      prefs: widget.prefs,
      auth: widget.auth,
      refreshTrigger: _readingRefresh,
    ),
    2 => SourcePage(api: widget.api, prefs: widget.prefs),
    _ => SettingsPage(
      api: widget.api,
      pool: widget.pool,
      prefs: widget.prefs,
      auth: widget.auth,
    ),
  };

  @override
  void dispose() {
    widget.prefs.localReadings.removeListener(_onReadingsChanged);
    _readingRefresh.dispose();
    super.dispose();
  }

  /// Bọc icon tab "Đang đọc" bằng chấm đỏ đếm số truyện vừa ra chương mới.
  /// Các tab khác trả về icon trần.
  Widget _icon(int i, IconData icon) {
    final count = i == _readingTab ? widget.prefs.localReadings.freshCount : 0;
    if (count <= 0) return Icon(icon);
    return Badge.count(count: count, child: Icon(icon));
  }

  @override
  Widget build(BuildContext context) {
    // Dựng lười: tab chưa mở lần nào là ô rỗng -> không chạy initState/gọi API.
    // IndexedStack giữ nguyên tab đã dựng nên chuyển qua lại không mất trạng thái.
    final content = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < _destinations.length; i++)
          _built.contains(i) ? _pageAt(i) : const SizedBox.shrink(),
      ],
    );

    // Desktop / tablet ngang: điều hướng dạng thanh bên (NavigationRail).
    if (Breakpoints.isWide(context)) {
      final extended = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              extended: extended,
              minExtendedWidth: 208,
              selectedIndex: _index,
              onDestinationSelected: _select,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              leading: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: extended ? 16 : 0,
                  vertical: 12,
                ),
                child: AppLogo(size: 40, showText: extended),
              ),
              destinations: [
                for (var i = 0; i < _destinations.length; i++)
                  NavigationRailDestination(
                    icon: _icon(i, _destinations[i].icon),
                    selectedIcon: _icon(i, _destinations[i].active),
                    label: Text(_destinations[i].label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: content),
          ],
        ),
      );
    }

    // Điện thoại: thanh điều hướng dưới cùng.
    return Scaffold(
      body: content,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: [
          for (var i = 0; i < _destinations.length; i++)
            NavigationDestination(
              icon: _icon(i, _destinations[i].icon),
              selectedIcon: _icon(i, _destinations[i].active),
              label: _destinations[i].label,
            ),
        ],
      ),
    );
  }
}
