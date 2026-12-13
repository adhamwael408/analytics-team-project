# Supply Chain & Inventory Analytics: Database

SQL Server database for a supply-chain analytics project. It holds the cleaned source tables in a staging schema, a star schema built on top of them, and the SQL that creates, loads and verifies both.

This folder is the database part of the project. Every table name, column name, row count and result in this document comes from the script in `SupplyChainDB_SQL_Scripts.sql` or from the project's SQL documentation. Nothing here is estimated or filled in. Where a fact could not be confirmed from those sources it is marked **Needs review** and left open rather than assumed.

| File | Contents |
|---|---|
| `SupplyChainDB_SQL_Scripts.sql` | The full script: all 27 blocks in the order they were run |
| `Data_Quality_Checks/` | The checks as runnable SQL, and their documented results |
| `ERD/star_schema.png` | The star-schema diagram, rendered. The Mermaid source is embedded in section 7 |
| `MISSING_FROM_RECORD.md` | Everything the sources do not contain, in one list, with the dimension column lists that can be evidenced from usage |

Reading conventions used throughout: `stg` is the staging schema and `dw` is the star-schema schema. "Block 5" means the section headed `BLOCK 5:` inside `SupplyChainDB_SQL_Scripts.sql`, which is the fifth step of the run order.

## Source Data Files (Not Included)

The database is built from seven CSV files. They are not in this package and are not published with it.

| Expected file | Imported into |
|---|---|
| `sales_orders` | `dbo.sales_orders_temp` |
| `purchase_orders` | `dbo.purchase_orders_temp` |
| `inventory` | `dbo.inventory_temp` |
| `returns` | `dbo.returns_temp` |
| `products` | `dbo.products_temp` |
| `suppliers` | `dbo.suppliers_temp` |
| `warehouses` | `dbo.warehouses_temp` |

An eighth file, an updated copy of the sales orders used by blocks 8 to 10, was imported into `dbo.[dbo.sales_orders_updated_temp]`.

Put the files in a local folder next to this repository, for example `../data/`, and import each one into the matching `dbo.*_temp` table with SSMS Import Flat File before running block 2. They come from the project's own data folder. No download link is given here, because the files are not hosted anywhere public.

The record shows the `dbo.*_temp` table each file was imported into, not the file names themselves, so the names above are the expected ones.

## 1. Database Overview

`SupplyChainDB` is a single SQL Server database that turns seven flat files into a reporting model.

- Seven source tables are loaded into a staging schema, `stg`, with explicit column types and primary and foreign keys. This is the data as delivered, after cleaning, and it is not modified afterwards.
- Nine tables are built in `dw` from the staging tables: five dimensions and four fact tables, joined by integer surrogate keys.
- Four views in `dw` flatten the facts with their dimensions. They are used for checks and for cross-checking figures, and the report does not use them.
- Final object count: **16 tables** (7 in `stg`, 9 in `dw`) and **4 views** in `dw`. No other schemas hold tables.

Row counts, as verified by the blocks listed:

| Schema | Table | Rows | Verified by |
|---|---|---|---|
| `stg` | `suppliers` | 12 | Block 3 |
| `stg` | `warehouses` | 5 | Block 3 |
| `stg` | `products` | 80 | Block 3 |
| `stg` | `inventory` | 10,600 | Block 3 |
| `stg` | `purchase_orders` | 1,800 | Block 3 |
| `stg` | `sales_orders` | 5,884 | Block 11 (5,876 at block 3, before the 8 missing orders were added) |
| `stg` | `returns` | 295 | Block 3 |
| `dw` | `DimDate` | 487 | Block 18 |
| `dw` | `DimProduct` | 80 | Block 18 |
| `dw` | `DimSupplier` | 12 | Block 18 |
| `dw` | `DimWarehouse` | 5 | Block 18 |
| `dw` | `DimCustomer` | 2,246 (2,245 customers plus the `UNKNOWN` row) | Block 19 |
| `dw` | `FactSales` | 5,884 | Project SQL documentation, section 4.2 |
| `dw` | `FactPurchaseOrders` | 1,800, of which 90 have no actual delivery date | Block 21 |
| `dw` | `FactInventory` | 10,600 | Block 22 |
| `dw` | `FactReturns` | 295, of which 20 are flagged `exceeds_order_qty` | Block 23 |

Every fact table has the same row count as its staging source, so no rows were lost or duplicated in the warehouse build.

## 2. Database Architecture

Three layers, each with one job.

```
Seven source CSV files
        |
        v
dbo.*_temp            eight temporary tables created by the SSMS Import Flat File step
        |
        v
stg.*                 seven typed tables, primary and foreign keys, source shape
        |
        v
dw.*                  five dimensions and four fact tables, integer surrogate keys
        |
        +--> dw.vw_*  four views for checks and cross-checking
        |
        +--> Power BI imports the nine dw tables (section 14)
```

| Layer | Schema | Job | Shape |
|---|---|---|---|
| Staging | `stg` | Keep the delivered data, typed and keyed, unchanged after load | Business keys, one row per source record |
| Warehouse | `dw` | Model the data for reporting | Star schema, surrogate keys, computed measures |
| Views | `dw.vw_*` | Read a fact together with its dimensions in one row | Denormalised, read only |

The rules the build follows:

1. `stg` is loaded once and then read only. No `DROP` or `DELETE` ran against it after the load.
2. Each fact table holds one row per business event, at its own grain, and points at dimensions with integer keys.
3. Every write was verified against the source before the next step ran, by row count or by a comparison query.
4. Anything that changes several tables at once runs inside a transaction, so a failure leaves the database unchanged rather than half-fixed.

The temporary `dbo.*_temp` tables were dropped at the end, after a verified backup, so the final database holds only the two schemas above.

## 3. Technology Stack

| Component | Used for |
|---|---|
| Microsoft SQL Server | Database engine. All objects are T-SQL tables, views and constraints |
| SQL Server Management Studio (SSMS) | Import Flat File wizard for the CSVs, query execution, Object Explorer, backup and restore |
| T-SQL features | Schemas, `IDENTITY` surrogate keys, primary key, unique and foreign key constraints, explicit transactions with `XACT_ABORT`, `EXCEPT` for row comparison, `UNION ALL` check queries, `CAST` and `NULLIF` for type conversion, `DATEDIFF` for lead and delay days, `INFORMATION_SCHEMA` and `sys` catalog queries, views, `BACKUP DATABASE` with `RESTORE VERIFYONLY` |
| Mermaid | ERD source, embedded in section 7 as a code block that GitHub renders |
| Power BI Desktop | Consumer of the nine `dw` tables, described in section 14 |

