class Validators {
  const Validators._();

  static String? required(String? value, [String field = 'هذا الحقل']) =>
      (value == null || value.trim().isEmpty) ? '$field مطلوب' : null;

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return 'البريد الإلكتروني مطلوب';
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());
    return valid ? null : 'صيغة البريد الإلكتروني غير صحيحة';
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'كلمة المرور مطلوبة';
    if (value.length < 8) return 'كلمة المرور 8 أحرف على الأقل';
    return null;
  }

  static String? positiveInt(String? value, [String field = 'الكمية']) {
    final number = int.tryParse(value?.trim() ?? '');
    if (number == null) return '$field يجب أن تكون رقماً';
    if (number < 1) return '$field يجب أن تكون 1 على الأقل';
    return null;
  }
}
