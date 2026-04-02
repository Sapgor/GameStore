CREATE OR REPLACE FUNCTION log_game_changes()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND (
        OLD.title IS DISTINCT FROM NEW.title OR
        OLD.price IS DISTINCT FROM NEW.price OR
        OLD.stock_quantity IS DISTINCT FROM NEW.stock_quantity OR
        OLD.is_active IS DISTINCT FROM NEW.is_active
    ) THEN
        INSERT INTO audit_log (
            user_id,
            action,
            table_name,
            record_id,
            old_values,
            new_values,
            ip_address,
            user_agent,
            created_at
        )
        VALUES (
            NULL,
            'update',
            'games',
            NEW.id,
            jsonb_build_object(
                'title', OLD.title,
                'price', OLD.price,
                'stock_quantity', OLD.stock_quantity,
                'is_active', OLD.is_active
            ),
            jsonb_build_object(
                'title', NEW.title,
                'price', NEW.price,
                'stock_quantity', NEW.stock_quantity,
                'is_active', NEW.is_active
            ),
            NULL,
            'trigger:log_game_changes',
            NOW()
        );
        RETURN NEW;

    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO audit_log (
            user_id,
            action,
            table_name,
            record_id,
            old_values,
            new_values,
            ip_address,
            user_agent,
            created_at
        )
        VALUES (
            NULL,
            'delete',
            'games',
            OLD.id,
            jsonb_build_object(
                'title', OLD.title,
                'price', OLD.price,
                'stock_quantity', OLD.stock_quantity,
                'is_active', OLD.is_active
            ),
            NULL,
            NULL,
            'trigger:log_game_changes',
            NOW()
        );
        RETURN OLD;

    ELSIF TG_OP = 'INSERT' THEN
        INSERT INTO audit_log (
            user_id,
            action,
            table_name,
            record_id,
            old_values,
            new_values,
            ip_address,
            user_agent,
            created_at
        )
        VALUES (
            NULL,
            'create',
            'games',
            NEW.id,
            NULL,
            jsonb_build_object(
                'title', NEW.title,
                'price', NEW.price,
                'stock_quantity', NEW.stock_quantity,
                'is_active', NEW.is_active
            ),
            NULL,
            'trigger:log_game_changes',
            NOW()
        );
        RETURN NEW;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_audit_game_changes
    AFTER INSERT OR UPDATE OR DELETE ON games
    FOR EACH ROW
    EXECUTE FUNCTION log_game_changes();

CREATE OR REPLACE FUNCTION prevent_delete_paid_orders()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.status = 'paid' OR OLD.status = 'shipped' THEN
        RAISE EXCEPTION 'Нельзя удалить оплаченный или отправленный заказ (ID: %, статус: %)',
            OLD.id, OLD.status;
    END IF;

    INSERT INTO audit_log (
        user_id,
        action,
        table_name,
        record_id,
        old_values,
        new_values,
        ip_address,
        user_agent,
        created_at
    )
    VALUES (
        NULL,
        'delete',
        'orders',
        OLD.id,
        jsonb_build_object(
            'status', OLD.status,
            'total_amount', OLD.total_amount,
            'user_id', OLD.user_id
        ),
        NULL,
        NULL,
        'trigger:prevent_delete_paid_orders',
        NOW()
    );

    RETURN OLD;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_prevent_delete_paid_orders
    BEFORE DELETE ON orders
    FOR EACH ROW
    EXECUTE FUNCTION prevent_delete_paid_orders();

CREATE OR REPLACE FUNCTION update_order_total_on_item_change()
RETURNS TRIGGER AS $$
DECLARE
    v_order_id INTEGER;
    v_new_total NUMERIC(12, 2);
