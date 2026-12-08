# Initial data inventory

The files below are under `data/raw/adventureworks/data/`. All nine were parsed as UTF-8, tab-delimited CSV with standard double-quote handling and no header. Counts represent parsed records. Every record in each file had the expected field count. The conversion's `\copy` statements confirm the tab delimiter and headerless format for the eight core files. Empty fields need to retain the source CSV null semantics when loaded.

| File | Source table or role | Records | Raw columns | Verified date range |
| --- | --- | ---: | ---: | --- |
| `SalesOrderHeader.csv` | `Sales.SalesOrderHeader` | 31,465 | 26 | Order 2011-05-31 to 2014-06-30. Due 2011-06-12 to 2014-07-12. Ship 2011-06-07 to 2014-07-07. |
| `SalesOrderDetail.csv` | `Sales.SalesOrderDetail` | 121,317 | 11 | Order date inherited from header |
| `Customer.csv` | `Sales.Customer` | 19,820 | 7 | Account dimension |
| `Product.csv` | `Production.Product` | 504 | 25 | Sell start 2008-04-30 to 2013-05-30. Populated sell end 2012-05-29 to 2013-05-29. Discontinued date empty throughout. |
| `ProductCategory.csv` | `Production.ProductCategory` | 4 | 4 | Category dimension |
| `ProductSubcategory.csv` | `Production.ProductSubcategory` | 37 | 5 | Subcategory dimension |
| `SalesTerritory.csv` | `Sales.SalesTerritory` | 10 | 10 | Territory dimension |
| `ProductCostHistory.csv` | `Production.ProductCostHistory` | 395 | 5 | Start 2011-05-31 to 2013-05-30. Populated end 2012-05-29 to 2013-05-29. |
| `AWBuildVersion.csv` | Build metadata | 1 | 4 | Build 12.0.1800 |

The pinned tree contains `Person.csv` and `Store.csv`. Customer key presence supports the proposed segmentation, so these optional files were left upstream. Other supporting files, including CurrencyRate, SpecialOfferProduct and address data, were outside the Day 1 subset. All eight required CSVs and the conversion DDL were retrieved.

## Initial quality checks

- The observed order window leaves 2011 and 2014 partial. Validate month continuity before treating 2012 and 2013 as complete.
- All 31,465 headers have status 5, documented as shipped. The observed line discount spans 0 to 0.40.
- A preliminary match on ProductID and inclusive cost-date boundaries, with empty end dates treated as open-ended, found one cost row for 121,253 order lines and none for 64. No order line matched multiple cost periods in this check. Verify boundary conventions and quantify revenue coverage before publishing estimated profit.
- There are 209 products with an empty subcategory field and 17,489 headers with an empty currency rate field (corrected on Day 2). Currency basis remains open.
- The import column counts include three fields dropped by upstream DDL after loading. See the [data dictionary](data_dictionary.md).
- Day 2 verified primary key uniqueness and in-scope referential integrity. Subtotal reconciliation remains pending. See the [import validation results](import_validation.md).
