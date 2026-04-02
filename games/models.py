from django.db import models
from django.core.validators import MinValueValidator, MaxValueValidator


class Developer(models.Model):
    """Разработчики игр"""
    name = models.CharField(max_length=200, unique=True, verbose_name="Название")
    country = models.CharField(max_length=100, verbose_name="Страна")
    founded_year = models.IntegerField(
        validators=[MinValueValidator(1950), MaxValueValidator(2026)],
        verbose_name="Год основания"
    )
    website = models.URLField(blank=True, verbose_name="Сайт")
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'developers'
        verbose_name = 'Разработчик'
        verbose_name_plural = 'Разработчики'
        ordering = ['name']

    def __str__(self):
        return self.name


class Genre(models.Model):
    """Жанры игр"""
    name = models.CharField(max_length=100, unique=True, verbose_name="Название")
    description = models.TextField(blank=True, verbose_name="Описание")

    class Meta:
        db_table = 'genres'
        verbose_name = 'Жанр'
        verbose_name_plural = 'Жанры'
        ordering = ['name']

    def __str__(self):
        return self.name


class Game(models.Model):
    """Видеоигры"""
    title = models.CharField(max_length=255, verbose_name="Название")
    description = models.TextField(verbose_name="Описание")
    price = models.DecimalField(
        max_digits=10,
        decimal_places=2,
        validators=[MinValueValidator(0)],
        verbose_name="Цена"
    )
    release_date = models.DateField(verbose_name="Дата выхода")
    developer = models.ForeignKey(
        Developer,
        on_delete=models.PROTECT,
        related_name='games',
        verbose_name="Разработчик"
    )
    genres = models.ManyToManyField(
        Genre,
        related_name='games',
        verbose_name="Жанры"
    )
    platform_choices = [
        ('pc', 'PC'),
        ('ps5', 'PlayStation 5'),
        ('xbox', 'Xbox Series X/S'),
        ('switch', 'Nintendo Switch'),
    ]
    platform = models.CharField(
        max_length=20,
        choices=platform_choices,
        verbose_name="Платформа"
    )
    age_rating = models.IntegerField(
        validators=[MinValueValidator(0), MaxValueValidator(18)],
        verbose_name="Возрастной рейтинг"
    )
    stock_quantity = models.IntegerField(
        default=0,
        validators=[MinValueValidator(0)],
        verbose_name="Количество на складе"
    )
    is_active = models.BooleanField(default=True, verbose_name="Активна")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = 'games'
        verbose_name = 'Игра'
        verbose_name_plural = 'Игры'
        ordering = ['-release_date']

    def __str__(self):
        return self.title