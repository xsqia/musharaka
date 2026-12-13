import 'package:dio/dio.dart';

/// A failure the UI can show as-is (messages come in Arabic from the API).
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  bool get isUnauthorized => statusCode == 401;

  factory ApiException.fromDio(DioException error) {
    final response = error.response;
    if (response == null) {
      return ApiException('تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مجدداً.');
    }
    return ApiException.fromResponse(response.statusCode, response.data);
  }

  factory ApiException.fromResponse(int? statusCode, Object? data) {
    final fields = <String, String>{};
    String? message;
    if (data is Map) {
      for (final entry in data.entries) {
        final text = _firstText(entry.value);
        if (text == null) continue;
        if (entry.key == 'detail' || entry.key == 'non_field_errors') {
          message ??= text;
        } else {
          fields[entry.key.toString()] = text;
        }
      }
    } else if (data is List) {
      message = _firstText(data);
    }
    message ??= fields.values.isNotEmpty ? fields.values.first : null;
    message ??= switch (statusCode) {
      401 => 'انتهت الجلسة، يرجى تسجيل الدخول من جديد.',
      403 => 'ليس لديك صلاحية لهذه العملية.',
      404 => 'العنصر غير موجود.',
      _ => 'حدث خطأ غير متوقع، حاول مرة أخرى.',
    };
    return ApiException(message, statusCode: statusCode, fieldErrors: fields);
  }

  static String? _firstText(Object? value) {
    if (value is String) return value;
    if (value is List && value.isNotEmpty) return _firstText(value.first);
    if (value is Map && value.isNotEmpty) return _firstText(value.values.first);
    return null;
  }

  @override
  String toString() => message;
}

/// Runs [request] and converts Dio failures into [ApiException].
Future<T> guardApi<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (error) {
    throw ApiException.fromDio(error);
  }
}
