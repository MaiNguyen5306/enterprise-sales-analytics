# Data dictionary

The pinned [conversion DDL](https://github.com/morenoh149/postgresDBSamples/blob/2bdc9539762092912655e1b82b7433d3151389dc/adventureworks/install.sql) defines the columns in their raw file order. Table and column names appear in source spelling below. PostgreSQL folds unquoted identifiers to lowercase. `serial` creates an integer with a sequence default. `timestamp` is without time zone. The source domains `Name`, `Flag`, `OrderNumber` and `AccountNumber` use `varchar(50)`, `boolean`, `varchar(25)` and `varchar(15)`, respectively.

Primary and foreign keys below are declarations in the upstream DDL. Constraint enforcement and data integrity require verification after loading. References outside the scoped subset describe upstream schema only.

## Sales.SalesOrderHeader

One sales order. Dates, eligibility, customer, territory and reconciliation totals.

**Declared primary key** — `SalesOrderID`.

**Declared foreign keys** — `BillToAddressID` → `Person.Address(AddressID)`, `ShipToAddressID` → `Person.Address(AddressID)`, `CreditCardID` → `Sales.CreditCard(CreditCardID)`, `CurrencyRateID` → `Sales.CurrencyRate(CurrencyRateID)`, `CustomerID` → `Sales.Customer(CustomerID)`, `SalesPersonID` → `Sales.SalesPerson(BusinessEntityID)`, `ShipMethodID` → `Purchasing.ShipMethod(ShipMethodID)`, `TerritoryID` → `Sales.SalesTerritory(TerritoryID)`.

Revenue reconciliation, distinct orders, average order value and YoY growth. Territory and currency rate may be absent. Header values repeat across line joins.

| Raw position | Column | Source type | Description |
| ---: | --- | --- | --- |
| 1 | `SalesOrderID` | `SERIAL` | Internal order key |
| 2 | `RevisionNumber` | `smallint` | Revision counter |
| 3 | `OrderDate` | `TIMESTAMP` | Order timestamp |
| 4 | `DueDate` | `TIMESTAMP` | Promised due timestamp |
| 5 | `ShipDate` | `TIMESTAMP` | Shipment timestamp |
| 6 | `Status` | `smallint` | Order status code |
| 7 | `OnlineOrderFlag` | `"Flag"` | Online channel indicator |
| 8 | `SalesOrderNumber` | `VARCHAR(23)` | Source order reference (import-only, dropped after load) |
| 9 | `PurchaseOrderNumber` | `"OrderNumber"` | Customer purchase order reference |
| 10 | `AccountNumber` | `"AccountNumber"` | Account reference |
| 11 | `CustomerID` | `INT` | Customer key |
| 12 | `SalesPersonID` | `INT` | Sales representative key |
| 13 | `TerritoryID` | `INT` | Order territory key |
| 14 | `BillToAddressID` | `INT` | Billing address key |
| 15 | `ShipToAddressID` | `INT` | Shipping address key |
| 16 | `ShipMethodID` | `INT` | Shipping method key |
| 17 | `CreditCardID` | `INT` | Card reference key |
| 18 | `CreditCardApprovalCode` | `varchar(15)` | Payment approval reference |
| 19 | `CurrencyRateID` | `INT` | Currency rate key |
| 20 | `SubTotal` | `numeric` | Net merchandise subtotal |
| 21 | `TaxAmt` | `numeric` | Order tax |
| 22 | `Freight` | `numeric` | Order freight |
| 23 | `TotalDue` | `numeric` | Source amount due including charges |
| 24 | `Comment` | `varchar(128)` | Order comment |
| 25 | `rowguid` | `uuid` | Source row identifier |
| 26 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp |

## Sales.SalesOrderDetail

One line on a sales order. Quantity, product, selling price and discount.

**Declared primary key** — `SalesOrderID, SalesOrderDetailID`.

**Declared foreign keys** — `SalesOrderID` → `Sales.SalesOrderHeader(SalesOrderID)`, `SpecialOfferID, ProductID` → `Sales.SpecialOfferProduct(SpecialOfferID, ProductID)`.

Net sales, units, estimated COGS and estimated margin. Recompute extension after the import-only LineTotal is dropped.

For product analysis, join `ProductID` to `Production.Product.ProductID` and verify that every line has a match. The declared line FK uses the offer/product bridge.

| Raw position | Column | Source type | Description |
| ---: | --- | --- | --- |
| 1 | `SalesOrderID` | `INT` | Parent order key |
| 2 | `SalesOrderDetailID` | `SERIAL` | Order-line key |
| 3 | `CarrierTrackingNumber` | `varchar(25)` | Shipment tracking reference |
| 4 | `OrderQty` | `smallint` | Units ordered |
| 5 | `ProductID` | `INT` | Product key |
| 6 | `SpecialOfferID` | `INT` | Special offer key |
| 7 | `UnitPrice` | `numeric` | Unit selling price |
| 8 | `UnitPriceDiscount` | `numeric` | Fractional unit discount |
| 9 | `LineTotal` | `numeric` | Source extended line amount (import-only, dropped after load) |
| 10 | `rowguid` | `uuid` | Source row identifier |
| 11 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp |

## Sales.Customer

One customer account. Segment from person and store key presence.

**Declared primary key** — `CustomerID`.

**Declared foreign keys** — `PersonID` → `Person.Person(BusinessEntityID)`, `StoreID` → `Sales.Store(BusinessEntityID)`, `TerritoryID` → `Sales.SalesTerritory(TerritoryID)`.

Segment revenue, order frequency and order value. Both association keys can occur together. Customer territory can differ from sales territory.

| Raw position | Column | Source type | Description |
| ---: | --- | --- | --- |
| 1 | `CustomerID` | `SERIAL` | Customer account key |
| 2 | `PersonID` | `INT` | Associated person key |
| 3 | `StoreID` | `INT` | Associated store key |
| 4 | `TerritoryID` | `INT` | Account territory key |
| 5 | `AccountNumber` | `VARCHAR` | Source account reference (import-only, dropped after load) |
| 6 | `rowguid` | `uuid` | Source row identifier |
| 7 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp |

## Production.Product

One catalog product. Descriptive attributes and classification keys.

**Declared primary key** — `ProductID`.

**Declared foreign keys** — `SizeUnitMeasureCode` → `Production.UnitMeasure(UnitMeasureCode)`, `WeightUnitMeasureCode` → `Production.UnitMeasure(UnitMeasureCode)`, `ProductModelID` → `Production.ProductModel(ProductModelID)`, `ProductSubcategoryID` → `Production.ProductSubcategory(ProductSubcategoryID)`.

Product revenue, units and estimated margin. Current standard cost and list price are catalog values. Subcategory can be missing.

| Raw position | Column | Source type | Description |
| ---: | --- | --- | --- |
| 1 | `ProductID` | `SERIAL` | Product key |
| 2 | `Name` | `"Name"` | Product display name |
| 3 | `ProductNumber` | `varchar(25)` | Catalog product code |
| 4 | `MakeFlag` | `"Flag"` | Manufactured in-house indicator |
| 5 | `FinishedGoodsFlag` | `"Flag"` | Finished goods indicator |
| 6 | `Color` | `varchar(15)` | Product color |
| 7 | `SafetyStockLevel` | `smallint` | Safety stock quantity |
| 8 | `ReorderPoint` | `smallint` | Inventory reorder threshold |
| 9 | `StandardCost` | `numeric` | Catalog standard unit cost |
| 10 | `ListPrice` | `numeric` | Catalog list price |
| 11 | `Size` | `varchar(5)` | Size value |
| 12 | `SizeUnitMeasureCode` | `char(3)` | Size unit code |
| 13 | `WeightUnitMeasureCode` | `char(3)` | Weight unit code |
| 14 | `Weight` | `decimal(8, 2)` | Product weight |
| 15 | `DaysToManufacture` | `INT` | Manufacturing lead time in days |
| 16 | `ProductLine` | `char(2)` | Product line code |
| 17 | `Class` | `char(2)` | Product class code |
| 18 | `Style` | `char(2)` | Product style code |
| 19 | `ProductSubcategoryID` | `INT` | Subcategory key |
| 20 | `ProductModelID` | `INT` | Model key |
| 21 | `SellStartDate` | `TIMESTAMP` | First sellable timestamp |
| 22 | `SellEndDate` | `TIMESTAMP` | Last sellable timestamp |
| 23 | `DiscontinuedDate` | `TIMESTAMP` | Discontinuation timestamp |
| 24 | `rowguid` | `uuid` | Source row identifier |
| 25 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp |

## Production.ProductCategory

One top-level product category.

**Declared primary key** — `ProductCategoryID`.

**Declared foreign keys** — None.

Category revenue, units and estimated margin. Lines without a complete product hierarchy need an unknown category.

| Raw position | Column | Source type | Description |
| ---: | --- | --- | --- |
| 1 | `ProductCategoryID` | `SERIAL` | Category key |
| 2 | `Name` | `"Name"` | Category name |
| 3 | `rowguid` | `uuid` | Source row identifier |
| 4 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp |

## Production.ProductSubcategory

One product subcategory with a parent category.

**Declared primary key** — `ProductSubcategoryID`.

**Declared foreign keys** — `ProductCategoryID` → `Production.ProductCategory(ProductCategoryID)`.

Subcategory revenue, units and estimated margin. Products can lack a subcategory assignment.

| Raw position | Column | Source type | Description |
| ---: | --- | --- | --- |
| 1 | `ProductSubcategoryID` | `SERIAL` | Subcategory key |
| 2 | `ProductCategoryID` | `INT` | Parent category key |
| 3 | `Name` | `"Name"` | Subcategory name |
| 4 | `rowguid` | `uuid` | Source row identifier |
| 5 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp |

## Sales.SalesTerritory

One sales territory. Geographic rollups use country and territory group.

**Declared primary key** — `TerritoryID`.

**Declared foreign keys** — `CountryRegionCode` → `Person.CountryRegion(CountryRegionCode)`.

Territory revenue, orders and estimated margin from transactions. Snapshot sales and cost columns have no per-order attribution.

| Raw position | Column | Source type | Description |
| ---: | --- | --- | --- |
| 1 | `TerritoryID` | `SERIAL` | Territory key |
| 2 | `Name` | `"Name"` | Territory name |
| 3 | `CountryRegionCode` | `varchar(3)` | Country or region code |
| 4 | `"group"` | `varchar(50)` | Territory grouping |
| 5 | `SalesYTD` | `numeric` | Source year-to-date sales snapshot |
| 6 | `SalesLastYear` | `numeric` | Source prior-year sales snapshot |
| 7 | `CostYTD` | `numeric` | Source year-to-date cost snapshot |
| 8 | `CostLastYear` | `numeric` | Source prior-year cost snapshot |
| 9 | `rowguid` | `uuid` | Source row identifier |
| 10 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp |

## Production.ProductCostHistory

One standard-cost effective period per product and start date.

**Declared primary key** — `ProductID, StartDate`.

**Declared foreign keys** — `ProductID` → `Production.Product(ProductID)`.

Estimated COGS, gross profit and margin. Match on order date within the effective period and validate gaps and overlaps. The history contains standard unit costs.

| Raw position | Column | Source type | Description |
| ---: | --- | --- | --- |
| 1 | `ProductID` | `INT` | Product key |
| 2 | `StartDate` | `TIMESTAMP` | Effective start timestamp |
| 3 | `EndDate` | `TIMESTAMP` | Effective end timestamp, open-ended when null |
| 4 | `StandardCost` | `numeric` | Effective standard unit cost |
| 5 | `ModifiedDate` | `TIMESTAMP` | Last modification timestamp |
