import 'package:flutter/material.dart';

import '../services/auth.dart';
import '../services/metruyen_api.dart';
import '../theme/tokens.dart';
import '../utils/responsive.dart';
import '../widgets/glass_card.dart';
import 'account/login_form.dart';
import 'account/profile_header.dart';
import 'account/stat_row.dart';

/// Tab "Tài khoản": đăng nhập/hồ sơ người dùng.
class AccountPage extends StatelessWidget {
  final AuthController auth;
  final MeTruyenApi api;
  const AccountPage({
    super.key,
    required this.auth,
    required this.api,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      body: ContentWidth(
        maxWidth: 520,
        child: ListenableBuilder(
          listenable: auth,
          builder: (context, _) => auth.isLoggedIn
              ? _Profile(auth: auth)
              : LoginForm(
                  auth: auth,
                  canRegister: api.can.register,
                  googleAuth: api.source.googleAuth,
                ),
        ),
      ),
    );
  }
}

/// Phần nội dung khi đã đăng nhập: header hồ sơ + các thông số + nút đăng xuất.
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