BEGIN
    IF TG_OP = 'INSERT' OR TG_OP = 'UPDATE' THEN
        v_order_id := NEW.order_id;
    ELSE
        v_order_id := OLD.order_id;
    END IF;

    SELECT COALESCE(SUM(quantity * price_at_purchase), 0)
    INTO v_new_total
    FROM order_items
    WHERE order_id = v_order_id;

    UPDATE orders
    SET total_amount = v_new_total,
        updated_at = NOW()
    WHERE id = v_order_id;

    IF TG_OP = 'INSERT' THEN
        INSERT INTO audit_log (
            user_id,
            action,
            table_name,
            record_id,
            old_values,
            new_values,
            ip_address,
            user_agent,
            created_at
        )
        VALUES (
            NULL,
            'create',
            'order_items',
            NEW.id,
            NULL,
            jsonb_build_object(
                'order_id', NEW.order_id,
                'game_id', NEW.game_id,
                'quantity', NEW.quantity,
                'price_at_purchase', NEW.price_at_purchase
            ),
            NULL,
            'trigger:update_order_total',
            NOW()
        );
    ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO audit_log (
            user_id,
            action,
            table_name,
            record_id,
            old_values,
            new_values,
            ip_address,
            user_agent,
            created_at
        )
        VALUES (
            NULL,
            'update',
            'order_items',
            NEW.id,
            jsonb_build_object(
                'quantity', OLD.quantity,
                'price_at_purchase', OLD.price_at_purchase
            ),
            jsonb_build_object(
                'quantity', NEW.quantity,
                'price_at_purchase', NEW.price_at_purchase
            ),
            NULL,
            'trigger:update_order_total',
            NOW()
        );
    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO audit_log (
            user_id,
            action,
            table_name,
            record_id,
            old_values,
            new_values,
            ip_address,
            user_agent,
            created_at
        )
        VALUES (
            NULL,
            'delete',
            'order_items',
            OLD.id,
            jsonb_build_object(
                'order_id', OLD.order_id,
                'game_id', OLD.game_id,
                'quantity', OLD.quantity,
                'price_at_purchase', OLD.price_at_purchase
            ),
            NULL,
            NULL,
            'trigger:update_order_total',
            NOW()
        );
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_order_total
    AFTER INSERT OR UPDATE OR DELETE ON order_items
    FOR EACH ROW
    EXECUTE FUNCTION update_order_total_on_item_change();

CREATE OR REPLACE VIEW view_sales_by_game AS
SELECT
    g.id AS game_id,
    g.title AS game_title,
    g.price AS current_price,
    d.name AS developer_name,
    STRING_AGG(DISTINCT gn.name, ', ') AS genres,
    COUNT(DISTINCT oi.id) AS total_items_sold,
    COUNT(DISTINCT o.id) AS total_orders,
    SUM(oi.quantity) AS total_quantity_sold,
    SUM(oi.quantity * oi.price_at_purchase) AS total_revenue,
    AVG(oi.price_at_purchase) AS avg_sale_price,
    g.stock_quantity AS current_stock,
    CASE
        WHEN g.stock_quantity = 0 THEN 'Нет в наличии'
        WHEN g.stock_quantity < 10 THEN 'Низкий остаток'
        WHEN g.stock_quantity < 50 THEN 'Средний остаток'
        ELSE 'Достаточно'
    END AS stock_status,
    g.is_active AS is_available
FROM games g
LEFT JOIN developers d ON g.developer_id = d.id
LEFT JOIN games_genres gg ON g.id = gg.game_id
LEFT JOIN genres gn ON gg.genre_id = gn.id
LEFT JOIN order_items oi ON g.id = oi.game_id
LEFT JOIN orders o ON oi.order_id = o.id AND o.status = 'paid'
GROUP BY g.id, g.title, g.price, d.name, g.stock_quantity, g.is_active
ORDER BY total_revenue DESC;

COMMENT ON VIEW view_sales_by_game IS 'Агрегированные продажи по играм с информацией о разработчике и жанрах';

