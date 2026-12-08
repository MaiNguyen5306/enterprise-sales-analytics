-- Run from the repository root using psql --single-transaction.
\set ON_ERROR_STOP on

-- Locks require a transaction and serialize concurrent import attempts.
LOCK TABLE analytics.sales_territory,
           analytics.customer,
           analytics.product_category,
           analytics.product_subcategory,
           analytics.product,
           analytics.product_cost_history,
           analytics.sales_order_header,
           analytics.sales_order_detail IN SHARE ROW EXCLUSIVE MODE;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM analytics.sales_territory)
        OR EXISTS (SELECT 1 FROM analytics.customer)
        OR EXISTS (SELECT 1 FROM analytics.product_category)
        OR EXISTS (SELECT 1 FROM analytics.product_subcategory)
        OR EXISTS (SELECT 1 FROM analytics.product)
        OR EXISTS (SELECT 1 FROM analytics.product_cost_history)
        OR EXISTS (SELECT 1 FROM analytics.sales_order_header)
        OR EXISTS (SELECT 1 FROM analytics.sales_order_detail) THEN
        RAISE EXCEPTION 'Import requires eight empty analytics tables. Use a fresh project database for a repeat run.';
    END IF;
END
$$;

\echo Loading SalesTerritory.csv
\copy analytics.sales_territory (territory_id, name, country_region_code, territory_group, sales_ytd, sales_last_year, cost_ytd, cost_last_year, row_guid, modified_date) FROM 'data/raw/adventureworks/data/SalesTerritory.csv' WITH (FORMAT csv, DELIMITER E'\t', ENCODING 'UTF8')

\echo Loading Customer.csv
\copy analytics.customer (customer_id, person_id, store_id, territory_id, account_number, row_guid, modified_date) FROM 'data/raw/adventureworks/data/Customer.csv' WITH (FORMAT csv, DELIMITER E'\t', ENCODING 'UTF8')

\echo Loading ProductCategory.csv
\copy analytics.product_category (product_category_id, name, row_guid, modified_date) FROM 'data/raw/adventureworks/data/ProductCategory.csv' WITH (FORMAT csv, DELIMITER E'\t', ENCODING 'UTF8')

\echo Loading ProductSubcategory.csv
\copy analytics.product_subcategory (product_subcategory_id, product_category_id, name, row_guid, modified_date) FROM 'data/raw/adventureworks/data/ProductSubcategory.csv' WITH (FORMAT csv, DELIMITER E'\t', ENCODING 'UTF8')

\echo Loading Product.csv
\copy analytics.product (product_id, name, product_number, make_flag, finished_goods_flag, color, safety_stock_level, reorder_point, standard_cost, list_price, size, size_unit_measure_code, weight_unit_measure_code, weight, days_to_manufacture, product_line, class, style, product_subcategory_id, product_model_id, sell_start_date, sell_end_date, discontinued_date, row_guid, modified_date) FROM 'data/raw/adventureworks/data/Product.csv' WITH (FORMAT csv, DELIMITER E'\t', ENCODING 'UTF8')

\echo Loading ProductCostHistory.csv
\copy analytics.product_cost_history (product_id, start_date, end_date, standard_cost, modified_date) FROM 'data/raw/adventureworks/data/ProductCostHistory.csv' WITH (FORMAT csv, DELIMITER E'\t', ENCODING 'UTF8')

\echo Loading SalesOrderHeader.csv
\copy analytics.sales_order_header (sales_order_id, revision_number, order_date, due_date, ship_date, status, online_order_flag, sales_order_number, purchase_order_number, account_number, customer_id, sales_person_id, territory_id, bill_to_address_id, ship_to_address_id, ship_method_id, credit_card_id, credit_card_approval_code, currency_rate_id, subtotal, tax_amount, freight, total_due, comment, row_guid, modified_date) FROM 'data/raw/adventureworks/data/SalesOrderHeader.csv' WITH (FORMAT csv, DELIMITER E'\t', ENCODING 'UTF8')

\echo Loading SalesOrderDetail.csv
\copy analytics.sales_order_detail (sales_order_id, sales_order_detail_id, carrier_tracking_number, order_qty, product_id, special_offer_id, unit_price, unit_price_discount, line_total, row_guid, modified_date) FROM 'data/raw/adventureworks/data/SalesOrderDetail.csv' WITH (FORMAT csv, DELIMITER E'\t', ENCODING 'UTF8')
