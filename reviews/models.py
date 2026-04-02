from django.db import models
from django.core.validators import MinValueValidator, MaxValueValidator
from users.models import CustomUser
from games.models import Game


class Review(models.Model):
    """Отзывы пользователей"""
    user = models.ForeignKey(
        CustomUser,
        on_delete=models.CASCADE,
        related_name='reviews',
        verbose_name="Пользователь"
    )
    game = models.ForeignKey(
        Game,
        on_delete=models.CASCADE,
        related_name='reviews',
        verbose_name="Игра"
    )
    rating = models.IntegerField(
        validators=[MinValueValidator(1), MaxValueValidator(5)],
        verbose_name="Рейтинг (1-5)"
    )
    comment = models.TextField(verbose_name="Комментарий")
    is_approved = models.BooleanField(default=False, verbose_name="Одобрено")
    created_at = models.DateTimeField(auto_now_add=True, verbose_name="Дата создания")
    updated_at = models.DateTimeField(auto_now=True, verbose_name="Дата обновления")

    class Meta:
        db_table = 'reviews'
        verbose_name = 'Отзыв'
        verbose_name_plural = 'Отзывы'
        ordering = ['-created_at']
        unique_together = ['user', 'game']  # Один пользователь может оставить только один отзыв на игру

    def __str__(self):
        return f"{self.user.username} - {self.game.title} ({self.rating}★)"

    @property
    def rating_stars(self):
        """Возвращает строку с звёздочками"""
        return '★' * self.rating + '☆' * (5 - self.rating)