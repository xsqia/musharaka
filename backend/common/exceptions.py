from rest_framework.exceptions import APIException


class DomainError(APIException):
    """A request that breaks a business rule (wrong state, expired medicine...)."""

    status_code = 400
    default_detail = "لا يمكن تنفيذ هذه العملية في الحالة الحالية."
    default_code = "invalid_state"
