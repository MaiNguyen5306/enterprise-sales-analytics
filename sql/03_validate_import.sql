-- Use psql --single-transaction. Any failed assertion exits with an error.
\set ON_ERROR_STOP on

CREATE TEMP TABLE import_checks (
    check_name text,
    expected text NOT NULL,
    actual text NOT NULL
) ON COMMIT DROP;

CREATE TEMP TABLE expected_tables (
    table_name text PRIMARY KEY,
    column_count integer NOT NULL,
    row_count bigint NOT NULL,
    column_signature text NOT NULL
) ON COMMIT DROP;

-- ! denotes NOT NULL. The signature checks column order, names and exact SQL types.
INSERT INTO expected_tables VALUES
    ('sales_territory', 10, 10, 'territory_id:integer!|name:character varying(50)!|country_region_code:character varying(3)!|territory_group:character varying(50)!|sales_ytd:numeric!|sales_last_year:numeric!|cost_ytd:numeric!|cost_last_year:numeric!|row_guid:uuid!|modified_date:timestamp without time zone!'),
    ('customer', 7, 19820, 'customer_id:integer!|person_id:integer|store_id:integer|territory_id:integer|account_number:character varying|row_guid:uuid!|modified_date:timestamp without time zone!'),
    ('product_category', 4, 4, 'product_category_id:integer!|name:character varying(50)!|row_guid:uuid!|modified_date:timestamp without time zone!'),
    ('product_subcategory', 5, 37, 'product_subcategory_id:integer!|product_category_id:integer!|name:character varying(50)!|row_guid:uuid!|modified_date:timestamp without time zone!'),
    ('product', 25, 504, 'product_id:integer!|name:character varying(50)!|product_number:character varying(25)!|make_flag:boolean!|finished_goods_flag:boolean!|color:character varying(15)|safety_stock_level:smallint!|reorder_point:smallint!|standard_cost:numeric!|list_price:numeric!|size:character varying(5)|size_unit_measure_code:character(3)|weight_unit_measure_code:character(3)|weight:numeric(8,2)|days_to_manufacture:integer!|product_line:character(2)|class:character(2)|style:character(2)|product_subcategory_id:integer|product_model_id:integer|sell_start_date:timestamp without time zone!|sell_end_date:timestamp without time zone|discontinued_date:timestamp without time zone|row_guid:uuid!|modified_date:timestamp without time zone!'),
    ('product_cost_history', 5, 395, 'product_id:integer!|start_date:timestamp without time zone!|end_date:timestamp without time zone|standard_cost:numeric!|modified_date:timestamp without time zone!'),
    ('sales_order_header', 26, 31465, 'sales_order_id:integer!|revision_number:smallint!|order_date:timestamp without time zone!|due_date:timestamp without time zone!|ship_date:timestamp without time zone|status:smallint!|online_order_flag:boolean!|sales_order_number:character varying(23)|purchase_order_number:character varying(25)|account_number:character varying(15)|customer_id:integer!|sales_person_id:integer|territory_id:integer|bill_to_address_id:integer!|ship_to_address_id:integer!|ship_method_id:integer!|credit_card_id:integer|credit_card_approval_code:character varying(15)|currency_rate_id:integer|subtotal:numeric!|tax_amount:numeric!|freight:numeric!|total_due:numeric|comment:character varying(128)|row_guid:uuid!|modified_date:timestamp without time zone!'),
    ('sales_order_detail', 11, 121317, 'sales_order_id:integer!|sales_order_detail_id:integer!|carrier_tracking_number:character varying(25)|order_qty:smallint!|product_id:integer!|special_offer_id:integer!|unit_price:numeric!|unit_price_discount:numeric!|line_total:numeric|row_guid:uuid!|modified_date:timestamp without time zone!');

DO $$
DECLARE
    target record;
    loaded_count bigint;
    loaded_columns bigint;
    loaded_signature text;
