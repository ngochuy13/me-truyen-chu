import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/auth.dart';
import '../services/firebase_auth_rest.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/app_logo.dart';
import '../widgets/glass_card.dart';
import 'google_login_page.dart';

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
                    : _LoginForm(
                        auth: auth,
                        canRegister: api.can.register,
                        googleAuth: api.source.googleAuth,
                      ),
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
  /// Cao tối đa ~5 tile + tiêu đề — đủ thấy phần lớn danh sách trên màn hình
  /// ngắn, còn dư chỗ cho bản đăng nhập; thừa thì cuộn nội bộ.
  static const double _selectorMaxHeight = 236;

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
          Text(
            'Nguồn truyện',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          // Danh sách nguồn tự tăng. Chặn chiều cao để trang vẫn có đúng một
          // scrollable *vô hạn* (phần đăng nhập/hồ sơ bên dưới); khi nhiều nguồn
          // (>=7) selector cuộn nội bộ trong khung này thay vì đẩy trang tràn.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: _selectorMaxHeight),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
            ),
          ),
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
    final palette = context.palette;
    final theme = Theme.of(context);
    return GlassCard(
      style: selected ? GlassCardStyle.hero : GlassCardStyle.card,
      padding: AppSpace.rowPadding,
      onTap: selected ? null : onTap,
      child: Row(
        children: [
          Icon(
            selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            color: selected ? palette.accentOnSurface : palette.textFaint,
            size: 20,
          ),
          const SizedBox(width: AppSpace.normal + 4),
          Expanded(
            child: Text(
              source.label,
              style: theme.textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Đầu trang hồ sơ — card tiêu điểm **duy nhất** của màn này (guide §8.3),
/// thay cho khối gradient đặc kiểu cũ.
class _ProfileHeader extends StatelessWidget {
  final AppUser user;
  const _ProfileHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final hasAvatar = user.avatar != null && user.avatar!.isNotEmpty;
    return GlassCard(
      style: GlassCardStyle.hero,
      padding: const EdgeInsets.all(AppSpace.section - 4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: palette.accentMuted,
            backgroundImage: hasAvatar
                ? ResizeImage(
                    NetworkImage(user.avatar!),
                    width: decodeWidth(context, 60),
                  )
                : null,
            child: hasAvatar
                ? null
                : const Icon(Icons.person, size: 30, color: Colors.white),
          ),
          const SizedBox(width: AppSpace.loose),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpace.tight - 2),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                if (user.isPremium) ...[
                  const SizedBox(height: AppSpace.normal),
                  _PremiumBadge(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Badge quyền lợi — fill nhạt + viền cùng tông, không phải khối đặc.
class _PremiumBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: palette.warn.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppControl.menuRadius),
        border: Border.all(color: palette.warn.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.workspace_premium,
            size: AppControl.iconSizeChip,
            color: palette.warn,
          ),
          const SizedBox(width: AppSpace.tight),
          Text(
            'Premium',
            style: TextStyle(
              color: palette.warn,
              fontSize: 11.5,
              fontWeight: AppControl.fontWeight,
            ),
          ),
        ],
      ),
    );
  }
}

/// Một dòng thông số trong card hồ sơ: nhãn trái, giá trị phải.
class _StatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool last;

  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: AppSpace.rowPadding,
          child: Row(
            children: [
              Icon(icon, size: 18, color: palette.textFaint),
              const SizedBox(width: AppSpace.normal + 2),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ),
              Text(value, style: theme.textTheme.titleSmall),
            ],
          ),
        ),
        if (!last) const Divider(height: 1, indent: 14, endIndent: 14),
      ],
    );
  }
}

class _LoginForm extends StatefulWidget {
  final AuthController auth;
  final bool canRegister;
  final GoogleAuthConfig? googleAuth;
  const _LoginForm({
    required this.auth,
    required this.canRegister,
    this.googleAuth,
  });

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
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                const Center(child: AppLogo(size: 68)),
                const SizedBox(height: 16),
                Text(
                  _register ? 'Tạo tài khoản' : 'Đăng nhập Mê Truyện Chữ',
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Đọc truyện, đồng bộ truyện đang đọc',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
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
                        _obscure ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Nhập mật khẩu' : null,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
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
                if (widget.googleAuth != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'hoặc',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.outline,
                              ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: busy ? null : _googleLogin,
                    icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                    label: const Text('Đăng nhập bằng Google'),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.loose,
        AppSpace.normal,
        AppSpace.loose,
        AppSpace.section,
      ),
      children: [
        _ProfileHeader(user: user),
        const SizedBox(height: AppSpace.loose),
        GlassCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _StatRow(
                icon: Icons.military_tech_outlined,
                label: 'Cấp độ',
                value: 'Lv.${user.level}',
              ),
              if (user.rank.isNotEmpty)
                _StatRow(
                  icon: Icons.workspace_premium_outlined,
                  label: 'Hạng',
                  value: user.rank,
                ),
              _StatRow(
                icon: Icons.star_outline,
                label: 'Trạng thái',
                value: user.isPremium ? 'Premium' : 'Thường',
                last: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.section),
        OutlinedButton.icon(
          onPressed: () => _confirmLogout(context),
          icon: const Icon(Icons.logout, size: AppControl.iconSize),
          label: const Text('Đăng xuất'),
        ),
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
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (ok == true) await auth.logout();
  }
}
