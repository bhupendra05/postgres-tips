-- ============================================================
-- PostgreSQL JSONB — Complete Guide
-- ============================================================
-- JSONB stores JSON in a decomposed binary format — supports indexing,
-- fast key lookup, and powerful operators. Prefer JSONB over JSON always.
-- ============================================================

-- Setup
CREATE TABLE IF NOT EXISTS products (
    id       SERIAL PRIMARY KEY,
    name     TEXT,
    metadata JSONB
);

INSERT INTO products (name, metadata) VALUES
    ('Laptop',  '{"brand":"Apple","specs":{"ram":16,"storage":512},"tags":["portable","pro"],"price":1299.99}'),
    ('Phone',   '{"brand":"Samsung","specs":{"ram":8,"storage":256},"tags":["5G","flagship"],"price":899.99}'),
    ('Monitor', '{"brand":"LG","specs":{"ram":null,"storage":null},"tags":["4K","USB-C"],"price":599.99}');

-- ─────────────────────────────────────────────────────────────
-- 1. Basic operators
-- ─────────────────────────────────────────────────────────────
-- -> returns JSON,  ->> returns text
SELECT
    name,
    metadata -> 'brand'           AS brand_json,   -- "Apple"
    metadata ->> 'brand'          AS brand_text,   -- Apple
    metadata -> 'specs' ->> 'ram' AS ram           -- 16
FROM products;

-- Path operator #> and #>>
SELECT
    name,
    metadata #>> '{specs,ram}' AS ram_path
FROM products;

-- ─────────────────────────────────────────────────────────────
-- 2. Filtering JSONB
-- ─────────────────────────────────────────────────────────────
-- Find by key value
SELECT name FROM products WHERE metadata ->> 'brand' = 'Apple';

-- Find where price > 800 (cast to numeric)
SELECT name FROM products WHERE (metadata ->> 'price')::numeric > 800;

-- @> containment: does the JSON contain this subset?
SELECT name FROM products WHERE metadata @> '{"brand": "Apple"}';

-- ? key exists operator
SELECT name FROM products WHERE metadata ? 'brand';

-- ?| any key exists
SELECT name FROM products WHERE metadata ?| ARRAY['brand', 'sku'];

-- ?& all keys exist
SELECT name FROM products WHERE metadata ?& ARRAY['brand', 'price'];

-- ─────────────────────────────────────────────────────────────
-- 3. Array operations in JSONB
-- ─────────────────────────────────────────────────────────────
-- Check if array contains a value
SELECT name FROM products WHERE metadata -> 'tags' @> '["4K"]';

-- Unnest JSONB array into rows
SELECT name, tag
FROM products,
     jsonb_array_elements_text(metadata -> 'tags') AS tag;

-- ─────────────────────────────────────────────────────────────
-- 4. Aggregation with JSONB
-- ─────────────────────────────────────────────────────────────
-- Build JSON object from query
SELECT jsonb_build_object('name', name, 'brand', metadata ->> 'brand') FROM products;

-- Aggregate rows into JSON array
SELECT jsonb_agg(jsonb_build_object('name', name, 'price', metadata ->> 'price'))
FROM products;

-- ─────────────────────────────────────────────────────────────
-- 5. Updating JSONB
-- ─────────────────────────────────────────────────────────────
-- Set/add a key
UPDATE products SET metadata = metadata || '{"in_stock": true}' WHERE name = 'Laptop';

-- Remove a key
UPDATE products SET metadata = metadata - 'price' WHERE name = 'Monitor';

-- Update nested key with jsonb_set
UPDATE products
SET metadata = jsonb_set(metadata, '{specs,ram}', '32')
WHERE name = 'Laptop';

-- ─────────────────────────────────────────────────────────────
-- 6. GIN Index for fast JSONB queries
-- ─────────────────────────────────────────────────────────────
-- Default GIN — supports @>, ?, ?|, ?&
CREATE INDEX idx_products_metadata ON products USING GIN (metadata);

-- jsonb_path_ops GIN — smaller, only @> operator, faster for containment
CREATE INDEX idx_products_metadata_path ON products USING GIN (metadata jsonb_path_ops);

-- B-tree index on specific extracted key
CREATE INDEX idx_products_brand ON products ((metadata ->> 'brand'));

-- ─────────────────────────────────────────────────────────────
-- 7. jsonb_each — iterate key-value pairs
-- ─────────────────────────────────────────────────────────────
SELECT name, key, value
FROM products,
     jsonb_each(metadata)
WHERE name = 'Laptop';