> **Needs review:** the SQL Server version and edition, the database collation and the recovery model are not recorded in any of the source files. The scripts use no version-specific syntax, but the exact version they were tested on is not documented. See `MISSING_FROM_RECORD.md`, item 8.

## 4. Database Configuration

| Setting | Value | Source |
|---|---|---|
| Database name | `SupplyChainDB` | Every script opens with `USE SupplyChainDB` |
| Schemas in use | `stg` for staging, `dw` for the star schema | Blocks 1 and 20 to 24 |
| Tables | 16: 7 in `stg`, 9 in `dw` | Block 26 lists the tables after cleanup |
| Views | 4, all in `dw` | Block 24 |
| Temporary tables | 8 in `dbo`, created by the import step and dropped at the end | Blocks 2 and 26 |

Naming conventions:

| Object | Convention | Example |
|---|---|---|
| Staging table | Source entity name, plural, snake case | `stg.purchase_orders` |
| Dimension | `Dim` plus the entity | `dw.DimProduct` |
| Fact | `Fact` plus the business event | `dw.FactPurchaseOrders` |
| Surrogate key | Entity plus `_key`, `INT IDENTITY` | `dw.DimProduct.product_key` |
| Business key | Source column name, `VARCHAR` | `dw.DimProduct.product_id` |
| Date key in a fact | Role plus `_date_key` or `date_key` | `dw.FactSales.ship_date_key` |
| View | `vw_` plus the content | `dw.vw_ReturnsAnalysis` |

Type conventions:

- Business keys are `VARCHAR`, because they carry a prefix (`P0063`, `SO000286`) and are never used for arithmetic.
- Surrogate keys are `INT IDENTITY`. They are what the facts store.
- Money is `DECIMAL`: `DECIMAL(10,2)` for unit cost and price, `DECIMAL(12,2)` for revenue, cost, profit and return value, `DECIMAL(14,2)` for stock value.
- Dates are `DATE`. There is no time component anywhere in the data.
- Yes/no flags are `BIT`.
- Every column is `NOT NULL` unless the source can genuinely be empty. The nullable columns are `delivery_date`, `actual_delivery_date`, `quantity_received` and the keys and measures derived from them.

No connection strings, server names or credentials are stored in this folder. The `dw` schema itself is not created by any script in the record, because the tables are created as `dw.<name>` and the schema existed first (see `MISSING_FROM_RECORD.md`, item 3).

## 5. Staging Layer

Seven tables in `stg`, created empty by block 1 and loaded by block 2 from the temporary import tables. Each load is wrapped in `IF NOT EXISTS (SELECT 1 FROM ...)`, so running the script twice cannot double-load a table.

### `stg.suppliers` (12 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `supplier_id` | `VARCHAR(10)` | no | Business key |
| `supplier_name` | `VARCHAR(50)` | no | |
| `country` | `VARCHAR(30)` | no | |
| `lead_time_days` | `DECIMAL(5,1)` | no | Promised lead time |
| `reliability_score` | `DECIMAL(3,2)` | no | Scale 0 to 1, checked in block 13 |

### `stg.warehouses` (5 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `warehouse_id` | `VARCHAR(10)` | no | Business key |
| `warehouse_name` | `VARCHAR(50)` | no | |
| `location` | `VARCHAR(60)` | no | |
| `capacity` | `INT` | no | Sum over the 5 warehouses is 304,735 (block 18) |

### `stg.products` (80 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `product_id` | `VARCHAR(10)` | no | Business key, `P0001` to `P0080` |
| `product_name` | `VARCHAR(60)` | no | |
| `category` | `VARCHAR(40)` | no | 5 distinct values (block 18) |
| `sub_category` | `VARCHAR(40)` | no | |
| `unit_cost` | `DECIMAL(10,2)` | no | Sum 600,014.20 (block 18) |
| `unit_price` | `DECIMAL(10,2)` | no | Sum 814,502.85 (block 18) |
| `supplier_id` | `VARCHAR(10)` | no | Supplier of the product |

### `stg.inventory` (10,600 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `inventory_id` | `VARCHAR(15)` | no | Business key |
| `product_id` | `VARCHAR(10)` | no | |
| `warehouse_id` | `VARCHAR(10)` | no | |
| `date` | `DATE` | no | Weekly snapshot. Every snapshot date in the table is a Monday (block 18) |
| `stock_on_hand` | `INT` | no | |
| `reorder_point` | `INT` | no | |
| `safety_stock` | `INT` | no | Never above the reorder point (block 13) |

### `stg.purchase_orders` (1,800 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `po_id` | `VARCHAR(15)` | no | Business key |
| `product_id` | `VARCHAR(10)` | no | |
| `supplier_id` | `VARCHAR(10)` | no | |
| `warehouse_id` | `VARCHAR(10)` | no | |
| `order_date` | `DATE` | no | |
| `expected_delivery_date` | `DATE` | no | |
| `actual_delivery_date` | `DATE` | yes | 90 rows have no value (block 21) |
| `quantity_ordered` | `INT` | no | |
| `quantity_received` | `INT` | yes | |
| `status` | `VARCHAR(25)` | no | |
| `qty_received_imputed` | `BIT` | no | Marks a `quantity_received` that was filled in rather than received |

### `stg.sales_orders` (5,884 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `order_id` | `VARCHAR(15)` | no | Business key |
| `product_id` | `VARCHAR(10)` | no | |
| `warehouse_id` | `VARCHAR(10)` | no | |
| `customer_id` | `VARCHAR(15)` | no | `UNKNOWN` is a valid value and is kept as its own customer |
| `order_date` | `DATE` | no | |
| `ship_date` | `DATE` | no | |
| `delivery_date` | `DATE` | yes | |
| `quantity` | `INT` | no | |
| `status` | `VARCHAR(20)` | no | Includes `Cancelled` and `Delayed` |

### `stg.returns` (295 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `return_id` | `VARCHAR(15)` | no | Business key |
| `order_id` | `VARCHAR(15)` | no | The order returned. `FK_returns_sales_orders` (block 12) |
| `product_id` | `VARCHAR(10)` | no | |
| `return_date` | `DATE` | no | |
| `reason` | `VARCHAR(30)` | no | |
| `quantity` | `INT` | no | 20 rows are larger than the ordered quantity (section 13) |

