# What is missing from the record

This package is built from the project's own files: the 27-block script, the SQL documentation, and the SQL handover document. Some parts of the database were created before that record begins, or were never written down. They are listed here in one place so nobody has to hunt for them, and so nothing is filled in by guesswork.

**Read this first: the package is not a from-scratch rebuild.** Two gaps block it, the `dw.FactSales` load statement and the `CREATE TABLE` statements for four dimensions. Everything else in the package can be run, verified and compared against a known result.

| # | Missing | What the record does contain | Effect on a rebuild | Where it is noted |
|---|---|---|---|---|
| 1 | The `INSERT ... SELECT` that loads `dw.FactSales` | Block 20 creates the table; SQL documentation 4.2 describes the joins, the derived columns and the verified 5,884 rows | `FactSales` cannot be built from the package | README section 9, and the description quoted below |
| 2 | `CREATE TABLE` for `DimDate`, `DimProduct`, `DimSupplier`, `DimWarehouse` | Block 17 truncates and reloads `DimProduct`; blocks 15, 18 and the views read all four | The four dimensions cannot be created from the package; column lists below are reconstructed from usage | README section 8, column lists below |
| 3 | `CREATE SCHEMA dw` | Tables are created as `dw.<name>`, so the schema existed before block 20 | The schema has to be created by hand before the `dw` blocks run | README section 4 |
| 4 | The `ALTER TABLE ... ADD CONSTRAINT` statements that created the first 9 foreign keys in `stg` | Block 4 lists them from the catalog, block 6 counts them, block 5 names and re-creates 4 of them | The staging keys have to be re-created from the listing, not from the package | README section 5 |
| 5 | How `DimDate` was generated, and how the margin past the last data date was chosen | The result: 487 rows, 2025-09-01 to 2026-12-31, no gaps, 2025-09-01 is a Monday | `DimDate` has to be built separately; the range and the Monday start are known | README section 8 |
| 6 | How `lead_time_is_estimated` and `reliability_is_estimated` were computed | The counts: 4 suppliers and 1 supplier | The flags can be checked, not reproduced | README section 8 |
| 7 | Why 90 purchase orders have no actual delivery date | The count and the resulting nulls in `FactPurchaseOrders` | Nothing to rebuild, a question that may come up in review | README section 9 |
| 8 | SQL Server version and edition, database collation, recovery model | The scripts use no version-specific syntax | A rebuild may hit a version difference | README section 3 |
| 9 | The seven source CSV files | Their names and the `dbo.*_temp` tables they were imported into | The files have to be supplied before block 2 | README, "Source Data Files (Not Included)" |

## The `dw.FactSales` load, in the record's own words

Item 1 above is the one gap inside the run order, so here is everything the sources say about it.

The project SQL documentation, section 4.2, describes what the load did:

> Measures calculated in the load: `revenue = quantity * unit_price`, `cost = quantity * unit_cost`, `gross_profit = quantity * (unit_price - unit_cost)`, `days_to_ship` and `days_to_deliver` as `DATEDIFF` from the order date.
>
> The load joined `stg.sales_orders` to `DimDate` (three times: order, ship, delivery with a LEFT JOIN), `DimProduct`, `DimWarehouse` and `DimCustomer`.
> Verification: `fact_rows = source_rows = 5884`.

That is a description, not the code. The block header in the script says `Create and load dw.FactSales (5,884 rows)`, which confirms the load ran, and the project's SQL handover document says the same thing this file does: the `INSERT` is missing from every source, only the description survives, and the code itself is not documented.

Why it is marked rather than reconstructed: the description is specific enough to suggest a query, and it is still not evidence. A reconstruction would be a guess wearing the shape of the original. A different join order, a different treatment of the nullable delivery date, or a different rounding on `DECIMAL(12,2)` all produce a statement that runs and is not the one that ran.

What has to happen before a from-scratch rebuild:

1. Recover the statement from the original working session: the SSMS query history, a saved `.sql` file from that session, or the query text behind the table in the working database.
2. Compare it with the description above and with the verified result: 5,884 fact rows from 5,884 source rows, and `SUM(revenue)` of 750.47M including cancelled orders, 711.98M excluding them (block 27).
3. Add it to `SupplyChainDB_SQL_Scripts.sql` next to `BLOCK 20`, and remove item 1 from this file.

## Column lists for the four dimensions, reconstructed from usage

