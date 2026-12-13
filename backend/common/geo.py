"""Geospatial helpers shared by every app that stores a location."""

import json

from django.conf import settings
from django.contrib.gis.db.models.functions import Distance
from django.contrib.gis.geos import Point
from django.contrib.gis.measure import D
from rest_framework import serializers
from rest_framework.exceptions import ValidationError


def make_point(lat, lng):
    """Build a WGS84 point. GEOS uses (x=longitude, y=latitude)."""
    return Point(float(lng), float(lat), srid=4326)


class LatLngField(serializers.Field):
    """Serialises a PostGIS point as ``{"lat": .., "lng": ..}``."""

    default_error_messages = {
        "invalid": 'يجب إرسال الموقع بالشكل {"lat": رقم, "lng": رقم}.',
        "range": "إحداثيات الموقع خارج النطاق المسموح.",
    }

    def to_representation(self, value):
        if value is None:
            return None
        return {"lat": round(value.y, 6), "lng": round(value.x, 6)}

    def to_internal_value(self, data):
        if isinstance(data, str):
            # Multipart forms (uploads with images) send the location as JSON text.
            try:
                data = json.loads(data)
            except ValueError:
                self.fail("invalid")
        if not isinstance(data, dict) or "lat" not in data or "lng" not in data:
            self.fail("invalid")
        try:
            lat, lng = float(data["lat"]), float(data["lng"])
        except (TypeError, ValueError):
            self.fail("invalid")
        if not (-90 <= lat <= 90 and -180 <= lng <= 180):
            self.fail("range")
        return make_point(lat, lng)


def parse_location_params(params, required=False):
    """Read ``lat``, ``lng`` and ``radius`` (km) from query params.

    Returns ``(point, radius_km)`` or ``(None, None)`` when no location is given.
    """
    lat, lng = params.get("lat"), params.get("lng")
    if lat in (None, "") or lng in (None, ""):
        if required:
            raise ValidationError({"location": "الموقع مطلوب (lat و lng)."})
        return None, None
    try:
        point = make_point(lat, lng)
        radius = float(params.get("radius") or settings.MUSHARAKA["DEFAULT_RADIUS_KM"])
    except (TypeError, ValueError) as exc:
        raise ValidationError({"location": "قيم الموقع أو نصف القطر غير صحيحة."}) from exc
    if radius <= 0:
        raise ValidationError({"radius": "نصف القطر يجب أن يكون أكبر من صفر."})
    radius = min(radius, settings.MUSHARAKA["MAX_RADIUS_KM"])
    return point, radius


def filter_nearby(queryset, point, radius_km, field="location"):
    """Keep rows within ``radius_km`` of ``point`` and order them by distance."""
    return (
        queryset.filter(**{f"{field}__dwithin": (point, D(km=radius_km))})
        .annotate(distance=Distance(field, point))
        .order_by("distance")
    )


def distance_km(obj):
    """Distance annotated by :func:`filter_nearby`, in km (or ``None``)."""
    distance = getattr(obj, "distance", None)
    return round(distance.km, 2) if distance is not None else None