### Keys in `stg`

- Each staging table has a primary key on its business key. Block 4 lists them from the catalog; the constraint names are not written out in the recorded script.
- The staging layer carries **10 foreign key constraints**: 9 created with the staging keys, and `FK_returns_sales_orders` added later by block 12.
- Five of the ten are named in the recorded script: `FK_inventory_products`, `FK_po_products`, `FK_sales_products` and `FK_returns_products` (block 5, dropped and re-created around the `product_id` fix), and `FK_returns_sales_orders` (block 12).
- Block 6 checks that the count is 9 and that none of them is untrusted at that point in the run order.

No other relationship is described here as existing. Where a column looks like a foreign key but no constraint is named in the record, this document says nothing about it, so `stg.products.supplier_id`, for example, is listed as the supplier of the product and not as a relationship.

> **Needs review:** the `ALTER TABLE ... ADD CONSTRAINT` statements that created the first 9 foreign keys are not part of the recorded script, only the query that lists them (block 4) and the count that verifies them (block 6). Which column pairs the other five cover is not written down anywhere, so it is not documented here. See `MISSING_FROM_RECORD.md`, item 4.

## 6. Data Preparation & Validation

The data arrived as CSV exports and was imported with the SSMS Import Flat File wizard into eight temporary tables in `dbo`. The wizard's type guesses caused the first problem below; everything after it is a correction or a verification.

| # | Issue found | What was done | How it was verified | Script |
|---|---|---|---|---|
| 1 | The wizard read `product_id` as a number, so `P0063` landed in `stg` as `63.00` | One transaction: drop the four product foreign keys, rewrite `product_id` in the five tables that carry it as `P` plus four digits, re-create the keys | 0 rows outside the `P0000` pattern, ID range `P0001` to `P0080`, all 9 keys back and trusted | 05, 06 |
| 2 | Eight sales orders were missing from `stg.sales_orders`, which left eight returns pointing at orders that no longer existed | Compared the original 5,876 rows with the updated sales file using `EXCEPT`, then checked each missing order against the fixed file on six rules (product exists, warehouse exists, quantity covers the return, status is not Cancelled, order date before return date, return product matches) before inserting | 0 mismatched original rows; 8 rows inserted; 5,884 orders total; 0 duplicate orders; 0 orphan returns | 08, 09, 10, 11 |
| 3 | Returns had no enforced link to sales orders | Added `FK_returns_sales_orders`, but only if the orphan count was already 0 | `FK added`; 10 foreign keys in `stg`; 0 orphans | 12 |
| 4 | Unknown quality problems across the staging tables | Ran 13 checks covering dates, quantities and flags | 12 checks returned 0; check 9 returned 20 rows, kept and flagged | 13, 14 |

The eight orders in step 2 are `SO000286`, `SO000352`, `SO000587`, `SO001104`, `SO001580`, `SO003703`, `SO004395` and `SO005290`. They were missing because the cleaning step dropped rows whose quantity was zero in the raw data, which broke the link from eight returns. The project's SQL handover records that the eight rows came back in the updated sales file and were tracked under the name `FIX-9` in the cleaning work.

Type handling in the load (block 2):

- Every column is cast explicitly. The wizard's inferred types are never trusted.
- Empty strings are turned into `NULL` with `NULLIF(CAST(col AS VARCHAR(30)), '')` before the date and integer casts, so a blank delivery date stays blank instead of failing the cast.
- Quantities arrive as decimals and are cast to `INT` through `DECIMAL(12,1)`, which drops a trailing `.0` rather than rounding.
- All dates are cast to `DATE`.

Transactions and safety:

- The `product_id` fix and the 8-order insert each run inside a transaction with `SET XACT_ABORT ON`, so any error rolls the whole thing back.
- The insert transaction is committed by a separate block (block 11) that must run in the same session, and it verifies the row count and that no transaction is left open.
- The temporary import tables are only dropped after a backup that was verified with `RESTORE VERIFYONLY` (1,738 pages, backup set valid), and the drop is guarded by a check that no foreign key points at a `dbo` table.

## 7. Star Schema Design

Five dimensions and four fact tables. Each fact table exists because its event has its own grain, its own dates and its own measures.

| Table | Grain | Rows |
|---|---|---|
| `dw.FactSales` | One row per sales order | 5,884 |
| `dw.FactPurchaseOrders` | One row per purchase order | 1,800 |
| `dw.FactInventory` | One row per product and warehouse per weekly snapshot date | 10,600 |
| `dw.FactReturns` | One row per return | 295 |

Design decisions:

1. **Four fact tables, not one.** A single table would mix four different row sizes, four sets of dates and four sets of measures. Splitting them keeps each measure at the grain where it means something.
2. **Surrogate keys everywhere.** Each dimension has an integer `*_key` generated by `IDENTITY`, and the fact stores that key. The business key stays in the dimension, marked `UNIQUE` in `DimCustomer` and in the fact tables' own business keys.
3. **Cancelled orders stay in the fact table.** They are not deleted, so the fact total matches the source. Reports filter `status <> 'Cancelled'`, which is why `FactSales` totals 750.47M including cancelled orders and 711.98M excluding them.
4. **The 20 over-quantity returns are kept and flagged.** Correcting a return quantity against an order quantity would hide the problem rather than solve it, because there is no way to tell which of the two numbers is wrong.
5. **No foreign key constraints in `dw`.** The star schema is held together by the load queries, which join each fact to its dimensions on the business keys before writing the surrogate keys (for `FactSales`, the statement itself is missing: section 9). The relationships are logical, and section 10 says so table by table. Adding real constraints is listed under future improvements.

The diagram, rendered in `ERD/star_schema.png`, with its Mermaid source below:

