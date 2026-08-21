import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'pages/account_page.dart';
import 'pages/download_page.dart';
import 'pages/home_page.dart';
import 'pages/reading_page.dart';
import 'pages/source_page.dart';
import 'services/auth.dart';
import 'services/epub/epub_download_service.dart';
import 'services/epub/epub_paths.dart';
import 'services/metruyen_api.dart';
import 'services/prefs.dart';
import 'theme/app_theme.dart';
import 'utils/responsive.dart';
import 'widgets/app_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  EpubPaths.init(); // giải thư mục lưu EPUB mặc định theo nền tảng (đồng bộ, rẻ)
  // Không `await Prefs.load()` trước frame đầu — prefs (I/O nền tảng) đọc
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

/// Transition chuyển trang nhẹ theo triết lý "calm": fade + slide rất nhỏ
/// (4% chiều rộng, 220ms, ease-out cubic) thay cho slide cứng mặc định —
/// cảm giác êm hơn, nhất là detail <-> reader.
class CalmPageTransitions extends PageTransitionsBuilder {
  const CalmPageTransitions();

  @override
  Widget buildTransitions<T>(
    Route<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final slide = Tween<Offset>(
      begin: const Offset(0.04, 0),
      end: Offset.zero,
    ).animate(CurveTween(curve: Curves.easeOutCubic));
    return SlideTransition(
      position: slide,
      child: FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );
  }
}

class MeTruyenApp extends StatefulWidget {
  const MeTruyenApp({super.key});

  @override
  State<MeTruyenApp> createState() => _MeTruyenAppState();
}

class _MeTruyenAppState extends State<MeTruyenApp> {
  Prefs? _prefs;
  bool _ready = false;
  late final MeTruyenApi _api;
  late final AuthController _auth;
  int _epoch = 0; // đổi để dựng lại toàn bộ khi chuyển nguồn

  /// Sống ngoài RootShell (vốn bị dựng lại khi đổi nguồn) nên snackbar báo nguồn
  /// mới không biến mất ngay sau khi remount toàn app.
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    _bootstrap();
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
      _auth = AuthController(api: _api, prefs: prefs);
      EpubDownloadService.instance.configure(api: _api, prefs: prefs);
      // Đổi nguồn -> khôi phục phiên nguồn mới + dựng lại danh sách.
      _api.onSourceChanged = () {
        EpubDownloadService.instance.cancelAll(); // bookId thuộc nguồn cũ
        // Bìa thuộc nguồn cũ -> thải memory cache để đổi nguồn không hiện lẫn
        // ảnh cũ một frame, và giải phóng RAM cho bìa nguồn mới. Disk cache
        // (cached_network_image) khoá theo URL nên tự lo, không cần đụng.
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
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
  }

  @override
  void dispose() {
    // Chỉ dispose nếu bootstrap đã khởi tạo xong api/auth.
    if (_ready) {
      _auth.dispose();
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
      // Áp cho mọi MaterialPageRoute (mặc định của platform) — một chỗ
      // thay vì sửa từng push.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CalmPageTransitions(),
          TargetPlatform.fuchsia: CalmPageTransitions(),
          TargetPlatform.iOS: CalmPageTransitions(),
          TargetPlatform.linux: CalmPageTransitions(),
          TargetPlatform.macOS: CalmPageTransitions(),
          TargetPlatform.windows: CalmPageTransitions(),
        },
      ),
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
  final Prefs prefs;
  final AuthController auth;
  const RootShell({
    super.key,
    required this.api,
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
    (icon: Icons.person_outline, active: Icons.person, label: 'Tài khoản'),
    (icon: Icons.storage_outlined, active: Icons.storage, label: 'Nguồn'),
    (icon: Icons.download_outlined, active: Icons.download, label: 'Tải xuống'),
  ];

  Widget _pageAt(int i) => switch (i) {
    0 => HomePage(api: widget.api, prefs: widget.prefs),
    1 => ReadingPage(
      api: widget.api,
      prefs: widget.prefs,
      auth: widget.auth,
      refreshTrigger: _readingRefresh,
    ),
    2 => AccountPage(auth: widget.auth, api: widget.api),
    3 => SourcePage(api: widget.api, prefs: widget.prefs),
    _ => DownloadPage(api: widget.api, prefs: widget.prefs),
  };

  @override
  void dispose() {
    _readingRefresh.dispose();
    super.dispose();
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
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.active),
                    label: Text(d.label),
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
          for (final d in _destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.active),
              label: d.label,
            ),
        ],
      ),
    );
  }
}
