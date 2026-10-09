import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/source/novel_source.dart';

/// Đăng nhập ngay trên trang web của nguồn, trong một WebView.
///
/// Người dùng tự đăng nhập (captcha do site lo); rời trang đăng nhập — hoặc
/// bấm "Xong" — thì gom cookie của site thành chuỗi header `Cookie` và trả về
/// qua `Navigator.pop`. Huỷ/đóng, hay chưa có cookie nào, thì trả `null`.
///
/// Cookie đọc từ kho cookie native của WebView nên lấy được cả cookie
/// HttpOnly — thứ JavaScript trong trang không đọc được.
Future<String?> signInOnWeb(BuildContext context, WebLoginConfig config) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _WebLoginPage(config: config),
    ),
  );
}

/// Ghép cookie thành giá trị header `Cookie` (`a=1; b=2`).
///
/// [sessionCookieName] khác rỗng thì chỉ lấy đúng cookie phiên — tránh kéo cả
/// cookie phân tích (`_ga`...) rồi lưu ở dạng phiên.
String cookieHeader(
  Iterable<WebViewCookie> cookies, {
  String? sessionCookieName,
}) {
  final want = sessionCookieName ?? '';
  return cookies
      .where((c) => c.name.isNotEmpty && (want.isEmpty || c.name == want))
      .map((c) => '${c.name}=${c.value}')
      .join('; ');
}

class _WebLoginPage extends StatefulWidget {
  final WebLoginConfig config;
  const _WebLoginPage({required this.config});

  @override
  State<_WebLoginPage> createState() => _WebLoginPageState();
}

class _WebLoginPageState extends State<_WebLoginPage> {
  /// Cookie do request đăng nhập đặt có thể tới kho native chậm hơn lúc
  /// trang chuyển hướng một nhịp — thử lại vài lần trước khi kết luận "chưa có".
  static const _cookieRetries = 6;
  static const _cookieRetryDelay = Duration(milliseconds: 500);

  late final WebViewController _controller;
  final _cookies = WebViewCookieManager();
  bool _handled = false; // đã pop / đang gom cookie — tránh chạy hai lần
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          // Bắt cả chuyển trang kiểu SPA (pushState) — không qua onPageStarted.
          onUrlChange: (change) {
            final url = change.url;
            if (url != null && widget.config.isDone(url)) _finish();
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          // Chặn lệnh điều hướng `javascript:`/`data:` — trang đăng nhập không
          // cần chạy main-frame qua chúng, mà đó là đường đưa code lạ vào WebView.
          onNavigationRequest: (nav) {
            final scheme = Uri.tryParse(nav.url)?.scheme.toLowerCase() ?? '';
            if (scheme == 'javascript' ||
                scheme == 'data' ||
                scheme == 'about') {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(widget.config.loginUri);
  }

  Future<void> _finish() async {
    if (_handled) return;
    _handled = true;
    final header = await _readCookieHeader();
    if (!mounted) return;
    if (header.isEmpty) {
      _handled = false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Chưa thấy phiên đăng nhập — đăng nhập xong rồi bấm Xong.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pop(header);
  }

  Future<String> _readCookieHeader() async {
    for (var i = 0; i < _cookieRetries; i++) {
      final cookies = await _cookies.getCookies(domain: widget.config.loginUri);
      final header = cookieHeader(
        cookies,
        sessionCookieName: widget.config.sessionCookieName,
      );
      if (header.isNotEmpty) return header;
      await Future<void>.delayed(_cookieRetryDelay);
    }
    return '';
  }

  void _cancel() {
    if (_handled) return;
    _handled = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng nhập trên web'),
        leading: IconButton(
          tooltip: 'Đóng',
          icon: const Icon(Icons.close),
          onPressed: _cancel,
        ),
        actions: [TextButton(onPressed: _finish, child: const Text('Xong'))],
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
