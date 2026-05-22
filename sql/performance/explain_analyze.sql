-- ============================================================
-- PostgreSQL EXPLAIN ANALYZE — Reading Query Plans
-- ============================================================
-- EXPLAIN shows the query plan without running it.
-- EXPLAIN ANALYZE actually runs the query and shows real timings.
-- EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT) is the full diagnostic version.
-- ============================================================

-- ─────────────────────────────────────────────────────────────
-- Basic explain
-- ─────────────────────────────────────────────────────────────
EXPLAIN SELECT * FROM users WHERE email = 'alice@example.com';
-- Look for: Seq Scan (bad) vs Index Scan (good)

-- Full diagnostic — use this in production debugging
EXPLAIN (ANALYZE, BUFFERS, VERBOSE, FORMAT TEXT)
SELECT u.email, count(o.id) as order_count
FROM users u
LEFT JOIN orders o ON o.user_id = u.id
WHERE u.created_at > NOW() - INTERVAL '30 days'
GROUP BY u.email
ORDER BY order_count DESC
LIMIT 10;

-- ─────────────────────────────────────────────────────────────
-- Reading the plan — key terms:
-- ─────────────────────────────────────────────────────────────
-- cost=0.00..8.27 rows=1 width=36
--   └─ cost: startup_cost..total_cost (lower=better)
--   └─ rows: estimated row count (check vs actual)
--   └─ width: estimated bytes per row

-- actual time=0.023..0.025 rows=1 loops=1
--   └─ actual timings — if far from estimated, stats are stale → run ANALYZE

-- Buffers: shared hit=5 read=2
--   └─ hit = pages from cache (fast)
--   └─ read = pages from disk (slow) — high reads = missing index or bad cache

-- ─────────────────────────────────────────────────────────────
-- Common bad patterns and fixes
-- ─────────────────────────────────────────────────────────────

-- BAD: Seq Scan on large table
-- EXPLAIN output shows: Seq Scan on users (cost=0.00..9999.00 rows=500000)
-- FIX: Add index on the filtered column
CREATE INDEX CONCURRENTLY idx_users_email ON users(email);

-- BAD: Filter happening after a large scan (high "Rows Removed by Filter")
-- FIX: Make the index match the WHERE clause exactly

-- BAD: Hash Join with large hash batch (spills to disk)
-- FIX: Increase work_mem: SET work_mem = '256MB'; (per-session)

-- BAD: Sort with external sort (shows "Sort Method: external merge  Disk: XXkB")
-- FIX: Increase work_mem, or add index to avoid the sort

-- ─────────────────────────────────────────────────────────────
-- Useful settings for diagnosis
-- ─────────────────────────────────────────────────────────────
SET enable_seqscan = OFF;   -- Force index usage (testing only)
SET work_mem = '256MB';     -- More RAM per sort/hash operation

-- Update table statistics (when estimates are far off)
ANALYZE users;
ANALYZE VERBOSE orders;

-- ─────────────────────────────────────────────────────────────
-- Find slow queries (requires pg_stat_statements extension)
-- ─────────────────────────────────────────────────────────────
-- In postgresql.conf: shared_preload_libraries = 'pg_stat_statements'
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

SELECT
    round(total_exec_time::numeric, 2)                        AS total_ms,
    calls,
    round(mean_exec_time::numeric, 2)                         AS avg_ms,
    round((100 * total_exec_time / sum(total_exec_time) OVER ())::numeric, 2) AS pct,
    left(query, 80)                                           AS query
FROM pg_stat_statements
ORDER BY total_exec_time DESC
LIMIT 20;

-- Reset stats
SELECT pg_stat_statements_reset();
