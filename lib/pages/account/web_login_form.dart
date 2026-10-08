import 'package:flutter/material.dart';

import '../../services/auth.dart';
import '../../services/metruyen_api.dart';
import '../web_login_page.dart';
import 'login_form_parts.dart';

/// Màn đăng nhập của nguồn chỉ đăng nhập được **trên trang web của nó**
/// (API đăng nhập bắt captcha): không có ô email/mật khẩu, chỉ một nút mở
/// WebView. Lấy được cookie phiên thì xác nhận với máy chủ qua
/// [AuthController.loginWithToken] như luồng token thường.
class WebLoginForm extends StatefulWidget {
  final AuthController auth;
  final WebLoginConfig config;
  final String sourceLabel;

  const WebLoginForm({
    super.key,
    required this.auth,
    required this.config,
    required this.sourceLabel,
  });

  @override
  State<WebLoginForm> createState() => _WebLoginFormState();
}

class _WebLoginFormState extends State<WebLoginForm> {
  String? _error;

  Future<void> _login() async {
    setState(() => _error = null);
    final cookie = await signInOnWeb(context, widget.config);
    if (cookie == null || !mounted) return; // người dùng huỷ
    try {
      await widget.auth.loginWithToken(cookie);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Đăng nhập thất bại: $e');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.auth,
    builder: (context, _) => Padding(
      padding: const EdgeInsets.all(24),
      child: _content(context, widget.auth.isBusy),
    ),
  );

  Widget _content(BuildContext context, bool busy) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const LoginHeader(register: false),
        Text(
          '${widget.sourceLabel} chỉ cho đăng nhập trên trang web của họ. '
          'Đăng nhập xong app tự nhận phiên.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: busy ? null : _login,
          icon: busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.public),
          label: const Text('Đăng nhập trên web'),
        ),
      ],
    );
  }
}