```mermaid
erDiagram
    DimDate ||--o{ FactSales : order_date_key
    DimDate ||--o{ FactSales : ship_date_key
    DimDate ||--o{ FactSales : delivery_date_key
    DimProduct ||--o{ FactSales : product_key
    DimWarehouse ||--o{ FactSales : warehouse_key
    DimCustomer ||--o{ FactSales : customer_key

    DimDate ||--o{ FactPurchaseOrders : order_date_key
    DimDate ||--o{ FactPurchaseOrders : expected_date_key
    DimDate ||--o{ FactPurchaseOrders : actual_date_key
    DimProduct ||--o{ FactPurchaseOrders : product_key
    DimSupplier ||--o{ FactPurchaseOrders : supplier_key
    DimWarehouse ||--o{ FactPurchaseOrders : warehouse_key

    DimDate ||--o{ FactInventory : date_key
    DimProduct ||--o{ FactInventory : product_key
    DimWarehouse ||--o{ FactInventory : warehouse_key

    DimDate ||--o{ FactReturns : return_date_key
    DimProduct ||--o{ FactReturns : product_key
    FactSales ||--o{ FactReturns : sales_key

    DimDate {
        int date_key "join key used by every fact"
        date full_date "2025-09-01 to 2026-12-31, no gaps"
        varchar day_name
        int day_of_week_number "1 = Monday"
        varchar year_month
        int calendar_year
    }

    DimProduct {
        int product_key "surrogate key"
        varchar product_id "business key, P0001 to P0080"
        varchar product_name
        varchar category "5 categories"
        varchar sub_category
        decimal unit_cost
        decimal unit_price
        bit unit_cost_is_estimated "1 for P0007, P0023, P0051, P0062"
    }

    DimSupplier {
        int supplier_key "surrogate key"
        varchar supplier_id "business key"
        varchar supplier_name
        varchar country
        decimal lead_time_days
        decimal reliability_score "0 to 1"
        bit lead_time_is_estimated "4 suppliers"
        bit reliability_is_estimated "1 supplier"
    }

    DimWarehouse {
        int warehouse_key "surrogate key"
        varchar warehouse_id "business key"
        varchar warehouse_name
        varchar location
        int capacity
    }

    DimCustomer {
        int customer_key PK "IDENTITY"
        varchar customer_id UK "business key"
        bit is_unknown "1 for the UNKNOWN customer"
    }

    FactSales {
        int sales_key PK "IDENTITY"
        varchar order_id UK
        int order_date_key
        int ship_date_key
        int delivery_date_key "nullable"
        int product_key
        int warehouse_key
        int customer_key
        varchar status
        int quantity
        decimal revenue
        decimal cost
        decimal gross_profit
        int days_to_ship "nullable"
        int days_to_deliver "nullable"
    }

    FactPurchaseOrders {
        int po_key PK "IDENTITY"
        varchar po_id UK
        int order_date_key
        int expected_date_key
        int actual_date_key "nullable, 90 rows have none"
        int product_key
        int supplier_key
        int warehouse_key
        varchar status
        int quantity_ordered
        int quantity_received "nullable"
        bit qty_received_imputed
        decimal fill_rate "nullable"
        int delay_days "nullable"
        int actual_lead_days "nullable"
    }

    FactInventory {
        int inventory_key PK "IDENTITY"
        varchar inventory_id UK
        int date_key
        int product_key
        int warehouse_key
        int stock_on_hand
        int reorder_point
        int safety_stock
        decimal stock_value
        bit below_reorder
        bit below_safety
    }

    FactReturns {
        int return_key PK "IDENTITY"
        varchar return_id UK
        int sales_key
        int return_date_key
        int product_key
        varchar reason
        int quantity
        decimal return_value
        bit exceeds_order_qty "1 for 20 rows"
    }
```

How to read it:

- Each line is a logical relationship, and its label is the child column in the fact table. The `dw` schema has no foreign key constraints, so no column is marked `FK`.
- `PK` marks a primary key constraint and `UK` a unique constraint, both as written in the recorded script.
- `DimDate` is joined by every fact through that fact's own date keys. `FactSales` has three date keys, `FactPurchaseOrders` three, `FactInventory` one and `FactReturns` one.
- `FactReturns` reaches `FactSales` through `sales_key`, which is how a return is tied to the order it belongs to.

## 8. Dimension Tables

Four of the five dimensions were created before the recorded run order begins: there is no `CREATE TABLE` in the record for `DimDate`, `DimProduct`, `DimSupplier` or `DimWarehouse`. Only `DimCustomer` is created by a script in this package (block 19). The columns below are the ones the recorded scripts and views read, which is the full extent of what can be evidenced; a table may carry more columns. `MISSING_FROM_RECORD.md` holds the same lists with the line reference for each column.

### `dw.DimDate` (487 rows)

| Column | Notes |
|---|---|
| `date_key` | Integer key used by every fact table |
| `full_date` | 2025-09-01 to 2026-12-31, no gaps. 487 days, and 2025-09-01 is a Monday |
| `day_name` | |
| `day_of_week_number` | 1 = Monday. Used to confirm every inventory snapshot is a Monday |
| `year_month` | Used for month-level trend axes |
| `calendar_year` | |

The range covers every date that appears in the staging layer, with margin past the last return date, and block 18 verifies that no inventory date and no purchase order actual date falls outside it.

> **Needs review:** the `CREATE TABLE` statement for `DimDate` is not part of the recorded script, so the columns above are the ones the scripts and views reference and the table may carry more. How the rows were generated, and how the margin past the last data date was chosen, are also not recorded. See `MISSING_FROM_RECORD.md`, items 2 and 5.

### `dw.DimProduct` (80 rows)

| Column | Notes |
|---|---|
| `product_key` | Integer surrogate key used by three fact tables |
| `product_id` | Business key, `P0001` to `P0080` |
| `product_name` | |
| `category` | 5 distinct categories |
| `sub_category` | |
| `unit_cost` | Sum 600,014.20 |
| `unit_price` | Sum 814,502.85 |
| `unit_cost_is_estimated` | 1 for `P0007`, `P0023`, `P0051`, `P0062`, the four products whose cost was estimated rather than sourced |

The dimension is rebuilt from `stg.products` by block 17 after the `product_id` fix, so its business keys match every other table.

> **Needs review:** the initial `CREATE TABLE` for `DimProduct` is not in the recorded script, only the `TRUNCATE` and `INSERT` that rebuild it. See `MISSING_FROM_RECORD.md`, item 2.

### `dw.DimSupplier` (12 rows)

| Column | Notes |
|---|---|
| `supplier_key` | Integer surrogate key used by `FactPurchaseOrders` |
| `supplier_id` | Business key |
| `supplier_name` | |
| `country` | |
| `lead_time_days` | Promised lead time. Sum over 12 suppliers is 267.0 |
| `reliability_score` | Scale 0 to 1. Sum is 9.56 |
| `lead_time_is_estimated` | 1 for 4 suppliers |
| `reliability_is_estimated` | 1 for 1 supplier |

