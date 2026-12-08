# Database schema

The local database is `adventureworks_analytics`. All tables are in the `analytics` schema. Use schema-qualified names in queries.

## Tables, keys and grain

Each parent can have zero or many child rows. A required child foreign key identifies exactly one parent. A nullable foreign key identifies zero or one parent.

| Local table | Upstream table | Grain | Primary key | In-scope foreign keys |
| --- | --- | --- | --- | --- |
| `analytics.sales_territory` | `Sales.SalesTerritory` | One sales territory | `territory_id` | None |
| `analytics.customer` | `Sales.Customer` | One customer account | `customer_id` | `territory_id` → `sales_territory.territory_id` (optional) |
| `analytics.product_category` | `Production.ProductCategory` | One product category | `product_category_id` | None |
| `analytics.product_subcategory` | `Production.ProductSubcategory` | One subcategory | `product_subcategory_id` | `product_category_id` → `product_category.product_category_id` |
| `analytics.product` | `Production.Product` | One catalog product | `product_id` | `product_subcategory_id` → `product_subcategory.product_subcategory_id` (optional) |
| `analytics.product_cost_history` | `Production.ProductCostHistory` | One standard-cost period per product and start timestamp | `(product_id, start_date)` | `product_id` → `product.product_id` |
| `analytics.sales_order_header` | `Sales.SalesOrderHeader` | One order | `sales_order_id` | `customer_id` → `customer.customer_id`, `territory_id` → `sales_territory.territory_id` (optional) |
| `analytics.sales_order_detail` | `Sales.SalesOrderDetail` | One line on an order | `(sales_order_id, sales_order_detail_id)` | `sales_order_id` → `sales_order_header.sales_order_id`, `product_id` → `product.product_id` |

The direct order-line product FK is a local constraint for product analysis. Upstream, order lines reference the special-offer/product bridge with a composite FK. Local FKs use PostgreSQL's default `NO ACTION`, including for order deletion, to protect snapshot relationships.

```mermaid
erDiagram
    sales_territory |o..o{ customer : "account territory"
    sales_territory |o..o{ sales_order_header : "order territory"
    customer ||..o{ sales_order_header : places
    sales_order_header ||--o{ sales_order_detail : contains
    product ||..o{ sales_order_detail : appears_on
    product_category ||..o{ product_subcategory : contains
    product_subcategory |o..o{ product : classifies
    product ||--o{ product_cost_history : has
```

## Source-to-local mapping

All columns use unquoted lowercase snake_case. Examples include `SalesOrderID` → `sales_order_id`, `SubTotal` → `subtotal`, `TaxAmt` → `tax_amount`, and `"group"` → `territory_group`. The [data dictionary](data_dictionary.md) maps every raw position to its local column.

Local `integer` keys preserve upstream `serial` values without generated sequences. Domain types use their PostgreSQL base types and lengths. Source timestamps are timezone-free and financial values use exact `numeric`. The snapshot uses imported values rather than source-generated defaults. It retains the source fields `customer.account_number`, `sales_order_header.sales_order_number`, and `sales_order_detail.line_total`, which the upstream installer drops after load. Source-supplied totals remain available for later reconciliation.

## External foreign keys intentionally omitted

The following identifiers are retained. Their upstream parent tables are outside the eight-table subset.

| Local table | Retained columns | Upstream parent |
| --- | --- | --- |
| `customer` | `person_id`, `store_id` | `Person.Person(BusinessEntityID)`, `Sales.Store(BusinessEntityID)` |
| `product` | `size_unit_measure_code`, `weight_unit_measure_code` | `Production.UnitMeasure(UnitMeasureCode)` |
| `product` | `product_model_id` | `Production.ProductModel(ProductModelID)` |
| `sales_territory` | `country_region_code` | `Person.CountryRegion(CountryRegionCode)` |
| `sales_order_header` | `bill_to_address_id`, `ship_to_address_id` | `Person.Address(AddressID)` |
| `sales_order_header` | `credit_card_id` | `Sales.CreditCard(CreditCardID)` |
| `sales_order_header` | `currency_rate_id` | `Sales.CurrencyRate(CurrencyRateID)` |
| `sales_order_header` | `sales_person_id` | `Sales.SalesPerson(BusinessEntityID)` |
| `sales_order_header` | `ship_method_id` | `Purchasing.ShipMethod(ShipMethodID)` |
| `sales_order_detail` | `(special_offer_id, product_id)` | `Sales.SpecialOfferProduct(SpecialOfferID, ProductID)` |

## Historical cost matching

Join order lines to headers for `order_date`. Match history by `product_id` and the effective interval using `start_date <= order_date` and either `end_date >= order_date` or a NULL end date. This inclusive rule was used for the Day 2 coverage check. Joining on product alone can multiply rows because a product can have several cost periods. Keep the composite line key when counting matches, report missing coverage, and investigate ambiguous matches before using costs in a KPI. The history stores standard costs.
