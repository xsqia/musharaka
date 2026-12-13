from django.core.management.base import BaseCommand

from apps.medications.services import expire_donations


class Command(BaseCommand):
    help = "Mark expired medication donations (schedule daily, e.g. from n8n or cron)."

    def handle(self, *args, **options):
        count = expire_donations()
        self.stdout.write(self.style.SUCCESS(f"Expired {count} donation(s)."))
