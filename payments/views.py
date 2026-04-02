from rest_framework import viewsets, permissions
from .models import Payment
from .serializers import PaymentSerializer


class PaymentViewSet(viewsets.ReadOnlyModelViewSet):
    """Просмотр платежей (только чтение)"""
    serializer_class = PaymentSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user
        # Админы видят все платежи, остальные — только свои
        if user.role and user.role.name == 'admin':
            return Payment.objects.all()
        return Payment.objects.filter(order__user=user)