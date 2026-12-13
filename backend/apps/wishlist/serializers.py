from rest_framework import serializers

from .models import WishlistItem


class WishlistItemSerializer(serializers.ModelSerializer):
    category_name = serializers.CharField(source="category.name", read_only=True, default=None)

    class Meta:
        model = WishlistItem
        fields = ["id", "category", "category_name", "keyword", "radius_km", "is_active", "created_at"]
        read_only_fields = ["id", "created_at"]

    def validate(self, attrs):
        category = attrs.get("category", getattr(self.instance, "category", None))
        keyword = attrs.get("keyword", getattr(self.instance, "keyword", ""))
        if not category and not keyword:
            raise serializers.ValidationError("اختر تصنيفاً أو اكتب كلمة بحث على الأقل.")
        return attrs
