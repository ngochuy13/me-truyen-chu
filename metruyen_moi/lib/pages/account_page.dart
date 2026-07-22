import 'package:flutter/material.dart';

import '../services/auth.dart';
import '../services/firebase_auth_rest.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/responsive.dart';
import '../widgets/app_logo.dart';

/// Tab "Tài khoản": chọn nguồn truyện + đăng nhập/hồ sơ.
class AccountPage extends StatelessWidget {
  final AuthController auth;
  final MeTruyenApi api;
  final Prefs prefs;
  const AccountPage({
    super.key,
    required this.auth,
    required this.api,
    required this.prefs,
  });

  void _switchSource(NovelSource s) {
    prefs.saveSource(s);
    api.switchSource(s); // kích hoạt dựng lại toàn app + khôi phục phiên mới
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      // Bộ chọn nguồn cố định ở trên; phần đăng nhập/hồ sơ tự cuộn bên dưới.
      // KHÔNG lồng scrollable trong scrollable (gây viewport unbounded height).
      body: ContentWidth(
        maxWidth: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SourceSelector(current: api.source, onSelect: _switchSource),
            const Divider(height: 1),
            Expanded(
              child: ListenableBuilder(
                listenable: auth,
                builder: (context, _) => auth.isLoggedIn
                    ? _Profile(auth: auth)
                    : _LoginForm(auth: auth, canRegister: api.can.register),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bộ chọn nguồn truyện — liệt kê thẳng từ `SourceRegistry`, thêm nguồn mới là
/// tự hiện ở đây.
class _SourceSelector extends StatelessWidget {
  final NovelSource current;
  final ValueChanged<NovelSource> onSelect;
  const _SourceSelector({required this.current, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nguồn truyện',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final s in SourceRegistry.all) ...[
            _SourceTile(
              source: s,
              selected: s == current,
              onTap: () => onSelect(s),
            ),
            if (s != SourceRegistry.all.last) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  final NovelSource source;
  final bool selected;
  final VoidCallback onTap;
  const _SourceTile({
    required this.source,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: selected ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? scheme.primary : scheme.outline,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(source.label,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('${source.description} · ${source.host}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoginForm extends StatefulWidget {
  final AuthController auth;
  final bool canRegister;
  const _LoginForm({required this.auth, required this.canRegister});

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _formKey = GlobalKey<FormState>();
  // Điền sẵn tài khoản cho tiện đăng nhập nhanh (đã đăng ký trên backend mới).
  final _email = TextEditingController(text: 'phamngochuy.1989@gmail.com');
  final _password = TextEditingController(text: 'B4Wom9e3');
  bool _obscure = true;
  bool _register = false; // false = đăng nhập, true = đăng ký
  String? _error;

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
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Đăng nhập thất bại: $e');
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
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                const Center(child: AppLogo(size: 68)),
                const SizedBox(height: 16),
                Text(_register ? 'Tạo tài khoản' : 'Đăng nhập Mê Truyện Chữ',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Đọc truyện, đồng bộ truyện đang đọc',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline)),
                const SizedBox(height: 28),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  enabled: !busy,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || !v.contains('@'))
                      ? 'Email không hợp lệ'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  enabled: !busy,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Mật khẩu',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                          _obscure ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Nhập mật khẩu'
                      : null,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: busy ? null : _submit,
                  child: busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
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
                    child: Text(_register
                        ? 'Đã có tài khoản? Đăng nhập'
                        : 'Chưa có tài khoản? Đăng ký'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Profile extends StatelessWidget {
  final AuthController auth;
  const _Profile({required this.auth});

  @override
  Widget build(BuildContext context) {
    final user = auth.user!;
    final theme = Theme.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 32),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                theme.colorScheme.primary,
                theme.colorScheme.tertiary,
              ],
            ),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 46,
                backgroundColor: Colors.white24,
                backgroundImage:
                    (user.avatar != null && user.avatar!.isNotEmpty)
                        ? NetworkImage(user.avatar!)
                        : null,
                child: (user.avatar == null || user.avatar!.isEmpty)
                    ? const Icon(Icons.person, size: 46, color: Colors.white)
                    : null,
              ),
              const SizedBox(height: 14),
              Text(user.name,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w700)),
              Text(user.email,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70)),
              if (user.isPremium) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.workspace_premium,
                          size: 16, color: Colors.white),
                      SizedBox(width: 4),
                      Text('Premium',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.military_tech_outlined),
                title: const Text('Cấp độ'),
                trailing: Text('Lv.${user.level}'),
              ),
              if (user.rank.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined),
                  title: const Text('Hạng'),
                  trailing: Text(user.rank),
                ),
              ListTile(
                leading: const Icon(Icons.star_outline),
                title: const Text('Trạng thái'),
                trailing: Text(user.isPremium ? 'Premium' : 'Thường'),
              ),
            ],
          ),
        ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => _confirmLogout(context),
              icon: const Icon(Icons.logout),
              label: const Text('Đăng xuất'),
            ),
          ]),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: const Text('Bạn chắc chắn muốn đăng xuất?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Đăng xuất')),
        ],
      ),
    );
    if (ok == true) await auth.logout();
  }
}
