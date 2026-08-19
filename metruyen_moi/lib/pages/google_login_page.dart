import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/source/novel_source.dart';

/// Đăng nhập Google kiểu redirect web trong một WebView.
///
/// Mở `config.authUrl`, để người dùng đăng nhập Google, rồi **chặn** bước
/// redirect về `config.successHost` để tóm token ở query. Trả token qua
/// `Navigator.pop`; huỷ/đóng thì trả `null`.
///
/// Đặt User-Agent Safari thật vì Google chặn OAuth trong WebView bị nhận diện
/// là trình duyệt nhúng ("disallowed_useragent").
Future<String?> signInWithGoogle(
  BuildContext context,
  GoogleAuthConfig config,
) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _GoogleLoginPage(config: config),
    ),
  );
}

class _GoogleLoginPage extends StatefulWidget {
  final GoogleAuthConfig config;
  const _GoogleLoginPage({required this.config});

  @override
  State<_GoogleLoginPage> createState() => _GoogleLoginPageState();
}

class _GoogleLoginPageState extends State<_GoogleLoginPage> {
  static const _safariUa =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 '
      'Mobile/15E148 Safari/604.1';

  late final WebViewController _controller;
  bool _handled = false; // đã pop chưa — tránh pop hai lần
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(_safariUa)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (req) => _intercept(req.url),
          // Dự phòng: nếu redirect lọt qua onNavigationRequest thì bắt ở đây.
          onPageStarted: _intercept,
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.config.authUrl));
  }

  /// Trả `prevent` nếu đây là URL kết thúc (đã tóm token / gặp lỗi).
  NavigationDecision _intercept(String url) {
    if (_handled) return NavigationDecision.prevent;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host != widget.config.successHost) {
      return NavigationDecision.navigate;
    }
    final token = uri.queryParameters[widget.config.tokenParam];
    if (token != null && token.isNotEmpty) {
      _finish(token);
      return NavigationDecision.prevent;
    }
    // Về host thành công nhưng không có token (thường là `?error=...`).
    if (uri.queryParameters.containsKey('error')) {
      _finish(null);
      return NavigationDecision.prevent;
    }
    return NavigationDecision.navigate;
  }

  void _finish(String? token) {
    if (_handled || !mounted) return;
    _handled = true;
    Navigator.of(context).pop(token);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng nhập bằng Google'),
        leading: IconButton(
          tooltip: 'Đóng',
          icon: const Icon(Icons.close),
          onPressed: () => _finish(null),
        ),
        bottom: _loading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
