-- Read-only analytical snapshot with source identifiers preserved.
\set ON_ERROR_STOP on

CREATE SCHEMA analytics;

CREATE TABLE analytics.sales_territory (
    territory_id integer NOT NULL,
    name varchar(50) NOT NULL,
    country_region_code varchar(3) NOT NULL,
    territory_group varchar(50) NOT NULL,
    sales_ytd numeric NOT NULL,
    sales_last_year numeric NOT NULL,
    cost_ytd numeric NOT NULL,
    cost_last_year numeric NOT NULL,
    row_guid uuid NOT NULL,
    modified_date timestamp NOT NULL,
    CHECK (sales_ytd >= 0.00),
    CHECK (sales_last_year >= 0.00),
    CHECK (cost_ytd >= 0.00),
    CHECK (cost_last_year >= 0.00),
    PRIMARY KEY (territory_id)
);

CREATE TABLE analytics.customer (
    customer_id integer NOT NULL,
    person_id integer,
    store_id integer,
    territory_id integer,
    account_number varchar,
    row_guid uuid NOT NULL,
    modified_date timestamp NOT NULL,
    PRIMARY KEY (customer_id),
    FOREIGN KEY (territory_id) REFERENCES analytics.sales_territory(territory_id)
);

CREATE TABLE analytics.product_category (
    product_category_id integer NOT NULL,
    name varchar(50) NOT NULL,
    row_guid uuid NOT NULL,
    modified_date timestamp NOT NULL,
    PRIMARY KEY (product_category_id)
);

CREATE TABLE analytics.product_subcategory (
    product_subcategory_id integer NOT NULL,
    product_category_id integer NOT NULL,
    name varchar(50) NOT NULL,
    row_guid uuid NOT NULL,
    modified_date timestamp NOT NULL,
    PRIMARY KEY (product_subcategory_id),
    FOREIGN KEY (product_category_id) REFERENCES analytics.product_category(product_category_id)
);

CREATE TABLE analytics.product (
    product_id integer NOT NULL,
    name varchar(50) NOT NULL,
    product_number varchar(25) NOT NULL,
    make_flag boolean NOT NULL,
    finished_goods_flag boolean NOT NULL,
    color varchar(15),
    safety_stock_level smallint NOT NULL,
    reorder_point smallint NOT NULL,
    standard_cost numeric NOT NULL,
    list_price numeric NOT NULL,
    size varchar(5),
    size_unit_measure_code char(3),
    weight_unit_measure_code char(3),
    weight numeric(8, 2),
    days_to_manufacture integer NOT NULL,
    product_line char(2),
    class char(2),
    style char(2),
    product_subcategory_id integer,
    product_model_id integer,
    sell_start_date timestamp NOT NULL,
    sell_end_date timestamp,
    discontinued_date timestamp,
    row_guid uuid NOT NULL,
    modified_date timestamp NOT NULL,
    CHECK (safety_stock_level > 0),
    CHECK (reorder_point > 0),
    CHECK (standard_cost >= 0.00),
    CHECK (list_price >= 0.00),
    CHECK (weight > 0.00),
    CHECK (days_to_manufacture >= 0),
    CHECK (UPPER(product_line) IN ('S', 'T', 'M', 'R') OR product_line IS NULL),
    CHECK (UPPER(class) IN ('L', 'M', 'H') OR class IS NULL),
    CHECK (UPPER(style) IN ('W', 'M', 'U') OR style IS NULL),
    CHECK ((sell_end_date >= sell_start_date) OR (sell_end_date IS NULL)),
    PRIMARY KEY (product_id),
    FOREIGN KEY (product_subcategory_id) REFERENCES analytics.product_subcategory(product_subcategory_id)
);

CREATE TABLE analytics.product_cost_history (
    product_id integer NOT NULL,
    start_date timestamp NOT NULL,
    end_date timestamp,
    standard_cost numeric NOT NULL,
    modified_date timestamp NOT NULL,
    CHECK ((end_date >= start_date) OR (end_date IS NULL)),
    CHECK (standard_cost >= 0.00),
    PRIMARY KEY (product_id, start_date),
    FOREIGN KEY (product_id) REFERENCES analytics.product(product_id)
);

CREATE TABLE analytics.sales_order_header (
    sales_order_id integer NOT NULL,
    revision_number smallint NOT NULL,
    order_date timestamp NOT NULL,
    due_date timestamp NOT NULL,
    ship_date timestamp,
    status smallint NOT NULL,
    online_order_flag boolean NOT NULL,
    sales_order_number varchar(23),
    purchase_order_number varchar(25),
    account_number varchar(15),
    customer_id integer NOT NULL,
    sales_person_id integer,
    territory_id integer,
    bill_to_address_id integer NOT NULL,
    ship_to_address_id integer NOT NULL,
    ship_method_id integer NOT NULL,
    credit_card_id integer,
    credit_card_approval_code varchar(15),
    currency_rate_id integer,
    subtotal numeric NOT NULL,
    tax_amount numeric NOT NULL,
    freight numeric NOT NULL,
    total_due numeric,
    comment varchar(128),
    row_guid uuid NOT NULL,
    modified_date timestamp NOT NULL,
    CHECK (status BETWEEN 0 AND 8),
    CHECK (due_date >= order_date),
    CHECK ((ship_date >= order_date) OR (ship_date IS NULL)),
    CHECK (subtotal >= 0.00),
    CHECK (tax_amount >= 0.00),
    CHECK (freight >= 0.00),
    PRIMARY KEY (sales_order_id),
    FOREIGN KEY (customer_id) REFERENCES analytics.customer(customer_id),
    FOREIGN KEY (territory_id) REFERENCES analytics.sales_territory(territory_id)
);

CREATE TABLE analytics.sales_order_detail (
    sales_order_id integer NOT NULL,
    sales_order_detail_id integer NOT NULL,
    carrier_tracking_number varchar(25),
    order_qty smallint NOT NULL,
    product_id integer NOT NULL,
    special_offer_id integer NOT NULL,
    unit_price numeric NOT NULL,
    unit_price_discount numeric NOT NULL,
    line_total numeric,
    row_guid uuid NOT NULL,
    modified_date timestamp NOT NULL,
    CHECK (order_qty > 0),
    CHECK (unit_price >= 0.00),
    CHECK (unit_price_discount >= 0.00),
    PRIMARY KEY (sales_order_id, sales_order_detail_id),
    FOREIGN KEY (sales_order_id) REFERENCES analytics.sales_order_header(sales_order_id),
    FOREIGN KEY (product_id) REFERENCES analytics.product(product_id)
);