> **Needs review:** the `CREATE TABLE` for `DimSupplier` is not in the recorded script, and how the two `*_is_estimated` flags were computed is not documented. Only the flag counts are verified (4 and 1, block 18). See `MISSING_FROM_RECORD.md`, items 2 and 6.

### `dw.DimWarehouse` (5 rows)

| Column | Notes |
|---|---|
| `warehouse_key` | Integer surrogate key used by three fact tables |
| `warehouse_id` | Business key |
| `warehouse_name` | |
| `location` | |
| `capacity` | Sum over 5 warehouses is 304,735 |

> **Needs review:** the `CREATE TABLE` for `DimWarehouse` is not in the recorded script. See `MISSING_FROM_RECORD.md`, item 2.

### `dw.DimCustomer` (2,246 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `customer_key` | `INT IDENTITY` | no | Primary key |
| `customer_id` | `VARCHAR(15)` | no | Business key, `UNIQUE` |
| `is_unknown` | `BIT` | no | 1 for the single `UNKNOWN` customer |

Built by block 19 with `SELECT DISTINCT customer_id` from `stg.sales_orders`, so the row count equals the distinct customer count in the source: 2,245 real customers plus `UNKNOWN`. The dimension holds no descriptive attributes, so a report cannot slice by customer name, city or segment.

> **Needs review:** whether the four dimensions above carry primary key constraints is not documented, because their `CREATE TABLE` statements are not part of the recorded script. Only `DimCustomer` and the four fact tables show a primary key in the script.

## 9. Fact Tables

### `dw.FactSales` (5,884 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `sales_key` | `INT IDENTITY` | no | Primary key |
| `order_id` | `VARCHAR(15)` | no | Business key, `UNIQUE` |
| `order_date_key` | `INT` | no | To `DimDate` |
| `ship_date_key` | `INT` | no | To `DimDate` |
| `delivery_date_key` | `INT` | yes | To `DimDate`, null when the order has no delivery date |
| `product_key` | `INT` | no | To `DimProduct` |
| `warehouse_key` | `INT` | no | To `DimWarehouse` |
| `customer_key` | `INT` | no | To `DimCustomer` |
| `status` | `VARCHAR(20)` | no | Includes `Cancelled` and `Delayed` |
| `quantity` | `INT` | no | |
| `revenue` | `DECIMAL(12,2)` | no | `quantity * unit_price` |
| `cost` | `DECIMAL(12,2)` | no | `quantity * unit_cost` |
| `gross_profit` | `DECIMAL(12,2)` | no | `quantity * (unit_price - unit_cost)` |
| `days_to_ship` | `INT` | yes | `DATEDIFF` from the order date to the ship date |
| `days_to_deliver` | `INT` | yes | `DATEDIFF` from the order date to the delivery date |

Revenue in the table totals 750.47M including cancelled orders. Excluding `status = 'Cancelled'` it is 711.98M, which is the figure the report is checked against (block 27).

> **Needs review:** the recorded script creates the table (block 20) but does not contain the `INSERT ... SELECT` that loads it. The load is documented in the project SQL documentation (section 4.2): it joins `stg.sales_orders` to `DimDate` three times, to `DimProduct`, `DimWarehouse` and `DimCustomer`, computes the four measure columns, and verifies 5,884 rows from 5,884 source rows. The statement itself is not in the record. `MISSING_FROM_RECORD.md` quotes that description in full, and says what has to be recovered before anyone claims a from-scratch rebuild.

### `dw.FactPurchaseOrders` (1,800 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `po_key` | `INT IDENTITY` | no | Primary key |
| `po_id` | `VARCHAR(15)` | no | Business key, `UNIQUE` |
| `order_date_key` | `INT` | no | To `DimDate` |
| `expected_date_key` | `INT` | no | To `DimDate` |
| `actual_date_key` | `INT` | yes | To `DimDate`, null for the 90 orders with no actual delivery date |
| `product_key` | `INT` | no | To `DimProduct` |
| `supplier_key` | `INT` | no | To `DimSupplier` |
| `warehouse_key` | `INT` | no | To `DimWarehouse` |
| `status` | `VARCHAR(25)` | no | |
| `quantity_ordered` | `INT` | no | |
| `quantity_received` | `INT` | yes | |
| `qty_received_imputed` | `BIT` | no | Carried from staging |
| `fill_rate` | `DECIMAL(6,4)` | yes | `quantity_received / quantity_ordered`, null when nothing was received |
| `delay_days` | `INT` | yes | Actual delivery minus expected delivery, positive means late |
| `actual_lead_days` | `INT` | yes | Actual delivery minus order date |

Block 21 prints the fact row count next to the source row count and the number of rows with no actual date; the recorded result is 1,800, 1,800 and 90.

> **Needs review:** why 90 purchase orders have no actual delivery date is not documented in the source files. See `MISSING_FROM_RECORD.md`, item 7.

### `dw.FactInventory` (10,600 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `inventory_key` | `INT IDENTITY` | no | Primary key |
| `inventory_id` | `VARCHAR(15)` | no | Business key, `UNIQUE` |
| `date_key` | `INT` | no | To `DimDate`, the weekly snapshot date |
| `product_key` | `INT` | no | To `DimProduct` |
| `warehouse_key` | `INT` | no | To `DimWarehouse` |
| `stock_on_hand` | `INT` | no | |
| `reorder_point` | `INT` | no | |
| `safety_stock` | `INT` | no | |
| `stock_value` | `DECIMAL(14,2)` | no | `stock_on_hand * unit_cost` |
| `below_reorder` | `BIT` | no | 1 when `stock_on_hand < reorder_point` |
| `below_safety` | `BIT` | no | 1 when `stock_on_hand < safety_stock` |

A snapshot table: each row is the state of one product in one warehouse on one date, so summing `stock_on_hand` across dates would double count. Block 22 prints the fact row count next to the source row count; the recorded result is 10,600 and 10,600.

### `dw.FactReturns` (295 rows)

