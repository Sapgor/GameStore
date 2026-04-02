-- ========================================
-- ПРОЦЕДУРА ОФОРМЛЕНИЯ ЗАКАЗА (БЕЗ ЯВНЫХ ТРАНЗАКЦИЙ)
-- ========================================

CREATE OR REPLACE PROCEDURE place_order_from_cart(
    IN p_user_id INTEGER,
    IN p_payment_method VARCHAR(50),
    OUT p_order_id INTEGER,
    OUT p_success BOOLEAN,
    OUT p_message TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_cart_exists BOOLEAN;
    v_cart_item RECORD;
    v_total_amount NUMERIC(12, 2) := 0;
    v_order_item_id INTEGER;
    v_stock_check RECORD;
    v_card_last_four VARCHAR(4);
BEGIN
    -- Проверка существования корзины
    SELECT EXISTS(SELECT 1 FROM cart WHERE user_id = p_user_id) INTO v_cart_exists;

    IF NOT v_cart_exists THEN
        p_success := FALSE;
        p_message := 'error: cart_not_found';
        RETURN;
    END IF;

    -- Проверка наличия товаров на складе
    FOR v_stock_check IN
        SELECT
            ci.game_id,
            g.title,
            ci.quantity AS cart_quantity,
            g.stock_quantity AS available_quantity
        FROM cart_items ci
        JOIN games g ON ci.game_id = g.id
        WHERE ci.cart_id = (SELECT id FROM cart WHERE user_id = p_user_id)
    LOOP
        IF v_stock_check.cart_quantity > v_stock_check.available_quantity THEN
            p_success := FALSE;
            p_message := 'error: insufficient_stock for game "' || v_stock_check.title ||
                         '". Available: ' || v_stock_check.available_quantity ||
                         ', Requested: ' || v_stock_check.cart_quantity;
            RETURN;
        END IF;
    END LOOP;

    -- Создание заказа
    INSERT INTO orders (user_id, status, total_amount, created_at, updated_at, paid_at)
    VALUES (p_user_id, 'pending', 0, NOW(), NOW(), NULL)
    RETURNING id INTO p_order_id;

    -- Добавление элементов заказа и расчёт суммы
    FOR v_cart_item IN
        SELECT
            ci.game_id,
            ci.quantity,
            g.price,
            g.title
        FROM cart_items ci
        JOIN games g ON ci.game_id = g.id
        WHERE ci.cart_id = (SELECT id FROM cart WHERE user_id = p_user_id)
    LOOP
        -- Добавление элемента заказа
        INSERT INTO order_items (order_id, game_id, quantity, price_at_purchase)
        VALUES (p_order_id, v_cart_item.game_id, v_cart_item.quantity, v_cart_item.price)
        RETURNING id INTO v_order_item_id;

        -- Накопление суммы
        v_total_amount := v_total_amount + (v_cart_item.quantity * v_cart_item.price);

        -- Уменьшение остатков на складе
        UPDATE games
        SET stock_quantity = stock_quantity - v_cart_item.quantity,
            updated_at = NOW()
        WHERE id = v_cart_item.game_id;

        -- Логирование изменения остатков
        INSERT INTO audit_log (user_id, action, table_name, record_id, old_values, new_values, ip_address, user_agent, created_at)
        VALUES (
            p_user_id,
            'update',
            'games',
            v_cart_item.game_id,
            jsonb_build_object('stock_quantity',
                (SELECT stock_quantity + v_cart_item.quantity FROM games WHERE id = v_cart_item.game_id)),
            jsonb_build_object('stock_quantity',
                (SELECT stock_quantity FROM games WHERE id = v_cart_item.game_id)),
            NULL,
            'procedure:place_order_from_cart',
            NOW()
        );
    END LOOP;

    -- Обновление итоговой суммы заказа
    UPDATE orders
    SET total_amount = v_total_amount,
        updated_at = NOW()
    WHERE id = p_order_id;

    -- Определение card_last_four в зависимости от способа оплаты
    IF p_payment_method = 'card' THEN
        v_card_last_four := '0000';  -- Заглушка для карты
    ELSIF p_payment_method = 'online' THEN
        v_card_last_four := 'ONLN';  -- Заглушка для онлайн-оплаты
    ELSE
        v_card_last_four := 'CASH';  -- Заглушка для наличных
    END IF;

    -- Создание записи платежа
    INSERT INTO payments (
        order_id,
        amount,
        payment_method,
        payment_status,
        transaction_id,
        card_last_four,
        created_at,
        updated_at
    )
    VALUES (
        p_order_id,
        v_total_amount,
        p_payment_method,
        'pending',
        'TXN_' || p_order_id || '_' || EXTRACT(EPOCH FROM NOW())::TEXT,
        v_card_last_four,
        NOW(),
        NOW()
    );

    -- Очистка корзины
    DELETE FROM cart_items WHERE cart_id = (SELECT id FROM cart WHERE user_id = p_user_id);

    -- Логирование создания заказа
    INSERT INTO audit_log (user_id, action, table_name, record_id, old_values, new_values, ip_address, user_agent, created_at)
    VALUES (
        p_user_id,
        'create',
        'orders',
        p_order_id,
        NULL,
        jsonb_build_object(
            'total_amount', v_total_amount,
            'payment_method', p_payment_method,
            'items_count', (SELECT COUNT(*) FROM order_items WHERE order_id = p_order_id)
        ),
        NULL,
        'procedure:place_order_from_cart',
        NOW()
    );

    p_success := TRUE;
    p_message := 'success: order_created order_id=' || p_order_id || ' total=' || v_total_amount;

EXCEPTION
    WHEN OTHERS THEN
        p_success := FALSE;
        p_message := 'error: ' || SQLERRM;
        RAISE;
END;
$$;