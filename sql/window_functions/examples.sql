-- ============================================================
-- PostgreSQL Window Functions — Complete Guide
-- ============================================================
-- Window functions operate on a set of rows related to the current row.
-- Unlike GROUP BY, they don't collapse rows — each row keeps its identity.
-- Syntax: function() OVER (PARTITION BY ... ORDER BY ... ROWS/RANGE ...)
-- ============================================================

-- Setup: sample sales table
CREATE TABLE IF NOT EXISTS sales (
    id         SERIAL PRIMARY KEY,
    rep        TEXT,
    region     TEXT,
    product    TEXT,
    amount     NUMERIC,
    sale_date  DATE
);

-- ─────────────────────────────────────────────────────────────
-- 1. ROW_NUMBER — unique sequential number per partition
-- ─────────────────────────────────────────────────────────────
-- Use case: get the latest order per customer
SELECT
    rep,
    region,
    amount,
    sale_date,
    ROW_NUMBER() OVER (PARTITION BY rep ORDER BY sale_date DESC) AS rn
FROM sales;

-- Get only the most recent sale per rep:
WITH ranked AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY rep ORDER BY sale_date DESC) AS rn
    FROM sales
)
SELECT rep, region, amount, sale_date FROM ranked WHERE rn = 1;

-- ─────────────────────────────────────────────────────────────
-- 2. RANK vs DENSE_RANK — handling ties
-- ─────────────────────────────────────────────────────────────
-- RANK: 1, 2, 2, 4 (skips 3)
-- DENSE_RANK: 1, 2, 2, 3 (no gaps)
SELECT
    rep,
    amount,
    RANK()       OVER (ORDER BY amount DESC) AS rank,
    DENSE_RANK() OVER (ORDER BY amount DESC) AS dense_rank
FROM sales;

-- ─────────────────────────────────────────────────────────────
-- 3. LAG / LEAD — access previous/next row values
-- ─────────────────────────────────────────────────────────────
-- Use case: month-over-month comparison
SELECT
    rep,
    sale_date,
    amount,
    LAG(amount,  1, 0) OVER (PARTITION BY rep ORDER BY sale_date) AS prev_amount,
    LEAD(amount, 1, 0) OVER (PARTITION BY rep ORDER BY sale_date) AS next_amount,
    amount - LAG(amount, 1, 0) OVER (PARTITION BY rep ORDER BY sale_date) AS delta
FROM sales;

-- ─────────────────────────────────────────────────────────────
-- 4. SUM / AVG with ROWS BETWEEN — running totals
-- ─────────────────────────────────────────────────────────────
SELECT
    sale_date,
    amount,
    SUM(amount)  OVER (ORDER BY sale_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_total,
    AVG(amount)  OVER (ORDER BY sale_date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)          AS rolling_7day_avg
FROM sales;

-- ─────────────────────────────────────────────────────────────
-- 5. NTILE — divide rows into N buckets
-- ─────────────────────────────────────────────────────────────
-- Use case: top 25% / bottom 25% analysis
SELECT
    rep,
    amount,
    NTILE(4) OVER (ORDER BY amount DESC) AS quartile  -- 1=top 25%, 4=bottom 25%
FROM sales;

-- ─────────────────────────────────────────────────────────────
-- 6. FIRST_VALUE / LAST_VALUE — first/last in window
-- ─────────────────────────────────────────────────────────────
SELECT
    rep,
    region,
    amount,
    FIRST_VALUE(amount) OVER (PARTITION BY region ORDER BY amount DESC) AS best_in_region,
    LAST_VALUE(amount)  OVER (
        PARTITION BY region ORDER BY amount DESC
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS worst_in_region
FROM sales;

-- ─────────────────────────────────────────────────────────────
-- 7. PERCENT_RANK / CUME_DIST — percentile position
-- ─────────────────────────────────────────────────────────────
SELECT
    rep,
    amount,
    ROUND(PERCENT_RANK() OVER (ORDER BY amount) * 100, 1) AS percentile,
    ROUND(CUME_DIST()    OVER (ORDER BY amount) * 100, 1) AS cumulative_pct
FROM sales;
