from .models import AuditLog


def log_action(actor, action, target, **details):
    return AuditLog.objects.create(
        actor=actor if actor and actor.is_authenticated else None,
        action=action,
        target_type=target._meta.model_name,
        target_id=target.pk,
        details=details,
    )