BEGIN
    FOR target IN SELECT * FROM expected_tables LOOP
        EXECUTE format('SELECT count(*) FROM analytics.%I', target.table_name) INTO loaded_count;
        SELECT count(*), string_agg(
            a.attname || ':' || format_type(a.atttypid, a.atttypmod) ||
            CASE WHEN a.attnotnull THEN '!' ELSE '' END,
            '|' ORDER BY a.attnum
        )
        INTO loaded_columns, loaded_signature
        FROM pg_attribute AS a
        WHERE a.attrelid = to_regclass('analytics.' || target.table_name)
          AND a.attnum > 0
          AND NOT a.attisdropped;

        INSERT INTO import_checks VALUES
            ('Row count: ' || target.table_name, target.row_count::text, loaded_count::text),
            ('Column count: ' || target.table_name, target.column_count::text, loaded_columns::text),
            ('Column names, types and nullability: ' || target.table_name, 'match',
             CASE WHEN loaded_signature = target.column_signature THEN 'match'
                  ELSE coalesce(loaded_signature, 'missing') END);
    END LOOP;
END
$$;

WITH expected (table_name, kind, columns, parent, parent_columns) AS (
    VALUES
    ('sales_territory', 'p', 'territory_id', NULL, NULL),
    ('customer', 'p', 'customer_id', NULL, NULL),
    ('customer', 'f', 'territory_id', 'sales_territory', 'territory_id'),
    ('product_category', 'p', 'product_category_id', NULL, NULL),
    ('product_subcategory', 'p', 'product_subcategory_id', NULL, NULL),
    ('product_subcategory', 'f', 'product_category_id', 'product_category', 'product_category_id'),
    ('product', 'p', 'product_id', NULL, NULL),
    ('product', 'f', 'product_subcategory_id', 'product_subcategory', 'product_subcategory_id'),
    ('product_cost_history', 'p', 'product_id, start_date', NULL, NULL),
    ('product_cost_history', 'f', 'product_id', 'product', 'product_id'),
    ('sales_order_header', 'p', 'sales_order_id', NULL, NULL),
    ('sales_order_header', 'f', 'customer_id', 'customer', 'customer_id'),
    ('sales_order_header', 'f', 'territory_id', 'sales_territory', 'territory_id'),
    ('sales_order_detail', 'p', 'sales_order_id, sales_order_detail_id', NULL, NULL),
    ('sales_order_detail', 'f', 'sales_order_id', 'sales_order_header', 'sales_order_id'),
    ('sales_order_detail', 'f', 'product_id', 'product', 'product_id')
), actual AS (
    SELECT t.relname::text AS table_name, c.contype::text AS kind,
           (SELECT string_agg(a.attname, ', ' ORDER BY k.position)
            FROM unnest(c.conkey) WITH ORDINALITY AS k(attnum, position)
            JOIN pg_attribute AS a ON a.attrelid = c.conrelid AND a.attnum = k.attnum) AS columns,
           p.relname::text AS parent,
           (SELECT string_agg(a.attname, ', ' ORDER BY k.position)
            FROM unnest(c.confkey) WITH ORDINALITY AS k(attnum, position)
            JOIN pg_attribute AS a ON a.attrelid = c.confrelid AND a.attnum = k.attnum) AS parent_columns
    FROM pg_constraint AS c
    JOIN pg_class AS t ON t.oid = c.conrelid
    LEFT JOIN pg_class AS p ON p.oid = c.confrelid
    WHERE t.relnamespace = 'analytics'::regnamespace
      AND c.contype IN ('p', 'f')
      AND c.convalidated
      AND (c.contype = 'p' OR p.relnamespace = t.relnamespace)
), differences AS (
    (SELECT * FROM expected EXCEPT SELECT * FROM actual)
    UNION ALL
    (SELECT * FROM actual EXCEPT SELECT * FROM expected)
)
INSERT INTO import_checks
SELECT 'Primary and foreign key definitions', '0', count(*)::text FROM differences;

