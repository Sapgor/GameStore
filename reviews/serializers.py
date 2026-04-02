from rest_framework import serializers
from games.models import Game
from .models import Review
from games.serializers import GameSerializer


class ReviewSerializer(serializers.ModelSerializer):
    user = serializers.StringRelatedField(read_only=True)
    game = GameSerializer(read_only=True)
    game_id = serializers.PrimaryKeyRelatedField(
        queryset=Game.objects.all(),
        source='game',
        write_only=True
    )
    rating_stars = serializers.CharField(source='get_rating_stars', read_only=True)

    class Meta:
        model = Review
        fields = [
            'id', 'user', 'game', 'game_id', 'rating',
            'rating_stars', 'comment', 'is_approved',
            'created_at', 'updated_at'
        ]
        read_only_fields = ['user', 'is_approved', 'created_at', 'updated_at']

    def create(self, validated_data):
        validated_data['user'] = self.context['request'].user
        return super().create(validated_data)