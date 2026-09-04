import 'package:flutter/material.dart';

import '../../services/auth.dart';
import '../../services/metruyen_api.dart';
import '../../theme/tokens.dart';
import '../../widgets/glass_card.dart';
import '../account/login_form.dart';
import '../account/profile_header.dart';
import '../account/stat_row.dart';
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
        else
          LoginForm(
            auth: auth,
            canRegister: api.can.register,
            googleAuth: api.source.googleAuth,
          ),
      ],
    ),
  );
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
