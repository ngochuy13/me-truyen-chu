import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'pages/account_page.dart';
import 'pages/home_page.dart';
import 'pages/reading_page.dart';
import 'services/auth.dart';
import 'services/metruyen_api.dart';
import 'services/prefs.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await Prefs.load();
  runApp(MeTruyenApp(prefs: prefs));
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
  final Prefs prefs;
  const MeTruyenApp({super.key, required this.prefs});

  @override
  State<MeTruyenApp> createState() => _MeTruyenAppState();
}

class _MeTruyenAppState extends State<MeTruyenApp> {
  // Một client dùng chung cho toàn app, đóng khi thoát.
  final MeTruyenApi _api = MeTruyenApi();
  late final AuthController _auth =
      AuthController(api: _api, prefs: widget.prefs);

  @override
  void initState() {
    super.initState();
    _auth.restore(); // khôi phục phiên đăng nhập nếu có token đã lưu
  }

  @override
  void dispose() {
    _auth.dispose();
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mê Truyện Chữ',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      scrollBehavior: const AppScrollBehavior(),
      home: RootShell(api: _api, prefs: widget.prefs, auth: _auth),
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

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(api: widget.api, prefs: widget.prefs),
      ReadingPage(api: widget.api, prefs: widget.prefs, auth: widget.auth),
      AccountPage(auth: widget.auth),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Truyện mới',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_stories_outlined),
            selectedIcon: Icon(Icons.auto_stories),
            label: 'Đang đọc',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Tài khoản',
          ),
        ],
      ),
    );
  }
}
