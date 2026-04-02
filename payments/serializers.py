from rest_framework import serializers
from .models import Payment


class PaymentSerializer(serializers.ModelSerializer):
    class Meta:
        model = Payment
        fields = [
            'id', 'order', 'amount', 'payment_method',
            'payment_status', 'transaction_id', 'card_last_four',
            'created_at', 'updated_at'
        ]
        read_only_fields = ['created_at', 'updated_at']