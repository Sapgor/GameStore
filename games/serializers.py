from rest_framework import serializers
from .models import Game, Genre, Developer


class DeveloperSerializer(serializers.ModelSerializer):
    class Meta:
        model = Developer
        fields = ['id', 'name', 'country', 'founded_year', 'website', 'created_at']


class GenreSerializer(serializers.ModelSerializer):
    class Meta:
        model = Genre
        fields = ['id', 'name', 'description']


class GameSerializer(serializers.ModelSerializer):
    developer = DeveloperSerializer(read_only=True)
    developer_id = serializers.PrimaryKeyRelatedField(
        queryset=Developer.objects.all(),
        source='developer',
        write_only=True
    )
    genres = GenreSerializer(many=True, read_only=True)
    genres_ids = serializers.PrimaryKeyRelatedField(
        many=True,
        queryset=Genre.objects.all(),
        source='genres',
        write_only=True
    )

    class Meta:
        model = Game
        fields = [
            'id', 'title', 'description', 'price', 'release_date',
            'developer', 'developer_id', 'genres', 'genres_ids',
            'platform', 'age_rating', 'stock_quantity', 'is_active',
            'created_at', 'updated_at'
        ]
        read_only_fields = ['created_at', 'updated_at']