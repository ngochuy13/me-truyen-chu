import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/auth.dart';
import '../../services/firebase_auth_rest.dart';
import '../../services/metruyen_api.dart';
import '../google_login_page.dart';
import 'login_form_parts.dart';

/// Biểu mẫu đăng nhập / đăng ký — điều hướng giữa 2 chế độ bằng nút chuyển.
class LoginForm extends StatefulWidget {
  final AuthController auth;
  final bool canRegister;
  final GoogleAuthConfig? googleAuth;
  const LoginForm({
    super.key,
    required this.auth,
    required this.canRegister,
    this.googleAuth,
  });

  @override
  State<LoginForm> createState() => LoginFormState();
}

class LoginFormState extends State<LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _register = false; // false = đăng nhập, true = đăng ký
  String? _error;

  @override
  void initState() {
    super.initState();
    // Điền sẵn email của lần đăng nhập trước cho nguồn này. Phiên chỉ sống một
    // giờ và phần lớn nguồn không gia hạn được, nên form này hiện ra rất
    // thường xuyên — bắt gõ lại địa chỉ email mỗi lần là hành người dùng.
    _email.text = widget.auth.lastEmail;
    _prefillPassword();
  }

  /// Trên macOS app tự giữ mật khẩu (Flutter không mời Keychain lưu hộ được),
  /// nên điền sẵn luôn — tới được form nghĩa là tự đăng nhập lại vừa hỏng
  /// (mất mạng, đổi mật khẩu), bấm "Đăng nhập" là thử lại.
  Future<void> _prefillPassword() async {
    final saved = await widget.auth.savedPassword();
    if (saved == null || !mounted || _password.text.isNotEmpty) return;
    _password.text = saved;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      if (_register) {
        await widget.auth.register(_email.text, _password.text);
      } else {
        await widget.auth.login(_email.text, _password.text);
      }
      // Chỉ chốt phiên autofill khi máy chủ đã nhận: đây là tín hiệu để iOS
      // Keychain / Android Autofill hỏi "lưu mật khẩu?". Chốt sớm hơn là lưu
      // nhầm cả mật khẩu gõ sai.
      TextInput.finishAutofillContext();
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Đăng nhập thất bại: $e');
    }
  }

  Future<void> _googleLogin() async {
    final config = widget.googleAuth;
    if (config == null) return;
    setState(() => _error = null);
    final token = await signInWithGoogle(context, config);
    if (token == null || !mounted) return; // người dùng huỷ / lỗi OAuth
    try {
      await widget.auth.loginWithToken(token);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Đăng nhập Google thất bại: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.auth,
      builder: (context, _) {
        final busy = widget.auth.isBusy;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AutofillGroup(
            child: Form(key: _formKey, child: _fields(context, busy)),
          ),
        );
      },
    );
  }

  Widget _fields(BuildContext context, bool busy) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LoginHeader(register: _register),
      TextFormField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        enabled: !busy,
        autofillHints: const [AutofillHints.username, AutofillHints.email],
        decoration: const InputDecoration(
          labelText: 'Email',
          prefixIcon: Icon(Icons.email_outlined),
          border: OutlineInputBorder(),
        ),
        validator: (v) =>
            (v == null || !v.contains('@')) ? 'Email không hợp lệ' : null,
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _password,
        obscureText: _obscure,
        enabled: !busy,
        autofillHints: [
          _register ? AutofillHints.newPassword : AutofillHints.password,
        ],
        onFieldSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: 'Mật khẩu',
          prefixIcon: const Icon(Icons.lock_outline),
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
            icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
        validator: (v) => (v == null || v.isEmpty) ? 'Nhập mật khẩu' : null,
      ),
      if (_error != null) ...[
        const SizedBox(height: 16),
        Text(
          _error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ],
      const SizedBox(height: 24),
      FilledButton(
        onPressed: busy ? null : _submit,
        child: busy
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(_register ? 'Đăng ký' : 'Đăng nhập'),
      ),
      if (widget.canRegister) ...[
        const SizedBox(height: 8),
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  _register = !_register;
                  _error = null;
                }),
          child: Text(
            _register
                ? 'Đã có tài khoản? Đăng nhập'
                : 'Chưa có tài khoản? Đăng ký',
          ),
        ),
      ],
      if (widget.googleAuth != null)
        GoogleLoginButton(onPressed: busy ? null : _googleLogin),
    ],
  );
}
