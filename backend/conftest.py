"""Shared pytest fixtures: users of every role and authenticated API clients."""

import itertools
from datetime import timedelta

import pytest
from django.utils import timezone
from rest_framework.test import APIClient

from apps.accounts.models import OrganizationProfile, PharmacyProfile, User
from apps.resources.models import Category
from common.geo import make_point

# Damascus city centre and a point ~2 km away.
DAMASCUS = make_point(33.5138, 36.2765)
NEARBY = make_point(33.5300, 36.2900)
FAR_AWAY = make_point(36.2021, 37.1343)  # Aleppo

_counter = itertools.count(1)


@pytest.fixture(autouse=True)
def _fast_settings(settings, tmp_path):
    settings.PASSWORD_HASHERS = ["django.contrib.auth.hashers.MD5PasswordHasher"]
    settings.MEDIA_ROOT = tmp_path
    settings.CHANNEL_LAYERS = {"default": {"BACKEND": "channels.layers.InMemoryChannelLayer"}}
    settings.REST_FRAMEWORK = {**settings.REST_FRAMEWORK, "DEFAULT_THROTTLE_RATES": {"auth": "1000/min"}}


@pytest.fixture
def make_user(db):
    def _make(role=User.Role.INDIVIDUAL, verified=True, location=DAMASCUS, **extra):
        n = next(_counter)
        user = User.objects.create_user(
            email=f"user{n}@test.local",
            password="Str0ng-pass!",
            first_name=f"User{n}",
            role=role,
            is_verified=verified,
            location=location,
            **extra,
        )
        if role == User.Role.PHARMACY:
            PharmacyProfile.objects.create(user=user, pharmacy_name=f"صيدلية {n}", license_number=f"PH-{n}")
        if role == User.Role.ORGANIZATION:
            OrganizationProfile.objects.create(user=user, name=f"جمعية {n}", license_number=f"ORG-{n}")
        return user

    return _make


@pytest.fixture
def individual(make_user):
    return make_user()


@pytest.fixture
def other_individual(make_user):
    return make_user(location=NEARBY)


@pytest.fixture
def pharmacy(make_user):
    return make_user(role=User.Role.PHARMACY)


@pytest.fixture
def admin_user(make_user):
    return make_user(role=User.Role.ADMIN, is_staff=True)


@pytest.fixture
def category(db):
    return Category.objects.create(name="ملابس", icon="checkroom")


@pytest.fixture
def client_for():
    def _client(user=None):
        client = APIClient()
        if user is not None:
            client.force_authenticate(user)
        return client

    return _client


@pytest.fixture
def future_date():
    return timezone.localdate() + timedelta(days=180)
