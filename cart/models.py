from django.db import models
from django.contrib.auth import get_user_model
from games.models import Game

User = get_user_model()

class Cart(models.Model):
    user = models.OneToOneField(
        User,
        on_delete=models.CASCADE,
        related_name='cart',
        verbose_name="Пользователь"
    )
    created_at = models.DateTimeField(auto_now_add=True, verbose_name="Создана")
    updated_at = models.DateTimeField(auto_now=True, verbose_name="Обновлена")

    class Meta:
        verbose_name = "Корзина"
        verbose_name_plural = "Корзины"
        db_table = 'cart'

    def __str__(self):
        return f"Корзина пользователя {self.user.username}"

    @property
    def total_items(self):
        """Общее количество товаров в корзине"""
        return sum(item.quantity for item in self.items.all())

    @property
    def total_price(self):
        """Общая стоимость товаров в корзине"""
        return sum(item.total_price for item in self.items.all())


class CartItem(models.Model):
    """Элемент корзины"""
    cart = models.ForeignKey(
        Cart,
        on_delete=models.CASCADE,
        related_name='items',
        verbose_name="Корзина"
    )
    game = models.ForeignKey(
        Game,
        on_delete=models.CASCADE,
        verbose_name="Игра"
    )
    quantity = models.PositiveIntegerField(default=1, verbose_name="Количество")
    added_at = models.DateTimeField(auto_now_add=True, verbose_name="Добавлен")

    class Meta:
        verbose_name = "Элемент корзины"
        verbose_name_plural = "Элементы корзины"
        db_table = 'cart_items'
        unique_together = ('cart', 'game')

    def __str__(self):
        return f"{self.game.title} x {self.quantity}"

    @property
    def total_price(self):
        """Стоимость этого элемента (цена × количество)"""
        return self.game.price * self.quantity