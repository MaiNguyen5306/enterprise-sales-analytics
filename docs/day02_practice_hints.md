# Day 2 guided SQL practice notes

Use the [guided exercise file](../sql/practice/day02.sql), [schema reference](database_schema.md), and [column dictionary](data_dictionary.md) to review the queries.

1. A row limit without an explicit sort gives a sample with no guaranteed ordering.
2. Selecting specific columns keeps the result focused on the fields you need.
3. The price filter uses a strict comparison, so a list price of exactly 1,000 falls outside it.
4. A descending sort places the largest prices first. Equal prices can appear in any order.
5. The distinct values come from order headers, so they describe territories recorded on orders.
6. Count rows at line grain, count distinct order IDs to get orders, and count distinct customer IDs on headers to get purchasing customers.
7. Put the calculated expression in the SELECT list. Quantity times unit price is the line amount before discounts.
8. A left join preserves customers without a match. Filter the right-hand order ID for NULL to identify them.
