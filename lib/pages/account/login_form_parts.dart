/// Các mảnh trang trí của [LoginForm] — tách ra để biểu mẫu chỉ còn phần
/// nhập liệu và luồng xử lý.
library;

import 'package:flutter/material.dart';

import '../../widgets/app_logo.dart';

/// Logo + tiêu đề của biểu mẫu, đổi chữ theo chế độ đăng nhập/đăng ký.
class LoginHeader extends StatelessWidget {
  final bool register;
  const LoginHeader({super.key, required this.register});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const SizedBox(height: 24),
        const Center(child: AppLogo(size: 68)),
        const SizedBox(height: 16),
        Text(
          register ? 'Tạo tài khoản' : 'Đăng nhập Mê Truyện Chữ',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Đọc truyện, đồng bộ truyện đang đọc',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
        const SizedBox(height: 28),
      ],
    );
  }
}

/// Vạch "hoặc" + nút đăng nhập Google (chỉ nguồn nào có cấu hình OAuth).
class GoogleLoginButton extends StatelessWidget {
  final VoidCallback? onPressed;
  const GoogleLoginButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'hoặc',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
          label: const Text('Đăng nhập bằng Google'),
        ),
      ],
    );
  }
}