These lists are **evidence of which columns the recorded scripts and views read**, not a table definition. Column order, data types and constraints are unknown, and a table may carry more columns than the ones listed. Do not treat this as DDL.

### `dw.DimDate` (487 rows)

| Column | Where the record uses it |
|---|---|
| `date_key` | Joined by `FactPurchaseOrders` (block 21), `FactInventory` (22) and `FactReturns` (23), and by the views through every `FactSales` date key (`order_date_key`, `ship_date_key`, `delivery_date_key` in `vw_SalesDetail`) |
| `full_date` | `MIN(full_date)` and `MAX(full_date)` in blocks 15 and 18; joined as `d.full_date = i.date` (inventory) and `p.actual_delivery_date` (purchase orders); the date used to look up 2025-09-01 |
| `day_name` | Block 18, `first_day_name` check |
| `day_of_week_number` | Block 18, `inventory_dates_not_monday` check, compared to 1 |
| `year_month` | `dw.vw_SalesDetail` and `dw.vw_ReturnsAnalysis` |
| `calendar_year` | `dw.vw_SalesDetail` |

### `dw.DimProduct` (80 rows)

| Column | Where the record uses it |
|---|---|
| `product_key` | Joined by `FactPurchaseOrders` (block 21), `FactInventory` (22) and `FactReturns` (23), and by `vw_SalesDetail`, `vw_InventoryStatus` and `vw_ReturnsAnalysis` through `FactSales` |
| `product_id` | The `INSERT` list in block 17; joins `p.product_id = ...` in blocks 21, 22, 23 and the views |
| `product_name` | Block 17 `INSERT` list; `vw_SalesDetail`, `vw_InventoryStatus`, `vw_ReturnsAnalysis` |
| `category` | Block 17 `INSERT` list; the three product views above; block 18 counts 5 distinct values |
| `sub_category` | Block 17 `INSERT` list; the three product views above |
| `unit_cost` | Block 17 `INSERT` list; block 18 sums it to 600,014.20; `FactInventory.stock_value` |
| `unit_price` | Block 17 `INSERT` list; block 18 sums it to 814,502.85; `FactReturns.return_value` |
| `unit_cost_is_estimated` | Block 17 `INSERT` list, set to 1 for `P0007`, `P0023`, `P0051`, `P0062`; summed in blocks 6 and 18 |

### `dw.DimSupplier` (12 rows)

| Column | Where the record uses it |
|---|---|
| `supplier_key` | Joined by `FactPurchaseOrders` and `vw_SupplierPerformance` |
| `supplier_id` | `INSERT`-side join `su.supplier_id = po.supplier_id` in block 21; selected and grouped in `vw_SupplierPerformance` |
| `supplier_name` | `vw_SupplierPerformance`, selected and grouped |
| `country` | `vw_SupplierPerformance`, selected and grouped |
| `lead_time_days` | `vw_SupplierPerformance` (aliased `promised_lead_days`) and its `GROUP BY`; block 18 sums it to 267.0 |
| `reliability_score` | `vw_SupplierPerformance` and its `GROUP BY`; block 18 sums it to 9.56 |
| `lead_time_is_estimated` | Block 18, `supplier_lead_flags`, expected 4 |
| `reliability_is_estimated` | Block 18, `supplier_rel_flags`, expected 1 |

### `dw.DimWarehouse` (5 rows)

| Column | Where the record uses it |
|---|---|
| `warehouse_key` | Joined by `FactPurchaseOrders` (block 21) and `FactInventory` (22), and by `vw_SalesDetail` and `vw_InventoryStatus` through `FactSales` |
| `warehouse_id` | Join `w.warehouse_id = i.warehouse_id` in block 22 and `w.warehouse_id = po.warehouse_id` in block 21 |
| `warehouse_name` | `vw_SalesDetail`, `vw_InventoryStatus` |
| `location` | `vw_SalesDetail`, `vw_InventoryStatus` |
| `capacity` | Block 18 sums it to 304,735; `vw_InventoryStatus` |

## What was recovered instead of guessed

Where the record is thin, the package says less rather than more:

- The ERD marks `PK` only where the script shows a primary key, so the four dimensions above carry no `PK` marker. `dw` carries no `FK` marker anywhere, because it has no foreign key constraints.
- The staging layer is documented as having 10 foreign keys, and only the 5 that are named in the script are named in the package. Which column pairs the other 5 cover is not written down anywhere.
- The row count of `dw.FactSales` is attributed to the SQL documentation, not to a script, because no script in the package produces it.
