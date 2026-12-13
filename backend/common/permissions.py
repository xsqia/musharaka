"""Role based permissions used across the API."""

from rest_framework.permissions import SAFE_METHODS, BasePermission


def _role(user):
    return getattr(user, "role", None)


class IsAdminRole(BasePermission):
    message = "هذه العملية مخصصة لمدير المنصة."

    def has_permission(self, request, view):
        user = request.user
        return bool(user and user.is_authenticated and user.is_platform_admin)


class IsSuperAdmin(BasePermission):
    message = "هذه العملية مخصصة للمدير العام فقط."

    def has_permission(self, request, view):
        return bool(request.user and request.user.is_authenticated and request.user.is_superuser)


class IsVerifiedPharmacy(BasePermission):
    message = "هذه العملية مخصصة للصيدليات الموثّقة."

    def has_permission(self, request, view):
        user = request.user
        return bool(user and user.is_authenticated and _role(user) == "pharmacy" and user.is_verified)


class IsDonorOrBeneficiary(BasePermission):
    """Individuals and verified organizations (not pharmacies or admins)."""

    message = "هذه العملية متاحة للأفراد والجمعيات الموثّقة فقط."

    def has_permission(self, request, view):
        user = request.user
        if not (user and user.is_authenticated):
            return False
        if _role(user) == "individual":
            return True
        return _role(user) == "organization" and user.is_verified


class ReadOnlyOrAdmin(BasePermission):
    def has_permission(self, request, view):
        if request.method in SAFE_METHODS:
            return bool(request.user and request.user.is_authenticated)
        return IsAdminRole().has_permission(request, view)
