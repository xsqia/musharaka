import 'dart:convert';

import 'package:latlong2/latlong.dart';

LatLng? latLngFromJson(Object? json) {
  if (json is! Map) return null;
  return LatLng((json['lat'] as num).toDouble(), (json['lng'] as num).toDouble());
}

Map<String, double> latLngToJson(LatLng point) => {'lat': point.latitude, 'lng': point.longitude};

/// Multipart forms can only carry strings, so the location travels as JSON text.
String latLngToJsonString(LatLng point) => jsonEncode(latLngToJson(point));

DateTime? dateFromJson(Object? value) => value is String ? DateTime.tryParse(value)?.toLocal() : null;

String dateToJson(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

double? toDouble(Object? value) => value is num ? value.toDouble() : null;
