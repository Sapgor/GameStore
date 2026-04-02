from rest_framework import viewsets, permissions
from .models import AuditLog
from .serializers import AuditLogSerializer


class AuditLogViewSet(viewsets.ReadOnlyModelViewSet):
    """Просмотр журнала аудита (только для админов)"""
    serializer_class = AuditLogSerializer
    permission_classes = [permissions.IsAdminUser]

    def get_queryset(self):
        queryset = AuditLog.objects.all()

        # Фильтр по пользователю
        user_id = self.request.query_params.get('user')
        if user_id:
            queryset = queryset.filter(user_id=user_id)

        # Фильтр по таблице
        table = self.request.query_params.get('table')
        if table:
            queryset = queryset.filter(table_name=table)

        # Фильтр по дате (последние N дней)
        days = self.request.query_params.get('days')
        if days:
            from datetime import timedelta
            from django.utils import timezone
            date_from = timezone.now() - timedelta(days=int(days))
            queryset = queryset.filter(created_at__gte=date_from)

        return queryset.order_by('-created_at')