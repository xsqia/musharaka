import 'package:flutter_test/flutter_test.dart';
import 'package:musharaka/core/network/api_exception.dart';

void main() {
  group('ApiException.fromResponse', () {
    test('uses DRF detail as the message', () {
      final e = ApiException.fromResponse(400, {'detail': 'لا يمكن حجز تبرعك.'});
      expect(e.message, 'لا يمكن حجز تبرعك.');
      expect(e.fieldErrors, isEmpty);
    });

    test('collects field errors and surfaces the first one', () {
      final e = ApiException.fromResponse(400, {
        'email': ['هذا البريد مستخدم.'],
        'password': ['قصيرة جداً.'],
      });
      expect(e.fieldErrors, {'email': 'هذا البريد مستخدم.', 'password': 'قصيرة جداً.'});
      expect(e.message, 'هذا البريد مستخدم.');
    });

    test('prefers non_field_errors over field errors', () {
      final e = ApiException.fromResponse(400, {
        'quantity': ['كبيرة'],
        'non_field_errors': ['تاريخ الانتهاء قريب.'],
      });
      expect(e.message, 'تاريخ الانتهاء قريب.');
    });

    test('falls back to a status-based Arabic message', () {
      expect(ApiException.fromResponse(403, null).message, contains('صلاحية'));
      expect(ApiException.fromResponse(404, '').message, contains('غير موجود'));
      expect(ApiException.fromResponse(401, null).isUnauthorized, isTrue);
    });
  });
}