CREATE OR REPLACE VIEW view_user_orders_summary AS
SELECT
    u.id AS user_id,
    u.username,
    u.email,
    COALESCE(r.name, 'customer') AS role,
    COUNT(DISTINCT o.id) AS total_orders,
    COUNT(DISTINCT CASE WHEN o.status = 'pending' THEN o.id END) AS pending_orders,
    COUNT(DISTINCT CASE WHEN o.status = 'paid' THEN o.id END) AS paid_orders,
    COUNT(DISTINCT CASE WHEN o.status = 'shipped' THEN o.id END) AS shipped_orders,
    COUNT(DISTINCT CASE WHEN o.status = 'cancelled' THEN o.id END) AS cancelled_orders,
    COALESCE(SUM(CASE WHEN o.status = 'paid' THEN o.total_amount END), 0) AS total_spent,
    COALESCE(AVG(CASE WHEN o.status = 'paid' THEN o.total_amount END), 0) AS avg_order_value,
    MAX(o.created_at) AS last_order_date,
    CASE
        WHEN COALESCE(SUM(CASE WHEN o.status = 'paid' THEN o.total_amount END), 0) >= 50000 THEN 'VIP'
        WHEN COALESCE(SUM(CASE WHEN o.status = 'paid' THEN o.total_amount END), 0) >= 20000 THEN 'Постоянный'
        WHEN COALESCE(SUM(CASE WHEN o.status = 'paid' THEN o.total_amount END), 0) >= 5000 THEN 'Активный'
        ELSE 'Новый'
    END AS customer_category,
    u.date_joined,
    u.last_login
FROM users u
LEFT JOIN roles r ON u.role_id = r.id
LEFT JOIN orders o ON u.id = o.user_id
GROUP BY u.id, u.username, u.email, r.name, u.date_joined, u.last_login
ORDER BY total_spent DESC;

COMMENT ON VIEW view_user_orders_summary IS 'Сводка заказов и покупательская активность пользователей';

CREATE OR REPLACE VIEW view_inventory_status AS
SELECT
    g.id AS game_id,
    g.title AS game_title,
    g.platform,
    g.age_rating,
    d.name AS developer_name,
    g.stock_quantity,
    g.price AS current_price,
    CASE
        WHEN g.stock_quantity = 0 THEN 'Нет в наличии ⚠️'
        WHEN g.stock_quantity <= 5 THEN 'Критически низкий 🔴'
        WHEN g.stock_quantity <= 15 THEN 'Низкий 🟡'
        WHEN g.stock_quantity <= 50 THEN 'Средний 🟢'
        ELSE 'Высокий ✅'
    END AS stock_level,
    COALESCE((
        SELECT SUM(oi.quantity)
        FROM order_items oi
        JOIN orders o ON oi.order_id = o.id
        WHERE oi.game_id = g.id
            AND o.status = 'paid'
            AND o.paid_at >= NOW() - INTERVAL '30 days'
    ), 0) AS sales_last_30_days,
    CASE
        WHEN g.created_at < NOW() - INTERVAL '30 days' THEN
            COALESCE((
                SELECT SUM(oi.quantity) * 1.0 / 30
                FROM order_items oi
                JOIN orders o ON oi.order_id = o.id
                WHERE oi.game_id = g.id
                    AND o.status = 'paid'
                    AND o.paid_at >= NOW() - INTERVAL '30 days'
            ), 0)
        ELSE NULL
    END AS avg_daily_sales,
    CASE
        WHEN g.stock_quantity > 0 AND (
            SELECT SUM(oi.quantity)
            FROM order_items oi
            JOIN orders o ON oi.order_id = o.id
            WHERE oi.game_id = g.id
                AND o.status = 'paid'
                AND o.paid_at >= NOW() - INTERVAL '30 days'
        ) > 0 THEN
            ROUND(g.stock_quantity::NUMERIC / (
                SELECT SUM(oi.quantity) * 1.0 / 30
                FROM order_items oi
                JOIN orders o ON oi.order_id = o.id
                WHERE oi.game_id = g.id
                    AND o.status = 'paid'
                    AND o.paid_at >= NOW() - INTERVAL '30 days'
            ), 0)
        ELSE NULL
    END AS days_until_sold_out,
    g.is_active,
    g.created_at,
    g.updated_at
FROM games g
JOIN developers d ON g.developer_id = d.id
WHERE g.is_active = TRUE
ORDER BY
    CASE
        WHEN g.stock_quantity = 0 THEN 1
        WHEN g.stock_quantity <= 5 THEN 2
        WHEN g.stock_quantity <= 15 THEN 3
        ELSE 4
    END,
    sales_last_30_days DESC;

COMMENT ON VIEW view_inventory_status IS 'Детальный статус склада с прогнозом распродажи';