| Column | Type | Null | Notes |
|---|---|---|---|
| `return_key` | `INT IDENTITY` | no | Primary key |
| `return_id` | `VARCHAR(15)` | no | Business key, `UNIQUE` |
| `sales_key` | `INT` | no | To `FactSales`, the order the return belongs to |
| `return_date_key` | `INT` | no | To `DimDate` |
| `product_key` | `INT` | no | To `DimProduct` |
| `reason` | `VARCHAR(30)` | no | |
| `quantity` | `INT` | no | |
| `return_value` | `DECIMAL(12,2)` | no | `quantity * unit_price` |
| `exceeds_order_qty` | `BIT` | no | 1 for the 20 returns whose quantity is above the order quantity |

Block 23 prints the fact row count, the source row count and the number of flagged rows; the recorded result is 295, 295 and 20. The table carries no warehouse or customer key, so returns can be analysed by product, reason and date, but not by warehouse or customer.

## 10. Database Relationships

`dw` contains **no foreign key constraints**. Every relationship below is logical: it is created by the load queries, which join the staging tables to the dimensions on business keys before writing the surrogate keys, and it is used by the views. The column names are exact.

| # | Fact table | Column | Dimension | Column | Cardinality | Nullable |
|---|---|---|---|---|---|---|
| 1 | `FactSales` | `order_date_key` | `DimDate` | `date_key` | many to one | no |
| 2 | `FactSales` | `ship_date_key` | `DimDate` | `date_key` | many to one | no |
| 3 | `FactSales` | `delivery_date_key` | `DimDate` | `date_key` | many to one | yes |
| 4 | `FactSales` | `product_key` | `DimProduct` | `product_key` | many to one | no |
| 5 | `FactSales` | `warehouse_key` | `DimWarehouse` | `warehouse_key` | many to one | no |
| 6 | `FactSales` | `customer_key` | `DimCustomer` | `customer_key` | many to one | no |
| 7 | `FactPurchaseOrders` | `order_date_key` | `DimDate` | `date_key` | many to one | no |
| 8 | `FactPurchaseOrders` | `expected_date_key` | `DimDate` | `date_key` | many to one | no |
| 9 | `FactPurchaseOrders` | `actual_date_key` | `DimDate` | `date_key` | many to one | yes |
| 10 | `FactPurchaseOrders` | `product_key` | `DimProduct` | `product_key` | many to one | no |
| 11 | `FactPurchaseOrders` | `supplier_key` | `DimSupplier` | `supplier_key` | many to one | no |
| 12 | `FactPurchaseOrders` | `warehouse_key` | `DimWarehouse` | `warehouse_key` | many to one | no |
| 13 | `FactInventory` | `date_key` | `DimDate` | `date_key` | many to one | no |
| 14 | `FactInventory` | `product_key` | `DimProduct` | `product_key` | many to one | no |
| 15 | `FactInventory` | `warehouse_key` | `DimWarehouse` | `warehouse_key` | many to one | no |
| 16 | `FactReturns` | `return_date_key` | `DimDate` | `date_key` | many to one | no |
| 17 | `FactReturns` | `product_key` | `DimProduct` | `product_key` | many to one | no |
| 18 | `FactReturns` | `sales_key` | `FactSales` | `sales_key` | many to one | no |

Notes:

- Relationship 18 is the only fact-to-fact link. It ties a return to its order and is what makes `order_qty` available next to `return_qty` in `vw_ReturnsAnalysis`.
- `FactInventory` and `FactReturns` do not link to `DimCustomer` or `DimSupplier`; only `FactSales` reaches `DimCustomer` and only `FactPurchaseOrders` reaches `DimSupplier`.
- Each fact has its own date keys, so a reporting tool has to choose which date relationship to activate for a given visual. The database itself stores all of them.
- In `stg` the relationships are enforced, not logical: 10 foreign key constraints exist there (section 5).

## 11. SQL Scripts Description

`SupplyChainDB_SQL_Scripts.sql` holds all 27 blocks in the order they were run. Each block opens with a header that says what it is, what it does and what result to expect. Open the file in SSMS and run it block by block, top to bottom, as the file's own header instructs.

The block numbers used in this document are the `BLOCK n:` labels in that file, so "block 17" is the section headed `BLOCK 17: Rebuild dw.DimProduct from staging`.

**This package is not a from-scratch rebuild.** Two pieces of the build are missing from the record: the `INSERT` that loads `dw.FactSales`, and the `CREATE TABLE` statements for four dimensions. Every other block below runs once its dependencies exist, and each one that prints a count can be compared against the expected value in section 15. Both gaps, and the rest of the missing pieces, are listed in `MISSING_FROM_RECORD.md`.

| Block | What it does | Writes data | Depends on |
|---|---|---|---|
| 1 | Creates schema `stg` and the 7 staging tables | Yes (objects) | An empty database |
| 2 | Loads the 7 staging tables from the `dbo.*_temp` import tables, each guarded by `IF NOT EXISTS` | Yes (rows) | Block 1, and the 8 temporary tables from the import step |
| 3 | Row count of each staging table | No (read only) | Block 2 |
| 4 | Lists the primary keys and foreign keys that exist on `stg` | No | Block 2 |
| 5 | Rewrites `product_id` in 5 tables inside one transaction and re-creates the 4 product keys | Yes (rows and constraints) | The 4 product keys |
| 6 | 13 checks: the `product_id` fix made in block 5, the keys, and `DimProduct` | No | Block 5 for the fix; `dw.DimProduct` must already exist for the last 3 rows, which block 17 rebuilds |
| 7 | Shows how `product_id` was typed in the imported sales file | No | The import step |
| 8 | Compares the 5,876 original sales rows with the updated file using `EXCEPT` | No | The updated sales temp table |
| 9 | Six per-row checks on the 8 orders missing from staging | No | The updated sales temp table |
| 10 | Inserts the 8 orders inside a transaction | Yes (rows, uncommitted) | Block 9 |
| 11 | Commits block 10 and verifies 5,884 orders and no open transaction | Yes (commit) | Block 10, same session |
| 12 | Adds `FK_returns_sales_orders` if there are no orphan returns | Yes (constraint) | Block 11 |
| 13 | The 13 data quality checks in one query | No | Block 2 |
| 14 | Lists the 20 rows flagged by check 9 | No | Block 13 |
| 15 | Row count of each dimension and the `DimDate` range | No | The 4 dimensions |
| 16 | Real minimum and maximum date used by the staging tables | No | Block 2 |
| 17 | Truncates and reloads `dw.DimProduct` from `stg.products`, with the estimated cost flag | Yes (rows) | `stg.products`, and `dw.DimProduct` existing |
| 18 | 19 checks on dimension row counts, sums, flags and date coverage | No | Block 17, and all four dimensions existing |
| 19 | Creates and loads `dw.DimCustomer` | Yes (objects and rows) | Block 11 |
| 20 | Creates `dw.FactSales` | Yes (object) | Block 19 |
| 21 | Creates and loads `dw.FactPurchaseOrders` | Yes (objects and rows) | The dimensions |
| 22 | Creates and loads `dw.FactInventory` | Yes (objects and rows) | The dimensions |
| 23 | Creates and loads `dw.FactReturns` | Yes (objects and rows) | Blocks 20, 21 |
| 24 | Creates the 4 `dw.vw_*` views and counts their rows | Yes (objects) | Blocks 20 to 23 |
| 25 | Backs up the database and verifies the backup | Yes (backup file) | Block 24 |
| 26 | Drops the 8 temporary `dbo` tables, guarded by a foreign key check | Yes (drops tables) | Block 25 |
| 27 | Revenue excluding cancelled orders, the figure the report is checked against | No | Block 20, and the missing load above |

