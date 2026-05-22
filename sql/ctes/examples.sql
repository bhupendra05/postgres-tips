-- ============================================================
-- PostgreSQL CTEs (Common Table Expressions) — Complete Guide
-- ============================================================
-- CTEs make complex queries readable. Use WITH clause.
-- In PG 12+, CTEs are inlined by default (optimizer can push filters down).
-- Use MATERIALIZED to force old behavior (evaluate once, then use).
-- ============================================================

-- ─────────────────────────────────────────────────────────────
-- 1. Basic CTE — replace nested subquery with readable name
-- ─────────────────────────────────────────────────────────────
WITH active_users AS (
    SELECT id, email, created_at
    FROM users
    WHERE is_active = true
      AND created_at > NOW() - INTERVAL '90 days'
),
user_order_counts AS (
    SELECT user_id, COUNT(*) AS orders
    FROM orders
    WHERE created_at > NOW() - INTERVAL '90 days'
    GROUP BY user_id
)
SELECT u.email, COALESCE(o.orders, 0) AS recent_orders
FROM active_users u
LEFT JOIN user_order_counts o ON o.user_id = u.id
ORDER BY recent_orders DESC;

-- ─────────────────────────────────────────────────────────────
-- 2. Recursive CTE — tree structures, hierarchies
-- ─────────────────────────────────────────────────────────────
-- Table: employees(id, name, manager_id)
-- Build full org chart from a starting employee

WITH RECURSIVE org_chart AS (
    -- Anchor: start with the root (CEO / no manager)
    SELECT id, name, manager_id, 0 AS depth, ARRAY[id] AS path
    FROM employees
    WHERE manager_id IS NULL

    UNION ALL

    -- Recursive: join each employee with their manager
    SELECT e.id, e.name, e.manager_id, oc.depth + 1, oc.path || e.id
    FROM employees e
    JOIN org_chart oc ON e.manager_id = oc.id
    WHERE NOT e.id = ANY(oc.path)  -- prevent infinite loops
)
SELECT
    LPAD('', depth * 2, ' ') || name AS org_tree,
    depth,
    path
FROM org_chart
ORDER BY path;

-- ─────────────────────────────────────────────────────────────
-- 3. Date series generation with generate_series
-- ─────────────────────────────────────────────────────────────
-- Generate all dates in a range — useful for filling gaps in time-series data
WITH date_series AS (
    SELECT generate_series(
        '2024-01-01'::date,
        '2024-12-31'::date,
        '1 day'::interval
    )::date AS day
),
daily_sales AS (
    SELECT DATE(created_at) AS day, SUM(amount) AS revenue
    FROM orders
    GROUP BY 1
)
SELECT
    ds.day,
    COALESCE(s.revenue, 0) AS revenue
FROM date_series ds
LEFT JOIN daily_sales s USING (day)
ORDER BY ds.day;

-- ─────────────────────────────────────────────────────────────
-- 4. CTE for UPDATE (writeable CTE)
-- ─────────────────────────────────────────────────────────────
-- Find users with no recent activity and mark them inactive
WITH inactive AS (
    SELECT u.id
    FROM users u
    LEFT JOIN sessions s ON s.user_id = u.id AND s.created_at > NOW() - INTERVAL '90 days'
    WHERE s.id IS NULL
      AND u.is_active = true
)
UPDATE users
SET is_active = false, updated_at = NOW()
WHERE id IN (SELECT id FROM inactive)
RETURNING id, email;

-- ─────────────────────────────────────────────────────────────
-- 5. Top-N per group using CTE + ROW_NUMBER
-- ─────────────────────────────────────────────────────────────
WITH ranked_products AS (
    SELECT
        category,
        name,
        price,
        ROW_NUMBER() OVER (PARTITION BY category ORDER BY price DESC) AS rn
    FROM products
)
SELECT category, name, price
FROM ranked_products
WHERE rn <= 3;  -- top 3 most expensive per category
