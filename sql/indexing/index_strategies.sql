-- ============================================================
-- PostgreSQL Indexing Strategies
-- ============================================================
-- Rule of thumb: index columns used in WHERE, JOIN ON, ORDER BY, GROUP BY.
-- More indexes = faster reads, slower writes. Index selectively.
-- ============================================================

-- ─────────────────────────────────────────────────────────────
-- Index types
-- ─────────────────────────────────────────────────────────────

-- B-tree (default) — equality, range, ORDER BY, IS NULL
CREATE INDEX idx_users_email      ON users(email);           -- exact match
CREATE INDEX idx_orders_created   ON orders(created_at);     -- range queries
CREATE INDEX idx_orders_status    ON orders(status) WHERE status = 'pending'; -- partial

-- Hash — only equality (=), faster than B-tree for equality-only
CREATE INDEX idx_sessions_token   ON sessions USING HASH (token);

-- GIN — arrays, JSONB, full-text search (tsvector), pg_trgm
CREATE INDEX idx_products_tags    ON products USING GIN (tags);       -- array column
CREATE INDEX idx_products_meta    ON products USING GIN (metadata);   -- JSONB
CREATE INDEX idx_articles_search  ON articles USING GIN (to_tsvector('english', title || ' ' || body));

-- GiST — geometric data, full-text search, exclusion constraints
CREATE INDEX idx_reservations_range ON reservations USING GIST (tstzrange(starts_at, ends_at));

-- BRIN — very large tables with naturally ordered data (timestamps, sequences)
-- Tiny index size, useful for time-series / append-only tables
CREATE INDEX idx_logs_created     ON logs USING BRIN (created_at) WITH (pages_per_range = 128);

-- ─────────────────────────────────────────────────────────────
-- Multi-column (composite) indexes
-- ─────────────────────────────────────────────────────────────
-- Order matters! Put equality columns first, range columns last.
CREATE INDEX idx_orders_user_date ON orders(user_id, created_at);
-- Used by: WHERE user_id = 5 AND created_at > '2024-01-01'
-- NOT used by: WHERE created_at > '2024-01-01' (leading column missing)

-- Covering index — include extra columns to avoid table lookup
CREATE INDEX idx_orders_covering ON orders(user_id) INCLUDE (status, total_amount);
-- Query: SELECT status, total_amount FROM orders WHERE user_id = 5
-- → index-only scan, never touches the table

-- ─────────────────────────────────────────────────────────────
-- Partial indexes — index only a subset of rows
-- ─────────────────────────────────────────────────────────────
-- Much smaller, faster — use when you always filter by a condition
CREATE INDEX idx_orders_pending ON orders(user_id, created_at) WHERE status = 'pending';
-- Useful for: SELECT * FROM orders WHERE user_id = 5 AND status = 'pending'

-- ─────────────────────────────────────────────────────────────
-- Expression indexes — index on a computed value
-- ─────────────────────────────────────────────────────────────
CREATE INDEX idx_users_email_lower ON users(lower(email));
-- Now this hits the index: SELECT * FROM users WHERE lower(email) = 'alice@example.com'

CREATE INDEX idx_users_year ON users(EXTRACT(YEAR FROM created_at));

-- ─────────────────────────────────────────────────────────────
-- Concurrent index creation — doesn't lock the table
-- ─────────────────────────────────────────────────────────────
CREATE INDEX CONCURRENTLY idx_users_phone ON users(phone);
-- Takes longer but safe in production (no AccessShareLock)

-- ─────────────────────────────────────────────────────────────
-- Find unused indexes (wasting write performance)
-- ─────────────────────────────────────────────────────────────
SELECT
    schemaname,
    tablename,
    indexname,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size,
    idx_scan,
    idx_tup_read,
    idx_tup_fetch
FROM pg_stat_user_indexes
WHERE idx_scan = 0
  AND indexrelname NOT LIKE 'pg_%'
ORDER BY pg_relation_size(indexrelid) DESC;

-- ─────────────────────────────────────────────────────────────
-- Find missing indexes (tables with sequential scans)
-- ─────────────────────────────────────────────────────────────
SELECT
    relname                                        AS table,
    seq_scan,
    idx_scan,
    n_live_tup                                     AS live_rows,
    seq_scan - idx_scan                            AS seq_minus_idx
FROM pg_stat_user_tables
WHERE seq_scan > idx_scan
  AND n_live_tup > 10000
ORDER BY seq_minus_idx DESC;