Block 20 is the one gap inside the run order: it creates `dw.FactSales` and the load that filled it is not in the file. `MISSING_FROM_RECORD.md` item 1 covers it.

Run order notes:

- Block 11 commits the transaction opened by block 10. Run them back to back in the same SSMS session. Run alone, block 11 fails because no transaction is open; its two `SELECT` statements are safe to run at any time.
- Block 6 verifies the fix that block 5 made, and three of its rows read `dw.DimProduct`, so that table has to exist before block 6 runs. It was created before the recorded order begins, and block 17 reloads it later.
- Block 17 rebuilds `dw.DimProduct` from `stg.products`, so it needs the staging table and the dimension table to exist. It does not create the table.
- Block 25 must finish with a valid backup before block 26 runs.
- Blocks 15 and 18 need the four dimensions to exist. They were created before the recorded run order begins (section 8).
- Blocks 3, 4, 6, 7, 8, 9, 13, 14, 15, 16, 18 and 27 only read. Running them again changes nothing.
- Blocks 2, 5 and 10 are safe to re-run: the loads are guarded by `IF NOT EXISTS`, the `product_id` update only touches rows that do not already start with `P`, and the 8-order insert uses `NOT EXISTS`.

## 12. Views & Their Purpose

Four views in `dw`. They exist to read a fact together with its dimensions in one row, for checks and for cross-checking the report's numbers. The report does not use them.

| View | Rows | Purpose | What it joins |
|---|---|---|---|
| `dw.vw_SalesDetail` | 5,884 | One row per sales order with date, product, warehouse and customer context, plus `is_cancelled` and `is_delayed` flags | `FactSales` to `DimDate` (order date), `DimProduct`, `DimWarehouse`, `DimCustomer` |
| `dw.vw_SupplierPerformance` | 12 | One row per supplier: PO count, quantity ordered and received, fill rate, average delay, on-time rate, average actual lead time, next to the promised lead time and reliability score | `FactPurchaseOrders` to `DimSupplier`, grouped by supplier |
| `dw.vw_InventoryStatus` | 10,600 | One row per inventory snapshot with product, warehouse, capacity and the two below-threshold flags | `FactInventory` to `DimDate`, `DimProduct`, `DimWarehouse` |
| `dw.vw_ReturnsAnalysis` | 295 | One row per return with the order it belongs to, the return date, product, reason, return quantity next to the order quantity, and the excess flag | `FactReturns` to `FactSales`, `DimDate`, `DimProduct` |

Row counts are the ones block 24 printed. Because the views flatten a fact against its dimensions with inner joins, a view row count equal to the fact row count is itself a check that no dimension join dropped a row.

## 13. Data Quality Checks

The full results are in `Data_Quality_Checks/data_quality_checks_results.md`. In short:

- 13 checks ran against the staging layer as one query.
- 12 returned 0.
- Check 9, returns with a quantity above the ordered quantity, returned 20 rows.

The 20 rows were kept unchanged and flagged with `exceeds_order_qty = 1` in `dw.FactReturns`. The excess is 1 to 3 units per row, 34 units in total out of 755 returned units, and all 20 orders are in `Delivered` status. Correcting the return quantity against the order quantity would hide the problem rather than fix it, because nothing in the data says which of the two numbers is wrong. The project report carries this as a documented data limitation.

Two further verification queries, on the `product_id` fix and on the dimensions, returned `OK` for every row. They are in `Data_Quality_Checks/` as well.

The checks cover dates, quantities, flags and key integrity. Data issues that cleaning found in other columns, such as country values and status against received quantity, are documented in the project's cleaning and EDA report rather than here.

## 14. Integration with Power BI

This section describes what the database exposes to the report, not how the report is built.

- The report imports the **nine `dw` tables**: `DimDate`, `DimProduct`, `DimSupplier`, `DimWarehouse`, `DimCustomer`, `FactSales`, `FactPurchaseOrders`, `FactInventory`, `FactReturns`. It does not read `stg`, and it does not read the four views.
- Import mode means the report holds a copy of the data, so a refresh is needed to see later changes, and the published file does not query the database at run time.
- `DimDate` exposes a continuous daily calendar from 2025-09-01 to 2026-12-31 on `full_date`, with `date_key`, `year_month` and `calendar_year` for time intelligence.
- Every fact exposes its date keys, its dimension keys and its measures. `FactSales` exposes `revenue`, `cost`, `gross_profit`, `days_to_ship` and `days_to_deliver`; `FactPurchaseOrders` exposes `fill_rate`, `delay_days` and `actual_lead_days`; `FactInventory` exposes `stock_value`, `below_reorder` and `below_safety`; `FactReturns` exposes `return_value` and `exceeds_order_qty`.
- Cancelled orders are present in `FactSales` and must be excluded by the report: `SUM(revenue)` over the whole table is 750.47M, and 711.98M with `status <> 'Cancelled'`. Block 27 returns the second figure, and the report's Total Revenue is checked against it.
- `DimCustomer` exposes only `customer_key`, `customer_id` and `is_unknown`. There is nothing to slice a customer by.
- `FactReturns` exposes `sales_key` and `product_key` only, so a return can be reported by product, reason and date, but not by warehouse or customer.
- Each fact carries several date keys, so a report model has to choose which one relationship is active for a given visual.

