/// Rút gọn số lớn: 1234 -> "1.2K", 3_500_000 -> "3.5M".
String compactNumber(int value) {
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1)}M';
  }
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(1)}K';
  }
  return '$value';
}

/// Giờ:phút dạng 2 chữ số, vd 09:05.
String clockHm(DateTime t) {
  final h = t.hour.toString().padLeft(2, '0');
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// "cách đây 3 giờ" / "cách đây 2 ngày".
String timeAgo(DateTime? time) {
  if (time == null) return '';
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'vừa xong';
  if (diff.inMinutes < 60) return 'cách đây ${diff.inMinutes} phút';
  if (diff.inHours < 24) return 'cách đây ${diff.inHours} giờ';
  if (diff.inDays < 30) return 'cách đây ${diff.inDays} ngày';
  if (diff.inDays < 365) return 'cách đây ${diff.inDays ~/ 30} tháng';
  return 'cách đây ${diff.inDays ~/ 365} năm';
}
