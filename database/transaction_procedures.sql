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
BEGIN
    BEGIN
        SELECT EXISTS(SELECT 1 FROM cart WHERE user_id = p_user_id) INTO v_cart_exists;

        IF NOT v_cart_exists THEN
            p_success := FALSE;
            p_message := 'error: cart_not_found';
            RETURN;
        END IF;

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

        INSERT INTO orders (user_id, status, total_amount, created_at, updated_at, paid_at)
        VALUES (p_user_id, 'pending', 0, NOW(), NOW(), NULL)
        RETURNING id INTO p_order_id;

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
            INSERT INTO order_items (order_id, game_id, quantity, price_at_purchase)
            VALUES (p_order_id, v_cart_item.game_id, v_cart_item.quantity, v_cart_item.price)
            RETURNING id INTO v_order_item_id;

            v_total_amount := v_total_amount + (v_cart_item.quantity * v_cart_item.price);

            UPDATE games
            SET stock_quantity = stock_quantity - v_cart_item.quantity,
                updated_at = NOW()
            WHERE id = v_cart_item.game_id;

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

        UPDATE orders
        SET total_amount = v_total_amount,
            updated_at = NOW()
        WHERE id = p_order_id;

        INSERT INTO payments (order_id, amount, payment_method, payment_status, transaction_id, created_at, updated_at)
        VALUES (p_order_id, v_total_amount, p_payment_method, 'pending',
                'TXN_' || p_order_id || '_' || EXTRACT(EPOCH FROM NOW())::TEXT, NOW(), NOW());

        DELETE FROM cart_items WHERE cart_id = (SELECT id FROM cart WHERE user_id = p_user_id);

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

        COMMIT;

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_success := FALSE;
            p_message := 'error: ' || SQLERRM;
            RAISE;
    END;
END;
$$;

CREATE OR REPLACE PROCEDURE cancel_order_with_refund(
    IN p_order_id INTEGER,
    OUT p_success BOOLEAN,
    OUT p_message TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_status VARCHAR(20);
    v_order_item RECORD;
BEGIN
    BEGIN
        SELECT status INTO v_order_status
        FROM orders
        WHERE id = p_order_id;

        IF NOT FOUND THEN
            p_success := FALSE;
            p_message := 'error: order_not_found';
            RETURN;
        END IF;

        IF v_order_status = 'cancelled' THEN
            p_success := FALSE;
            p_message := 'error: order_already_cancelled';
            RETURN;
        END IF;

        IF v_order_status = 'shipped' THEN
            p_success := FALSE;
            p_message := 'error: order_already_shipped';
            RETURN;
        END IF;

        FOR v_order_item IN
            SELECT oi.game_id, oi.quantity, g.title
            FROM order_items oi
            JOIN games g ON oi.game_id = g.id
            WHERE oi.order_id = p_order_id
        LOOP
            UPDATE games
            SET stock_quantity = stock_quantity + v_order_item.quantity,
                updated_at = NOW()
            WHERE id = v_order_item.game_id;

            INSERT INTO audit_log (user_id, action, table_name, record_id, old_values, new_values, ip_address, user_agent, created_at)
            VALUES (
                NULL,
                'update',
                'games',
                v_order_item.game_id,
                jsonb_build_object('stock_quantity',
                    (SELECT stock_quantity - v_order_item.quantity FROM games WHERE id = v_order_item.game_id)),
                jsonb_build_object('stock_quantity',
                    (SELECT stock_quantity FROM games WHERE id = v_order_item.game_id)),
                NULL,
                'procedure:cancel_order_with_refund',
                NOW()
            );
        END LOOP;

        UPDATE orders
        SET status = 'cancelled',
            updated_at = NOW()
        WHERE id = p_order_id;

        UPDATE payments
        SET payment_status = 'refunded',
            updated_at = NOW()
        WHERE order_id = p_order_id;

        INSERT INTO audit_log (user_id, action, table_name, record_id, old_values, new_values, ip_address, user_agent, created_at)
        VALUES (
            NULL,
            'update',
            'orders',
            p_order_id,
            jsonb_build_object('status', v_order_status),
            jsonb_build_object('status', 'cancelled'),
            NULL,
            'procedure:cancel_order_with_refund',
            NOW()
        );

        p_success := TRUE;
        p_message := 'success: order_cancelled order_id=' || p_order_id;

        COMMIT;

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_success := FALSE;
            p_message := 'error: ' || SQLERRM;
            RAISE;
    END;
END;
$$;

CREATE OR REPLACE PROCEDURE process_payment(
    IN p_order_id INTEGER,
    IN p_transaction_id VARCHAR(100),
    OUT p_success BOOLEAN,
    OUT p_message TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_status VARCHAR(20);
    v_order_total NUMERIC(12, 2);
BEGIN
    BEGIN
        SELECT status, total_amount INTO v_order_status, v_order_total
        FROM orders
        WHERE id = p_order_id;

        IF NOT FOUND THEN
            p_success := FALSE;
            p_message := 'error: order_not_found';
            RETURN;
        END IF;

        IF v_order_status != 'pending' THEN
            p_success := FALSE;
            p_message := 'error: order_not_pending status=' || v_order_status;
            RETURN;
        END IF;

        UPDATE payments
        SET payment_status = 'completed',
            transaction_id = p_transaction_id,
            updated_at = NOW()
        WHERE order_id = p_order_id
          AND payment_status = 'pending';

        IF NOT FOUND THEN
            p_success := FALSE;
            p_message := 'error: payment_not_found_or_already_processed';
            RETURN;
        END IF;

        UPDATE orders
        SET status = 'paid',
            paid_at = NOW(),
            updated_at = NOW()
        WHERE id = p_order_id;

        INSERT INTO audit_log (user_id, action, table_name, record_id, old_values, new_values, ip_address, user_agent, created_at)
        VALUES (
            NULL,
            'update',
            'orders',
            p_order_id,
            jsonb_build_object('status', 'pending'),
            jsonb_build_object('status', 'paid', 'paid_at', NOW()),
            NULL,
            'procedure:process_payment',
            NOW()
        );

        p_success := TRUE;
        p_message := 'success: payment_processed order_id=' || p_order_id || ' amount=' || v_order_total;

        COMMIT;

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_success := FALSE;
            p_message := 'error: ' || SQLERRM;
            RAISE;
    END;
END;
$$;