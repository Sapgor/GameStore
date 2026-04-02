from django.shortcuts import render, redirect, get_object_or_404
from django.contrib.auth.decorators import login_required
from django.contrib import messages
from django.db import connection
from .models import Cart, CartItem
from games.models import Game
from orders.models import Order


@login_required
def cart_view(request):
    """Просмотр корзины"""
    cart, created = Cart.objects.get_or_create(user=request.user)

    context = {
        'cart': cart,
        'items': cart.items.select_related('game').all(),
    }

    return render(request, 'cart/cart.html', context)


@login_required
def add_to_cart(request, game_id):
    """Добавить игру в корзину"""
    game = get_object_or_404(Game, id=game_id)

    if game.stock_quantity <= 0:
        messages.error(request, f'Игра "{game.title}" отсутствует на складе')
        return redirect('home')

    cart, created = Cart.objects.get_or_create(user=request.user)

    cart_item, created = CartItem.objects.get_or_create(
        cart=cart,
        game=game,
        defaults={'quantity': 1}
    )

    if not created:
        cart_item.quantity += 1
        cart_item.save()
        messages.success(request, f'Количество "{game.title}" увеличено до {cart_item.quantity}')
    else:
        messages.success(request, f'"{game.title}" добавлена в корзину')

    return redirect('cart')


@login_required
def update_cart_item(request, item_id):
    """Обновить количество товара в корзине"""
    cart_item = get_object_or_404(CartItem, id=item_id, cart__user=request.user)

    if request.method == 'POST':
        quantity = int(request.POST.get('quantity', 1))

        if quantity <= 0:
            cart_item.delete()
            messages.success(request, 'Товар удалён из корзины')
        else:
            if quantity > cart_item.game.stock_quantity:
                messages.error(request, f'Недостаточно товара на складе. Доступно: {cart_item.game.stock_quantity}')
            else:
                cart_item.quantity = quantity
                cart_item.save()
                messages.success(request, 'Корзина обновлена')

    return redirect('cart')


@login_required
def remove_from_cart(request, item_id):
    """Удалить товар из корзины"""
    cart_item = get_object_or_404(CartItem, id=item_id, cart__user=request.user)
    game_title = cart_item.game.title
    cart_item.delete()

    messages.success(request, f'"{game_title}" удалена из корзины')
    return redirect('cart')


@login_required
def clear_cart(request):
    """Очистить корзину"""
    cart, created = Cart.objects.get_or_create(user=request.user)
    cart.items.all().delete()

    messages.info(request, 'Корзина очищена')
    return redirect('cart')


@login_required
def checkout_view(request):
    """Оформление заказа"""
    cart, created = Cart.objects.get_or_create(user=request.user)

    if cart.total_items == 0:
        messages.warning(request, 'Корзина пуста')
        return redirect('cart')

    if request.method == 'POST':
        payment_method = request.POST.get('payment_method', 'card')

        try:
            with connection.cursor() as cursor:
                # Вызов хранимой процедуры с транзакцией
                cursor.execute(
                    "CALL place_order_from_cart(%s, %s, NULL, NULL, NULL)",
                    [request.user.id, payment_method]
                )

                # Получение информации о последнем созданном заказе
                cursor.execute("""
                    SELECT id, total_amount 
                    FROM orders 
                    WHERE user_id = %s 
                    ORDER BY created_at DESC 
                    LIMIT 1
                """, [request.user.id])

                result = cursor.fetchone()
                order_id = result[0]
                total_amount = result[1]

                messages.success(
                    request,
                    f'Заказ #{order_id} успешно оформлен! Сумма: ₽{total_amount}'
                )
                return redirect('order_detail', order_id=order_id)

        except Exception as e:
            error_msg = str(e)
            if 'insufficient_stock' in error_msg:
                messages.error(request, 'Недостаточно товара на складе. Проверьте наличие.')
            else:
                messages.error(request, f'Ошибка оформления заказа: {error_msg}')
            return redirect('cart')

    context = {
        'cart': cart,
        'items': cart.items.select_related('game').all(),
    }

    return render(request, 'cart/checkout.html', context)


@login_required
def order_detail_view(request, order_id):
    order = get_object_or_404(Order, id=order_id, user=request.user)
    items = order.items.select_related('game').all()

    for item in items:
        item.item_total = item.quantity * item.price_at_purchase

    context = {
        'order': order,
        'items': items,
    }

    return render(request, 'cart/order_detail.html', context)


@login_required
def orders_view(request):
    orders = Order.objects.filter(user=request.user).order_by('-created_at')

    context = {
        'orders': orders,
    }

    return render(request, 'cart/orders.html', context)