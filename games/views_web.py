from django.shortcuts import render
from django.core.paginator import Paginator
from .models import Game, Genre


def index(request):
    """Главная страница - каталог игр"""
    # Получаем все активные игры
    games = Game.objects.filter(is_active=True).prefetch_related('genres')

    # Фильтры
    platform = request.GET.get('platform')
    genre = request.GET.get('genre')
    max_price = request.GET.get('max_price')
    search = request.GET.get('search')

    if platform:
        games = games.filter(platform=platform)
    if genre:
        games = games.filter(genres__id=genre)
    if max_price:
        games = games.filter(price__lte=max_price)
    if search:
        games = games.filter(title__icontains=search)

    # Пагинация
    paginator = Paginator(games, 12)  # 12 игр на страницу
    page_number = request.GET.get('page')
    page_obj = paginator.get_page(page_number)

    # Все жанры для фильтра
    genres = Genre.objects.all()

    context = {
        'games': page_obj,
        'genres': genres,
        'page_obj': page_obj,
        'is_paginated': page_obj.has_other_pages(),
    }

    return render(request, 'index.html', context)