import 'package:intl/intl.dart';

String formatDate(DateTime? date) => date == null ? '—' : DateFormat('d MMM yyyy', 'ar').format(date);

String formatDateTime(DateTime? date) =>
    date == null ? '—' : DateFormat('d MMM، h:mm a', 'ar').format(date);

String formatDistance(double? km) {
  if (km == null) return '';
  if (km < 1) return '${(km * 1000).round()} م';
  return '${km.toStringAsFixed(1)} كم';
}

String timeAgo(DateTime? date, {DateTime? now}) {
  if (date == null) return '';
  final diff = (now ?? DateTime.now()).difference(date);
  if (diff.inMinutes < 1) return 'الآن';
  if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} د';
  if (diff.inHours < 24) return 'منذ ${diff.inHours} س';
  if (diff.inDays < 7) return 'منذ ${diff.inDays} يوم';
  return formatDate(date);
}
