from rest_framework import serializers
from games.models import Game
from .models import Order, OrderItem
from games.serializers import GameSerializer


class OrderItemSerializer(serializers.ModelSerializer):
    game = GameSerializer(read_only=True)
    game_id = serializers.PrimaryKeyRelatedField(
        queryset=Game.objects.all(),
        source='game',
        write_only=True
    )

    class Meta:
        model = OrderItem
        fields = ['id', 'game', 'game_id', 'quantity', 'price_at_purchase']

    def validate_quantity(self, value):
        if value <= 0:
            raise serializers.ValidationError("Количество должно быть больше 0")
        return value


class OrderSerializer(serializers.ModelSerializer):
    items = OrderItemSerializer(many=True, read_only=True)
    total_items = serializers.SerializerMethodField()

    class Meta:
        model = Order
        fields = [
            'id', 'user', 'status', 'total_amount',
            'items', 'total_items', 'created_at', 'updated_at', 'paid_at'
        ]
        read_only_fields = ['user', 'total_amount', 'created_at', 'updated_at', 'paid_at']

    def get_total_items(self, obj):
        return obj.items.count()


class OrderCreateSerializer(serializers.ModelSerializer):
    items = OrderItemSerializer(many=True, write_only=True)

    class Meta:
        model = Order
        fields = ['items']

    def create(self, validated_data):
        items_data = validated_data.pop('items')
        user = self.context['request'].user

        # Рассчитываем общую сумму
        total_amount = sum(
            item['quantity'] * item['price_at_purchase']
            for item in items_data
        )

        # Создаём заказ
        order = Order.objects.create(
            user=user,
            total_amount=total_amount,
            status='pending'
        )

        # Создаём элементы заказа
        for item_data in items_data:
            OrderItem.objects.create(order=order, **item_data)

        return order