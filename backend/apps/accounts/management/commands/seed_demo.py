"""Create categories and one demo account per role (development only).

All demo accounts share the password in ``DEMO_PASSWORD`` (default below).
"""

import os

from django.conf import settings
from django.core.management.base import BaseCommand, CommandError
from django.db import transaction

from apps.accounts.models import OrganizationProfile, PharmacyProfile, User
from apps.resources.models import Category
from common.geo import make_point

DEMO_PASSWORD = os.environ.get("DEMO_PASSWORD", "Musharaka@2026")

CATEGORIES = [
    ("ملابس", "checkroom", False),
    ("طعام", "restaurant", False),
    ("أثاث", "chair", False),
    ("كتب وقرطاسية", "menu_book", False),
    ("ألعاب أطفال", "toys", False),
    ("أجهزة طبية", "medical_services", True),
]

ACCOUNTS = [
    ("admin@musharaka.test", "مدير", "المنصة", User.Role.ADMIN, None),
    ("individual@musharaka.test", "سارة", "أحمد", User.Role.INDIVIDUAL, None),
    ("donor@musharaka.test", "خالد", "محمد", User.Role.INDIVIDUAL, None),
    ("pharmacy@musharaka.test", "أحمد", "الصيدلاني", User.Role.PHARMACY, ("صيدلية الشفاء", "PH-DEMO-1")),
    ("charity@musharaka.test", "ليلى", "حسن", User.Role.ORGANIZATION, ("جمعية الخير", "ORG-DEMO-1")),
]


class Command(BaseCommand):
    help = "Seed categories and demo accounts for local development."

    @transaction.atomic
    def handle(self, *args, **options):
        if not settings.DEBUG and "DEMO_PASSWORD" not in os.environ:
            raise CommandError("Set DEMO_PASSWORD before seeding demo accounts outside development.")
        for name, icon, review in CATEGORIES:
            Category.objects.get_or_create(name=name, defaults={"icon": icon, "requires_review": review})

        base = make_point(33.5138, 36.2765)  # Damascus
        for index, (email, first, last, role, org) in enumerate(ACCOUNTS):
            if User.objects.filter(email=email).exists():
                continue
            user = User.objects.create_user(
                email=email,
                password=DEMO_PASSWORD,
                first_name=first,
                last_name=last,
                role=role,
                is_verified=True,
                is_staff=role == User.Role.ADMIN,
                is_superuser=role == User.Role.ADMIN,
                location=make_point(base.y + index * 0.004, base.x + index * 0.004),
                address="دمشق",
            )
            if role == User.Role.PHARMACY:
                PharmacyProfile.objects.create(
                    user=user, pharmacy_name=org[0], license_number=org[1], working_hours="9:00 - 22:00"
                )
            elif role == User.Role.ORGANIZATION:
                OrganizationProfile.objects.create(user=user, name=org[0], license_number=org[1])
        self.stdout.write(self.style.SUCCESS("Demo data ready."))
