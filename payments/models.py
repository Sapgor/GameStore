from django.db import models
from django.core.validators import MinValueValidator
from orders.models import Order


class Payment(models.Model):
    """Платежи"""
    PAYMENT_METHOD_CHOICES = [
        ('card', 'Банковская карта'),
        ('cash', 'Наличные'),
        ('online', 'Онлайн-платёж'),
    ]

    PAYMENT_STATUS_CHOICES = [
        ('pending', 'В обработке'),
        ('completed', 'Завершён'),
        ('failed', 'Неудачный'),
        ('refunded', 'Возвращён'),
    ]

    order = models.OneToOneField(
        Order,
        on_delete=models.CASCADE,
        related_name='payment',
        verbose_name="Заказ"
    )
    amount = models.DecimalField(
        max_digits=12,
        decimal_places=2,
        validators=[MinValueValidator(0)],
        verbose_name="Сумма"
    )
    payment_method = models.CharField(
        max_length=20,
        choices=PAYMENT_METHOD_CHOICES,
        verbose_name="Способ оплаты"
    )
    payment_status = models.CharField(
        max_length=20,
        choices=PAYMENT_STATUS_CHOICES,
        default='pending',
        verbose_name="Статус платежа"
    )
    transaction_id = models.CharField(
        max_length=100,
        unique=True,
        blank=True,
        null=True,
        verbose_name="ID транзакции"
    )
    card_last_four = models.CharField(
        max_length=4,
        null=True,
        blank=True,
        verbose_name="Последние 4 цифры карты"
    )
    created_at = models.DateTimeField(auto_now_add=True, verbose_name="Дата создания")
    updated_at = models.DateTimeField(auto_now=True, verbose_name="Дата обновления")

    class Meta:
        db_table = 'payments'
        verbose_name = 'Платёж'
        verbose_name_plural = 'Платежи'
        ordering = ['-created_at']

    def __str__(self):
        return f"Платёж #{self.id} - {self.order}"