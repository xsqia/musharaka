import pytest

from apps.accounts.models import User
from apps.dashboard.models import AuditLog
from apps.notifications.models import Notification

pytestmark = pytest.mark.django_db


def test_admin_verifies_pharmacy(client_for, admin_user, make_user):
    pending = make_user(role=User.Role.PHARMACY, verified=False)
    client = client_for(admin_user)
    listing = client.get("/api/admin/users/", {"role": "pharmacy", "is_verified": False}).data
    assert [u["id"] for u in listing["results"]] == [pending.id]

    response = client.post(f"/api/admin/users/{pending.id}/verify/", {"approve": True})
    assert response.status_code == 200
    pending.refresh_from_db()
    assert pending.is_verified
    assert AuditLog.objects.filter(action="verify_user", target_id=pending.id).exists()
    assert Notification.objects.filter(user=pending, kind="verification").exists()


def test_suspend_and_activate(client_for, admin_user, individual):
    client = client_for(admin_user)
    client.post(f"/api/admin/users/{individual.id}/suspend/")
    individual.refresh_from_db()
    assert not individual.is_active
    client.post(f"/api/admin/users/{individual.id}/activate/")
    individual.refresh_from_db()
    assert individual.is_active
    assert client.post(f"/api/admin/users/{admin_user.id}/suspend/").status_code == 400


def test_non_admin_forbidden(client_for, individual, pharmacy):
    for user in (individual, pharmacy):
        assert client_for(user).get("/api/admin/stats/").status_code == 403
        assert client_for(user).get("/api/admin/users/").status_code == 403


def test_stats_and_audit_log(client_for, admin_user, individual, pharmacy):
    stats = client_for(admin_user).get("/api/admin/stats/").data
    assert stats["users"]["individual"] == 1
    assert stats["users"]["pharmacy"] == 1
    assert client_for(admin_user).get("/api/admin/audit-logs/").status_code == 200


def test_only_superadmin_creates_admins(client_for, admin_user, make_user):
    payload = {"email": "new@admin.local", "first_name": "مدير", "password": "Str0ng-pass!"}
    assert client_for(admin_user).post("/api/admin/admins/", payload).status_code == 403
    superadmin = make_user(role=User.Role.ADMIN, is_staff=True, is_superuser=True)
    created = client_for(superadmin).post("/api/admin/admins/", payload)
    assert created.status_code == 201
    assert created.data["role"] == "admin"
