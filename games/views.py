from rest_framework import viewsets, permissions, filters
from django_filters.rest_framework import DjangoFilterBackend
from .models import Game, Genre, Developer
from .serializers import GameSerializer, GenreSerializer, DeveloperSerializer


class DeveloperViewSet(viewsets.ReadOnlyModelViewSet):
    """Просмотр разработчиков (только чтение)"""
    queryset = Developer.objects.all()
    serializer_class = DeveloperSerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends = [filters.SearchFilter, filters.OrderingFilter]
    search_fields = ['name', 'country']
    ordering_fields = ['name', 'founded_year']


class GenreViewSet(viewsets.ReadOnlyModelViewSet):
    """Просмотр жанров (только чтение)"""
    queryset = Genre.objects.all()
    serializer_class = GenreSerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends = [filters.SearchFilter]
    search_fields = ['name']


class GameViewSet(viewsets.ReadOnlyModelViewSet):
    """Просмотр игр (только чтение для покупателей)"""
    queryset = Game.objects.filter(is_active=True)
    serializer_class = GameSerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['platform', 'age_rating', 'developer']
    search_fields = ['title', 'description']
    ordering_fields = ['title', 'price', 'release_date']
    ordering = ['-release_date']

    def get_queryset(self):
        queryset = Game.objects.filter(is_active=True)

        # Фильтр по жанру
        genre_id = self.request.query_params.get('genre')
        if genre_id:
            queryset = queryset.filter(genres__id=genre_id)

        # Фильтр по цене (мин/макс)
        min_price = self.request.query_params.get('min_price')
        max_price = self.request.query_params.get('max_price')
        if min_price:
            queryset = queryset.filter(price__gte=min_price)
        if max_price:
            queryset = queryset.filter(price__lte=max_price)

        return queryset