WITH key_checks (table_name, duplicate_keys, required_key_nulls) AS (
    SELECT 'sales_territory', count(*) - count(DISTINCT (territory_id)), count(*) FILTER (WHERE territory_id IS NULL) FROM analytics.sales_territory
    UNION ALL
    SELECT 'customer', count(*) - count(DISTINCT (customer_id)), count(*) FILTER (WHERE customer_id IS NULL) FROM analytics.customer
    UNION ALL
    SELECT 'product_category', count(*) - count(DISTINCT (product_category_id)), count(*) FILTER (WHERE product_category_id IS NULL) FROM analytics.product_category
    UNION ALL
    SELECT 'product_subcategory', count(*) - count(DISTINCT (product_subcategory_id)), count(*) FILTER (WHERE product_subcategory_id IS NULL OR product_category_id IS NULL) FROM analytics.product_subcategory
    UNION ALL
    SELECT 'product', count(*) - count(DISTINCT (product_id)), count(*) FILTER (WHERE product_id IS NULL) FROM analytics.product
    UNION ALL
    SELECT 'product_cost_history', count(*) - count(DISTINCT (product_id, start_date)), count(*) FILTER (WHERE product_id IS NULL OR start_date IS NULL) FROM analytics.product_cost_history
    UNION ALL
    SELECT 'sales_order_header', count(*) - count(DISTINCT (sales_order_id)), count(*) FILTER (WHERE sales_order_id IS NULL OR customer_id IS NULL) FROM analytics.sales_order_header
    UNION ALL
    SELECT 'sales_order_detail', count(*) - count(DISTINCT (sales_order_id, sales_order_detail_id)), count(*) FILTER (WHERE sales_order_id IS NULL OR sales_order_detail_id IS NULL OR product_id IS NULL) FROM analytics.sales_order_detail
)
INSERT INTO import_checks
SELECT 'Duplicate PK rows: ' || table_name, '0', duplicate_keys::text FROM key_checks
UNION ALL
SELECT 'Required key NULL rows: ' || table_name, '0', required_key_nulls::text FROM key_checks;

INSERT INTO import_checks
SELECT 'Order lines without header', '0', count(*)::text
FROM analytics.sales_order_detail AS d
LEFT JOIN analytics.sales_order_header AS h USING (sales_order_id)
WHERE h.sales_order_id IS NULL
UNION ALL
SELECT 'Orders without customer', '0', count(*)::text
FROM analytics.sales_order_header AS h
LEFT JOIN analytics.customer AS c USING (customer_id)
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'Order lines without product', '0', count(*)::text
FROM analytics.sales_order_detail AS d
LEFT JOIN analytics.product AS p USING (product_id)
WHERE p.product_id IS NULL
UNION ALL
SELECT 'Customers referencing unknown territory', '0', count(*)::text
FROM analytics.customer AS c
LEFT JOIN analytics.sales_territory AS t USING (territory_id)
WHERE c.territory_id IS NOT NULL AND t.territory_id IS NULL
UNION ALL
SELECT 'Orders referencing unknown territory', '0', count(*)::text
FROM analytics.sales_order_header AS h
LEFT JOIN analytics.sales_territory AS t USING (territory_id)
WHERE h.territory_id IS NOT NULL AND t.territory_id IS NULL
UNION ALL
SELECT 'Products referencing unknown subcategory', '0', count(*)::text
FROM analytics.product AS p
LEFT JOIN analytics.product_subcategory AS s USING (product_subcategory_id)
WHERE p.product_subcategory_id IS NOT NULL AND s.product_subcategory_id IS NULL
UNION ALL
SELECT 'Subcategories without category', '0', count(*)::text
FROM analytics.product_subcategory AS s
LEFT JOIN analytics.product_category AS c USING (product_category_id)
WHERE c.product_category_id IS NULL
UNION ALL
SELECT 'Cost periods without product', '0', count(*)::text
FROM analytics.product_cost_history AS c
LEFT JOIN analytics.product AS p USING (product_id)
WHERE p.product_id IS NULL;

