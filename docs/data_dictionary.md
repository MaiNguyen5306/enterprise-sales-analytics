# Data dictionary

The pinned [conversion DDL](https://github.com/morenoh149/postgresDBSamples/blob/2bdc9539762092912655e1b82b7433d3151389dc/adventureworks/install.sql) defines the columns in their raw file order. Table and column names appear in source spelling below. PostgreSQL folds unquoted identifiers to lowercase. `serial` creates an integer with a sequence default. `timestamp` is without time zone. The source domains `Name`, `Flag`, `OrderNumber` and `AccountNumber` use `varchar(50)`, `boolean`, `varchar(25)` and `varchar(15)`, respectively.

Primary and foreign keys below describe the upstream DDL. The **Local column** lists the corresponding field in the local snapshot. Local constraint decisions and exact table names are described in the [database schema](database_schema.md) and verified in the [import results](import_validation.md).

## Sales.SalesOrderHeader

Local table `analytics.sales_order_header`.

One sales order. Dates, eligibility, customer, territory and reconciliation totals.

**Declared primary key** — `SalesOrderID`.

**Declared foreign keys** — `BillToAddressID` → `Person.Address(AddressID)`, `ShipToAddressID` → `Person.Address(AddressID)`, `CreditCardID` → `Sales.CreditCard(CreditCardID)`, `CurrencyRateID` → `Sales.CurrencyRate(CurrencyRateID)`, `CustomerID` → `Sales.Customer(CustomerID)`, `SalesPersonID` → `Sales.SalesPerson(BusinessEntityID)`, `ShipMethodID` → `Purchasing.ShipMethod(ShipMethodID)`, `TerritoryID` → `Sales.SalesTerritory(TerritoryID)`.

Revenue reconciliation, distinct orders, average order value and YoY growth. Territory and currency rate may be absent. Header values repeat across line joins.

| Raw position | Source column | Source type | Description | Local column |
| ---: | --- | --- | --- | --- |
| 1 | `SalesOrderID` | `SERIAL` | Internal order key | `sales_order_id` |
| 2 | `RevisionNumber` | `smallint` | Revision counter | `revision_number` |
| 3 | `OrderDate` | `TIMESTAMP` | Order timestamp | `order_date` |
| 4 | `DueDate` | `TIMESTAMP` | Promised due timestamp | `due_date` |
| 5 | `ShipDate` | `TIMESTAMP` | Shipment timestamp | `ship_date` |
| 6 | `Status` | `smallint` | Order status code | `status` |
| 7 | `OnlineOrderFlag` | `"Flag"` | Online channel indicator | `online_order_flag` |
| 8 | `SalesOrderNumber` | `VARCHAR(23)` | Source order reference (dropped upstream, retained locally) | `sales_order_number` |
| 9 | `PurchaseOrderNumber` | `"OrderNumber"` | Customer purchase order reference | `purchase_order_number` |
| 10 | `AccountNumber` | `"AccountNumber"` | Account reference | `account_number` |
| 11 | `CustomerID` | `INT` | Customer key | `customer_id` |
| 12 | `SalesPersonID` | `INT` | Sales representative key | `sales_person_id` |
| 13 | `TerritoryID` | `INT` | Order territory key | `territory_id` |
| 14 | `BillToAddressID` | `INT` | Billing address key | `bill_to_address_id` |
| 15 | `ShipToAddressID` | `INT` | Shipping address key | `ship_to_address_id` |
| 16 | `ShipMethodID` | `INT` | Shipping method key | `ship_method_id` |
| 17 | `CreditCardID` | `INT` | Card reference key | `credit_card_id` |
| 18 | `CreditCardApprovalCode` | `varchar(15)` | Payment approval reference | `credit_card_approval_code` |
| 19 | `CurrencyRateID` | `INT` | Currency rate key | `currency_rate_id` |
| 20 | `SubTotal` | `numeric` | Net merchandise subtotal | `subtotal` |
| 21 | `TaxAmt` | `numeric` | Order tax | `tax_amount` |
| 22 | `Freight` | `numeric` | Order freight | `freight` |
| 23 | `TotalDue` | `numeric` | Source amount due including charges | `total_due` |
| 24 | `Comment` | `varchar(128)` | Order comment | `comment` |
| 25 | `rowguid` | `uuid` | Source row identifier | `row_guid` |
| 26 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp | `modified_date` |

## Sales.SalesOrderDetail

Local table `analytics.sales_order_detail`.

One line on a sales order. Quantity, product, selling price and discount.

**Declared primary key** — `SalesOrderID, SalesOrderDetailID`.

**Declared foreign keys** — `SalesOrderID` → `Sales.SalesOrderHeader(SalesOrderID)`, `SpecialOfferID, ProductID` → `Sales.SpecialOfferProduct(SpecialOfferID, ProductID)`.

Net sales, units, estimated COGS and estimated margin. The upstream installer drops LineTotal. The local snapshot retains it for later reconciliation.

For product analysis, join `ProductID` to `Production.Product.ProductID` and verify that every line has a match. The declared line FK uses the offer/product bridge.

| Raw position | Source column | Source type | Description | Local column |
| ---: | --- | --- | --- | --- |
| 1 | `SalesOrderID` | `INT` | Parent order key | `sales_order_id` |
| 2 | `SalesOrderDetailID` | `SERIAL` | Order-line key | `sales_order_detail_id` |
| 3 | `CarrierTrackingNumber` | `varchar(25)` | Shipment tracking reference | `carrier_tracking_number` |
| 4 | `OrderQty` | `smallint` | Units ordered | `order_qty` |
| 5 | `ProductID` | `INT` | Product key | `product_id` |
| 6 | `SpecialOfferID` | `INT` | Special offer key | `special_offer_id` |
| 7 | `UnitPrice` | `numeric` | Unit selling price | `unit_price` |
| 8 | `UnitPriceDiscount` | `numeric` | Fractional unit discount | `unit_price_discount` |
| 9 | `LineTotal` | `numeric` | Source extended line amount (dropped upstream, retained locally) | `line_total` |
| 10 | `rowguid` | `uuid` | Source row identifier | `row_guid` |
| 11 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp | `modified_date` |

## Sales.Customer

Local table `analytics.customer`.

One customer account. Segment from person and store key presence.

**Declared primary key** — `CustomerID`.

**Declared foreign keys** — `PersonID` → `Person.Person(BusinessEntityID)`, `StoreID` → `Sales.Store(BusinessEntityID)`, `TerritoryID` → `Sales.SalesTerritory(TerritoryID)`.

Segment revenue, order frequency and order value. Both association keys can occur together. Customer territory can differ from sales territory.

| Raw position | Source column | Source type | Description | Local column |
| ---: | --- | --- | --- | --- |
| 1 | `CustomerID` | `SERIAL` | Customer account key | `customer_id` |
| 2 | `PersonID` | `INT` | Associated person key | `person_id` |
| 3 | `StoreID` | `INT` | Associated store key | `store_id` |
| 4 | `TerritoryID` | `INT` | Account territory key | `territory_id` |
| 5 | `AccountNumber` | `VARCHAR` | Source account reference (dropped upstream, retained locally) | `account_number` |
| 6 | `rowguid` | `uuid` | Source row identifier | `row_guid` |
| 7 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp | `modified_date` |

## Production.Product

Local table `analytics.product`.

One catalog product. Descriptive attributes and classification keys.

**Declared primary key** — `ProductID`.

**Declared foreign keys** — `SizeUnitMeasureCode` → `Production.UnitMeasure(UnitMeasureCode)`, `WeightUnitMeasureCode` → `Production.UnitMeasure(UnitMeasureCode)`, `ProductModelID` → `Production.ProductModel(ProductModelID)`, `ProductSubcategoryID` → `Production.ProductSubcategory(ProductSubcategoryID)`.

Product revenue, units and estimated margin. Current standard cost and list price are catalog values. Subcategory can be missing.

| Raw position | Source column | Source type | Description | Local column |
| ---: | --- | --- | --- | --- |
| 1 | `ProductID` | `SERIAL` | Product key | `product_id` |
| 2 | `Name` | `"Name"` | Product display name | `name` |
| 3 | `ProductNumber` | `varchar(25)` | Catalog product code | `product_number` |
| 4 | `MakeFlag` | `"Flag"` | Manufactured in-house indicator | `make_flag` |
| 5 | `FinishedGoodsFlag` | `"Flag"` | Finished goods indicator | `finished_goods_flag` |
| 6 | `Color` | `varchar(15)` | Product color | `color` |
| 7 | `SafetyStockLevel` | `smallint` | Safety stock quantity | `safety_stock_level` |
| 8 | `ReorderPoint` | `smallint` | Inventory reorder threshold | `reorder_point` |
| 9 | `StandardCost` | `numeric` | Catalog standard unit cost | `standard_cost` |
| 10 | `ListPrice` | `numeric` | Catalog list price | `list_price` |
| 11 | `Size` | `varchar(5)` | Size value | `size` |
| 12 | `SizeUnitMeasureCode` | `char(3)` | Size unit code | `size_unit_measure_code` |
| 13 | `WeightUnitMeasureCode` | `char(3)` | Weight unit code | `weight_unit_measure_code` |
| 14 | `Weight` | `decimal(8, 2)` | Product weight | `weight` |
| 15 | `DaysToManufacture` | `INT` | Manufacturing lead time in days | `days_to_manufacture` |
| 16 | `ProductLine` | `char(2)` | Product line code | `product_line` |
| 17 | `Class` | `char(2)` | Product class code | `class` |
| 18 | `Style` | `char(2)` | Product style code | `style` |
| 19 | `ProductSubcategoryID` | `INT` | Subcategory key | `product_subcategory_id` |
| 20 | `ProductModelID` | `INT` | Model key | `product_model_id` |
| 21 | `SellStartDate` | `TIMESTAMP` | First sellable timestamp | `sell_start_date` |
| 22 | `SellEndDate` | `TIMESTAMP` | Last sellable timestamp | `sell_end_date` |
| 23 | `DiscontinuedDate` | `TIMESTAMP` | Discontinuation timestamp | `discontinued_date` |
| 24 | `rowguid` | `uuid` | Source row identifier | `row_guid` |
| 25 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp | `modified_date` |

## Production.ProductCategory

Local table `analytics.product_category`.

One top-level product category.

**Declared primary key** — `ProductCategoryID`.

**Declared foreign keys** — None.

Category revenue, units and estimated margin. Lines without a complete product hierarchy need an unknown category.

| Raw position | Source column | Source type | Description | Local column |
| ---: | --- | --- | --- | --- |
| 1 | `ProductCategoryID` | `SERIAL` | Category key | `product_category_id` |
| 2 | `Name` | `"Name"` | Category name | `name` |
| 3 | `rowguid` | `uuid` | Source row identifier | `row_guid` |
| 4 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp | `modified_date` |

## Production.ProductSubcategory

Local table `analytics.product_subcategory`.

One product subcategory with a parent category.

**Declared primary key** — `ProductSubcategoryID`.

**Declared foreign keys** — `ProductCategoryID` → `Production.ProductCategory(ProductCategoryID)`.

Subcategory revenue, units and estimated margin. Products can lack a subcategory assignment.

| Raw position | Source column | Source type | Description | Local column |
| ---: | --- | --- | --- | --- |
| 1 | `ProductSubcategoryID` | `SERIAL` | Subcategory key | `product_subcategory_id` |
| 2 | `ProductCategoryID` | `INT` | Parent category key | `product_category_id` |
| 3 | `Name` | `"Name"` | Subcategory name | `name` |
| 4 | `rowguid` | `uuid` | Source row identifier | `row_guid` |
| 5 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp | `modified_date` |

## Sales.SalesTerritory

Local table `analytics.sales_territory`.

One sales territory. Geographic rollups use country and territory group.

**Declared primary key** — `TerritoryID`.

**Declared foreign keys** — `CountryRegionCode` → `Person.CountryRegion(CountryRegionCode)`.

Territory revenue, orders and estimated margin from transactions. Snapshot sales and cost columns have no per-order attribution.

| Raw position | Source column | Source type | Description | Local column |
| ---: | --- | --- | --- | --- |
| 1 | `TerritoryID` | `SERIAL` | Territory key | `territory_id` |
| 2 | `Name` | `"Name"` | Territory name | `name` |
| 3 | `CountryRegionCode` | `varchar(3)` | Country or region code | `country_region_code` |
| 4 | `"group"` | `varchar(50)` | Territory grouping | `territory_group` |
| 5 | `SalesYTD` | `numeric` | Source year-to-date sales snapshot | `sales_ytd` |
| 6 | `SalesLastYear` | `numeric` | Source prior-year sales snapshot | `sales_last_year` |
| 7 | `CostYTD` | `numeric` | Source year-to-date cost snapshot | `cost_ytd` |
| 8 | `CostLastYear` | `numeric` | Source prior-year cost snapshot | `cost_last_year` |
| 9 | `rowguid` | `uuid` | Source row identifier | `row_guid` |
| 10 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp | `modified_date` |

## Production.ProductCostHistory

Local table `analytics.product_cost_history`.

One standard-cost effective period per product and start date.

**Declared primary key** — `ProductID, StartDate`.

**Declared foreign keys** — `ProductID` → `Production.Product(ProductID)`.

Estimated COGS, gross profit and margin. Match on order date within the effective period and validate gaps and overlaps. The history contains standard unit costs.

| Raw position | Source column | Source type | Description | Local column |
| ---: | --- | --- | --- | --- |
| 1 | `ProductID` | `INT` | Product key | `product_id` |
| 2 | `StartDate` | `TIMESTAMP` | Effective start timestamp | `start_date` |
| 3 | `EndDate` | `TIMESTAMP` | Effective end timestamp, open-ended when null | `end_date` |
| 4 | `StandardCost` | `numeric` | Effective standard unit cost | `standard_cost` |
| 5 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp | `modified_date` |
