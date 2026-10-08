import 'package:flutter/material.dart';

import '../../services/auth.dart';
import '../../services/metruyen_api.dart';
import '../../theme/tokens.dart';
import '../../widgets/glass_card.dart';
import '../account/login_form.dart';
import '../account/profile_header.dart';
import '../account/reading_sync_row.dart';
import '../account/stat_row.dart';
import '../account/web_login_form.dart';
import '../download/sections/section_shared.dart';

/// Khối "Tài khoản" trong tab Cài đặt: đăng nhập, hoặc hồ sơ + nút đăng xuất.
///
/// **Column chứ không phải ListView.** Khối này nằm trong ListView của trang
/// Cài đặt; lồng ListView trong ListView là viewport không giới hạn chiều cao —
/// đúng lỗi "đăng nhập xong bị treo" đã từng xảy ra ở tab Tài khoản cũ, có
/// test canh trong `test/account_logged_in_test.dart`.
class AccountSection extends StatelessWidget {
  final AuthController auth;
  final MeTruyenApi api;

  const AccountSection({super.key, required this.auth, required this.api});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: auth,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Tài khoản'),
        if (auth.isLoggedIn)
          _Profile(auth: auth)
        else ...[
          if (auth.sessionExpired) const _ExpiredNotice(),
          _loginForm(),
        ],
      ],
    ),
  );

  /// Nguồn đăng nhập trên web (API bắt captcha) không có ô email/mật khẩu.
  ///
  /// Key theo nguồn: đổi nguồn là đổi tài khoản, dựng lại biểu mẫu để email
  /// điền sẵn và mật khẩu đang gõ dở không dính sang nguồn mới.
  Widget _loginForm() {
    final source = api.source;
    final webLogin = source.webLogin;
    if (webLogin != null) {
      return WebLoginForm(
        key: ValueKey(source.id),
        auth: auth,
        config: webLogin,
        sourceLabel: source.label,
      );
    }
    return LoginForm(
      key: ValueKey(source.id),
      auth: auth,
      canRegister: api.can.register,
      googleAuth: source.googleAuth,
    );
  }
}

/// Phiên vừa hết hạn — nói thẳng lý do thay vì để biểu mẫu đăng nhập tự hiện
/// ra như thể chưa từng đăng nhập.
///
/// Token của phần lớn nguồn không gia hạn được (Laravel Sanctum, JWT của luồng
/// OAuth): hết hạn là phải gõ lại mật khẩu, không có cách nào khác. Việc app
/// làm được là **nói ra** điều đó.
class _ExpiredNotice extends StatelessWidget {
  const _ExpiredNotice();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.normal),
      child: GlassCard(
        padding: AppSpace.rowPadding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.timer_off_outlined, size: 18, color: palette.warn),
            const SizedBox(width: AppSpace.normal),
            Expanded(
              child: Text(
                'Phiên đăng nhập đã hết hạn. Đăng nhập lại để đồng bộ tiến độ đọc.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Đã đăng nhập: header hồ sơ + các thông số + nút đăng xuất.
class _Profile extends StatelessWidget {
  final AuthController auth;
  const _Profile({required this.auth});

  @override
  Widget build(BuildContext context) {
    final user = auth.user!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileHeader(user: user),
        const SizedBox(height: AppSpace.loose),
        GlassCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              StatRow(
                icon: Icons.military_tech_outlined,
                label: 'Cấp độ',
                value: 'Lv.${user.level}',
              ),
              if (user.rank.isNotEmpty)
                StatRow(
                  icon: Icons.workspace_premium_outlined,
                  label: 'Hạng',
                  value: user.rank,
                ),
              StatRow(
                icon: Icons.star_outline,
                label: 'Trạng thái',
                value: user.isPremium ? 'Premium' : 'Thường',
                last: true,
              ),
            ],
          ),
        ),
        ReadingSyncRow(auth: auth),
        const SizedBox(height: AppSpace.normal),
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