INSERT INTO import_checks
SELECT 'First order date', '2011-05-31', to_char(min(order_date), 'YYYY-MM-DD')
FROM analytics.sales_order_header
UNION ALL
SELECT 'Last order date', '2014-06-30', to_char(max(order_date), 'YYYY-MM-DD')
FROM analytics.sales_order_header
UNION ALL
SELECT 'Products without assigned subcategory', '209', count(*)::text
FROM analytics.product WHERE product_subcategory_id IS NULL
UNION ALL
SELECT 'Orders with absent currency rate key', '17489', count(*)::text
FROM analytics.sales_order_header WHERE currency_rate_id IS NULL
UNION ALL
SELECT 'Invalid order financial fields', '0', count(*)::text
FROM analytics.sales_order_header
WHERE subtotal < 0 OR tax_amount < 0 OR freight < 0 OR total_due < 0
   OR num_nonnulls(subtotal, tax_amount, freight, total_due) <> 4
   OR 'NaN'::numeric IN (subtotal, tax_amount, freight, total_due)
   OR 'Infinity'::numeric IN (subtotal, tax_amount, freight, total_due)
UNION ALL
SELECT 'Invalid line financial fields or quantities', '0', count(*)::text
FROM analytics.sales_order_detail
WHERE order_qty <= 0 OR unit_price < 0 OR unit_price_discount NOT BETWEEN 0 AND 1 OR line_total < 0
   OR num_nonnulls(order_qty, unit_price, unit_price_discount, line_total) <> 4
   OR 'NaN'::numeric IN (unit_price, unit_price_discount, line_total)
   OR 'Infinity'::numeric IN (unit_price, unit_price_discount, line_total)
UNION ALL
SELECT 'Invalid catalog costs or prices', '0', count(*)::text
FROM analytics.product
WHERE standard_cost < 0 OR list_price < 0
   OR 'NaN'::numeric IN (standard_cost, list_price)
   OR 'Infinity'::numeric IN (standard_cost, list_price)
UNION ALL
SELECT 'Invalid historical costs or dates', '0', count(*)::text
FROM analytics.product_cost_history
WHERE standard_cost < 0 OR standard_cost IN ('NaN'::numeric, 'Infinity'::numeric)
   OR end_date < start_date
UNION ALL
SELECT 'Invalid territory financial snapshots', '0', count(*)::text
FROM analytics.sales_territory
WHERE least(sales_ytd, sales_last_year, cost_ytd, cost_last_year) < 0
   OR 'NaN'::numeric IN (sales_ytd, sales_last_year, cost_ytd, cost_last_year)
   OR 'Infinity'::numeric IN (sales_ytd, sales_last_year, cost_ytd, cost_last_year);

WITH matches AS (
    SELECT d.sales_order_id, d.sales_order_detail_id, count(c.start_date) AS match_count
    FROM analytics.sales_order_detail AS d
    JOIN analytics.sales_order_header AS h USING (sales_order_id)
    LEFT JOIN analytics.product_cost_history AS c
      ON c.product_id = d.product_id
     AND c.start_date <= h.order_date
     AND (c.end_date IS NULL OR c.end_date >= h.order_date)
    GROUP BY d.sales_order_id, d.sales_order_detail_id
)
INSERT INTO import_checks
SELECT 'Lines without historical cost', '64', count(*) FILTER (WHERE match_count = 0)::text FROM matches
UNION ALL
SELECT 'Lines with one historical cost', '121253', count(*) FILTER (WHERE match_count = 1)::text FROM matches
UNION ALL
SELECT 'Lines with multiple historical costs', '0', count(*) FILTER (WHERE match_count > 1)::text FROM matches;

SELECT check_name, expected, actual,
       CASE WHEN actual = expected THEN 'PASS' ELSE 'FAIL' END AS result
FROM import_checks
ORDER BY check_name;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM import_checks WHERE actual <> expected) THEN
        RAISE EXCEPTION 'Import validation failed. Review the FAIL rows above.';
    END IF;
END
$$;