## 15. How to Reproduce the Database

Two pieces of this build are not in the record (section 11): the `dw.FactSales` load statement and the `CREATE TABLE` statements for the four dimensions. The steps below reproduce everything that is recorded and stop short of a clean rebuild until those two are recovered. `MISSING_FROM_RECORD.md` lists them, and the rest of the gaps, in one place.

Prerequisites: SQL Server with SSMS, and the seven source CSV files (suppliers, warehouses, products, inventory, purchase orders, sales orders, returns) plus the updated sales file used in step 5 below. They are not in this package; "Source Data Files (Not Included)" says which files they are and where to put them.

1. **Create the database.** Create an empty database named `SupplyChainDB`.
2. **Import the CSVs.** Use SSMS Import Flat File to load each file into a temporary `dbo` table (the seven files and where to place them are listed under "Source Data Files (Not Included)"). The scripts expect these names: `dbo.suppliers_temp`, `dbo.warehouses_temp`, `dbo.products_temp`, `dbo.inventory_temp`, `dbo.purchase_orders_temp`, `dbo.sales_orders_temp`, `dbo.returns_temp`, and `dbo.[dbo.sales_orders_updated_temp]` for the updated sales file.
3. **Run blocks 1 to 5 in order.** This creates and loads `stg`, lists the keys, and fixes the `product_id` format.
4. **Create the four dimensions** `DimDate`, `DimProduct`, `DimSupplier` and `DimWarehouse`, then run block 6. It verifies the ID fix and also reads `dw.DimProduct`, so the dimensions have to exist by this point. They were created before the recorded run order begins (section 8). Expect every row `OK`.
5. **Run blocks 7 to 12.** This confirms the original 5,876 sales rows are unchanged, adds the 8 missing orders, and creates the returns foreign key. Block 11 must run in the same session as block 10. Expect 5,884 orders, 0 duplicates, 0 orphan returns and `FK added`.
6. **Run blocks 13 and 14.** Expect 12 checks at 0 and check 9 at 20; block 14 lists those 20 rows.
7. **Run blocks 15 to 18.** Expect the row counts in section 1 and every verification row `OK`.
8. **Run blocks 19 to 23.** This builds `DimCustomer` and the four fact tables. Each fact block prints its row count next to its source row count; they must match.
9. **Run block 24** to create the views. Expect 5,884, 12, 10,600 and 295 rows.
10. **Run block 25** to back up and verify the backup. The target folder for the backup file must exist before this runs; the original attempt failed until the folder was created.
11. **Run block 26** to drop the temporary tables, then check the table list it prints: 16 tables, 7 in `stg` and 9 in `dw`, none in `dbo`.
12. **Run block 27.** Expect 711.98M.

Checkpoints worth writing down as you go:

| After block | Expected |
|---|---|
| 03 | 12, 5, 80, 10,600, 1,800, 5,876, 295 |
| 06 | Every row `OK`, `product_id` range `P0001` to `P0080` |
| 11 | 5,884 orders, 0 duplicates, 0 orphan returns, 0 open transactions |
| 13 | 12 rows at 0, one row at 20 |
| 18 | `DimDate` 487 rows from 2025-09-01 to 2026-12-31, every row `OK` |
| 19 | 2,246 customers, 1 `UNKNOWN` |
| 21 | 1,800 fact rows, 1,800 source rows, 90 with no actual date |
| 23 | 295 fact rows, 295 source rows, 20 flagged |
| 24 | 5,884, 12, 10,600, 295 |
| 26 | 16 tables, none in `dbo` |
| 27 | 711.98M |

> **Needs review:** step 4 asks for the four dimensions to be created before block 6 runs, and their `CREATE TABLE` statements are not part of the recorded script. To reproduce the build exactly, those statements have to be recovered from the original working database or written to match the columns in section 8.

## 16. Limitations & Future Improvements

### Limitations

1. **20 returns exceed their order quantity** by 1 to 3 units each, 34 units in total. Kept and flagged, not corrected, because the source of the error is unknown.
2. **90 purchase orders have no actual delivery date.** Their `actual_date_key`, `delay_days` and `actual_lead_days` are null, so late-delivery measures cover the remaining orders only.
3. **`DimCustomer` has no attributes.** Customer analysis stops at a count and at the `UNKNOWN` flag.
4. **`FactReturns` has no warehouse or customer key**, so returns cannot be attributed to a warehouse or a customer.
5. **No foreign key constraints in `dw`.** The star schema is enforced by the load queries only, so a manual edit could create an orphan fact row without the database objecting.
6. **Four estimated values are flagged, not sourced:** `unit_cost` on 4 products, `lead_time_days` on 4 suppliers and `reliability_score` on 1 supplier. The `qty_received_imputed` flag marks imputed received quantities in `FactPurchaseOrders`.
7. **Parts of the build are not in the recorded script:** the `dw` schema creation, the `CREATE TABLE` statements for four dimensions, the load statement for `FactSales`, and the first 9 foreign keys in `stg`. Because of the first two, this package is not a from-scratch rebuild. Every gap is listed with what the record does contain in `MISSING_FROM_RECORD.md`.
8. **The loads are one-off scripts, not an automated pipeline.** There is no stored procedure, scheduler or orchestration layer, and re-running the staging load does not pick up changed source rows because of the `IF NOT EXISTS` guard.
9. **`stg` keeps the full source permanently.** Nothing is archived, and the temporary import tables exist only as a verified backup file.

### Future improvements

1. Add the missing `CREATE TABLE` and `INSERT` statements to the script set so the database can be rebuilt from this folder alone, and delete the "needs review" notes that depend on them.
2. Add foreign key constraints in `dw` with `WITH NOCHECK` after the load, so the star schema is enforced as well as documented.
3. Parameterise the loads and wrap each layer in a stored procedure, so a refresh is one call instead of 27 blocks.
4. Replace the `IF NOT EXISTS` guards with a proper incremental load (merge on the business key) so re-running picks up changed rows.
5. Add a date dimension generation script, so `DimDate` is reproducible rather than pre-built.
6. Enrich `DimCustomer` with attributes and add a customer key to `FactReturns`, which would let returns be analysed by customer.
7. Add automated tests for the 13 checks and the dimension verifications, so a failed load stops the pipeline instead of relying on someone reading the output.
