from django.contrib import admin
from .models import Game, Genre, Developer


@admin.register(Developer)
class DeveloperAdmin(admin.ModelAdmin):
    list_display = ['name', 'country', 'founded_year']
    search_fields = ['name', 'country']
    list_filter = ['country']


@admin.register(Genre)
class GenreAdmin(admin.ModelAdmin):
    list_display = ['name']
    search_fields = ['name']


@admin.register(Game)
class GameAdmin(admin.ModelAdmin):
    list_display = ['title', 'price', 'developer', 'platform', 'stock_quantity', 'is_active']
    list_filter = ['platform', 'is_active', 'developer', 'genres']
    search_fields = ['title', 'description']
    filter_horizontal = ['genres']
    readonly_fields = ['created_at', 'updated_at']