-- ============================================================================
-- Supply Chain & Inventory Management Analytics System
-- SQL Server scripts (SupplyChainDB)
-- ============================================================================
-- Every statement used in the project, in the order it was run.
-- Each block below is labelled: what it is, what it does, and when to run it.
-- Open the file in SSMS and run it block by block, top to bottom.
-- Blocks marked "Read only" only select data and change nothing.
--
-- The blocks in order:
--    1. Create the staging schema and the 7 staging tables (structure only)
--    2. Load the staging tables from the temporary import tables
--    3. Check the row count of each staging table against the source
--    4. List the primary keys that were added to the staging tables
--    5. Fix the product_id format inside a transaction (drop keys, update ids, recreate keys)
--    6. Verify the product_id fix: counts before and after, and orphan rows
--    7. Check the column types of the imported sales table
--    8. Verify the original 5,876 sales rows are unchanged
--    9. Check the 8 new orders against the fixed file before inserting
--   10. Insert the 8 missing sales orders inside a transaction
--   11. Commit the 8 orders and verify 5,884 orders and no open transaction
--   12. Add the foreign key from returns to sales orders
--   13. The 13 data quality checks in one query (every Issue_Count should be 0)
--   14. List the 20 returns whose quantity is above the ordered quantity
--   15. Row count of each of the five dimension tables
--   16. Check the DimDate date range covers every date used by the facts
--   17. Rebuild dw.DimProduct from staging (truncate, then insert)
--   18. Verify every dimension: row counts, sums and flags against expected values
--   19. Create dw.DimCustomer, with the UNKNOWN customer flagged
--   20. Create and load dw.FactSales (5,884 rows)
--   21. Create and load dw.FactPurchaseOrders (1,800 rows)
--   22. Create and load dw.FactInventory (10,600 rows)
--   23. Create and load dw.FactReturns (295 rows)
--   24. Create the four wide views used for quick checks and cross-checking
--   25. Back up the database before the temporary import tables are dropped
--   26. Drop the temporary import tables after the verified backup
--   27. Hand-off check: revenue excluding Cancelled orders (711.98M)
-- ============================================================================

-- ============================================================================
-- BLOCK 1: Create the staging schema and the 7 staging tables (structure only)
-- What it does: Run once, before any data is loaded.
-- Source: README_SQL section 2.1 Creating the schema and the tables
-- ============================================================================
USE SupplyChainDB;
GO
CREATE SCHEMA stg;
GO

CREATE TABLE stg.suppliers (
    supplier_id        VARCHAR(10)   NOT NULL,
    supplier_name      VARCHAR(50)   NOT NULL,
    country            VARCHAR(30)   NOT NULL,
    lead_time_days     DECIMAL(5,1)  NOT NULL,
    reliability_score  DECIMAL(3,2)  NOT NULL
);

CREATE TABLE stg.warehouses (
    warehouse_id    VARCHAR(10)  NOT NULL,
    warehouse_name  VARCHAR(50)  NOT NULL,
    location        VARCHAR(60)  NOT NULL,
    capacity        INT          NOT NULL
);

CREATE TABLE stg.products (
    product_id    VARCHAR(10)    NOT NULL,
    product_name  VARCHAR(60)    NOT NULL,
    category      VARCHAR(40)    NOT NULL,
    sub_category  VARCHAR(40)    NOT NULL,
    unit_cost     DECIMAL(10,2)  NOT NULL,
    unit_price    DECIMAL(10,2)  NOT NULL,
    supplier_id   VARCHAR(10)    NOT NULL
);

CREATE TABLE stg.inventory (
    inventory_id   VARCHAR(15)  NOT NULL,
    product_id     VARCHAR(10)  NOT NULL,
    warehouse_id   VARCHAR(10)  NOT NULL,
    [date]         DATE         NOT NULL,
    stock_on_hand  INT          NOT NULL,
    reorder_point  INT          NOT NULL,
    safety_stock   INT          NOT NULL
);

CREATE TABLE stg.purchase_orders (
    po_id                   VARCHAR(15)  NOT NULL,
    product_id              VARCHAR(10)  NOT NULL,
    supplier_id             VARCHAR(10)  NOT NULL,
    warehouse_id            VARCHAR(10)  NOT NULL,
    order_date              DATE         NOT NULL,
    expected_delivery_date  DATE         NOT NULL,
    actual_delivery_date    DATE         NULL,
    quantity_ordered        INT          NOT NULL,
    quantity_received       INT          NULL,
    status                  VARCHAR(25)  NOT NULL,
    qty_received_imputed    BIT          NOT NULL
);

CREATE TABLE stg.sales_orders (
    order_id       VARCHAR(15)  NOT NULL,
    product_id     VARCHAR(10)  NOT NULL,
    warehouse_id   VARCHAR(10)  NOT NULL,
    customer_id    VARCHAR(15)  NOT NULL,
    order_date     DATE         NOT NULL,
    ship_date      DATE         NOT NULL,
    delivery_date  DATE         NULL,
    quantity       INT          NOT NULL,
    status         VARCHAR(20)  NOT NULL
);

CREATE TABLE stg.returns (
    return_id    VARCHAR(15)  NOT NULL,
    order_id     VARCHAR(15)  NOT NULL,
    product_id   VARCHAR(10)  NOT NULL,
    return_date  DATE         NOT NULL,
    reason       VARCHAR(30)  NOT NULL,
    quantity     INT          NOT NULL
);

-- ============================================================================
-- BLOCK 2: Load the staging tables from the temporary import tables
-- What it does: Run once; each table is loaded only if it is still empty.
-- Source: README_SQL section 2.2 Loading from the temporary import tables
-- ============================================================================
-- 1) suppliers
IF NOT EXISTS (SELECT 1 FROM stg.suppliers)
    INSERT INTO stg.suppliers (supplier_id, supplier_name, country, lead_time_days, reliability_score)
    SELECT supplier_id, supplier_name, country,
           CAST(lead_time_days AS DECIMAL(5,1)),
           CAST(reliability_score AS DECIMAL(3,2))
    FROM dbo.suppliers_temp;
GO

-- 2) warehouses
IF NOT EXISTS (SELECT 1 FROM stg.warehouses)
    INSERT INTO stg.warehouses (warehouse_id, warehouse_name, location, capacity)
    SELECT warehouse_id, warehouse_name, location, CAST(capacity AS INT)
    FROM dbo.warehouses_temp;
GO

-- 3) products
IF NOT EXISTS (SELECT 1 FROM stg.products)
    INSERT INTO stg.products (product_id, product_name, category, sub_category, unit_cost, unit_price, supplier_id)
    SELECT product_id, product_name, category, sub_category,
           CAST(unit_cost AS DECIMAL(10,2)),
           CAST(unit_price AS DECIMAL(10,2)),
           supplier_id
    FROM dbo.products_temp;
GO

-- 4) inventory
IF NOT EXISTS (SELECT 1 FROM stg.inventory)
    INSERT INTO stg.inventory (inventory_id, product_id, warehouse_id, [date], stock_on_hand, reorder_point, safety_stock)
    SELECT inventory_id, product_id, warehouse_id,
           CAST([date] AS DATE),
           CAST(CAST(stock_on_hand AS DECIMAL(12,1)) AS INT),
           CAST(CAST(reorder_point AS DECIMAL(12,1)) AS INT),
           CAST(CAST(safety_stock  AS DECIMAL(12,1)) AS INT)
    FROM dbo.inventory_temp;
GO

-- 5) purchase_orders
IF NOT EXISTS (SELECT 1 FROM stg.purchase_orders)
    INSERT INTO stg.purchase_orders (po_id, product_id, supplier_id, warehouse_id, order_date, expected_delivery_date,
                                     actual_delivery_date, quantity_ordered, quantity_received, status, qty_received_imputed)
    SELECT po_id, product_id, supplier_id, warehouse_id,
           CAST(order_date AS DATE),
           CAST(expected_delivery_date AS DATE),
           CAST(NULLIF(CAST(actual_delivery_date AS VARCHAR(30)), '') AS DATE),
           CAST(CAST(quantity_ordered AS DECIMAL(12,1)) AS INT),
           CAST(CAST(NULLIF(CAST(quantity_received AS VARCHAR(30)), '') AS DECIMAL(12,1)) AS INT),
           status,
           CAST(qty_received_imputed AS BIT)
    FROM dbo.purchase_orders_temp;
GO

-- 6) sales_orders
IF NOT EXISTS (SELECT 1 FROM stg.sales_orders)
    INSERT INTO stg.sales_orders (order_id, product_id, warehouse_id, customer_id, order_date, ship_date, delivery_date, quantity, status)
    SELECT order_id, product_id, warehouse_id, customer_id,
           CAST(order_date AS DATE),
           CAST(ship_date AS DATE),
           CAST(NULLIF(CAST(delivery_date AS VARCHAR(30)), '') AS DATE),
           CAST(CAST(quantity AS DECIMAL(12,1)) AS INT),
           status
    FROM dbo.sales_orders_temp;
GO

-- 7) returns
IF NOT EXISTS (SELECT 1 FROM stg.returns)
    INSERT INTO stg.returns (return_id, order_id, product_id, return_date, reason, quantity)
    SELECT return_id, order_id, product_id,
           CAST(return_date AS DATE),
           reason,
           CAST(CAST(quantity AS DECIMAL(12,1)) AS INT)
    FROM dbo.returns_temp;
GO

-- ============================================================================
-- BLOCK 3: Check the row count of each staging table against the source
-- What it does: Read only.
-- Source: README_SQL section 2.2 Loading from the temporary import tables
-- ============================================================================
SELECT 'suppliers' AS TableName, COUNT(*) AS TotalRows FROM stg.suppliers
UNION ALL
SELECT 'warehouses', COUNT(*) FROM stg.warehouses
UNION ALL
SELECT 'products', COUNT(*) FROM stg.products
UNION ALL
SELECT 'inventory', COUNT(*) FROM stg.inventory
UNION ALL
SELECT 'purchase_orders', COUNT(*) FROM stg.purchase_orders
UNION ALL
SELECT 'sales_orders', COUNT(*) FROM stg.sales_orders
UNION ALL
SELECT 'returns', COUNT(*) FROM stg.returns;

-- ============================================================================
-- BLOCK 4: List the primary keys that were added to the staging tables
-- What it does: Read only.
-- Source: README_SQL section 2.3 Primary and foreign keys
-- ============================================================================
-- Primary key columns per staging table
SELECT TABLE_NAME, COLUMN_NAME, CONSTRAINT_NAME
FROM INFORMATION_SCHEMA.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'stg'
  AND CONSTRAINT_NAME IN (
      SELECT CONSTRAINT_NAME
      FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
      WHERE TABLE_SCHEMA = 'stg' AND CONSTRAINT_TYPE = 'PRIMARY KEY'
  )
ORDER BY TABLE_NAME;

-- Foreign keys: child column to parent column
SELECT
    fk.name AS ForeignKeyName,
    OBJECT_NAME(fk.parent_object_id) AS ChildTable,
    COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS ChildColumn,
    OBJECT_NAME(fk.referenced_object_id) AS ParentTable,
    COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS ParentColumn
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc
    ON fk.object_id = fkc.constraint_object_id
WHERE SCHEMA_NAME(OBJECTPROPERTY(fk.object_id, 'SchemaId')) = 'stg'
ORDER BY ChildTable, ForeignKeyName;

-- ============================================================================
-- BLOCK 5: Fix the product_id format inside a transaction (drop keys, update ids, recreate keys)
-- What it does: Changes data; runs as one transaction.
-- Source: README_SQL section 2.4 Fixing the product_id format
-- ============================================================================
SET XACT_ABORT ON;
BEGIN TRANSACTION;

ALTER TABLE stg.inventory       DROP CONSTRAINT FK_inventory_products;
ALTER TABLE stg.purchase_orders DROP CONSTRAINT FK_po_products;
ALTER TABLE stg.sales_orders    DROP CONSTRAINT FK_sales_products;
ALTER TABLE stg.returns         DROP CONSTRAINT FK_returns_products;

UPDATE stg.products        SET product_id = 'P' + RIGHT('0000' + CAST(CAST(CAST(product_id AS DECIMAL(10,2)) AS INT) AS VARCHAR(4)), 4) WHERE product_id NOT LIKE 'P%';
UPDATE stg.inventory       SET product_id = 'P' + RIGHT('0000' + CAST(CAST(CAST(product_id AS DECIMAL(10,2)) AS INT) AS VARCHAR(4)), 4) WHERE product_id NOT LIKE 'P%';
UPDATE stg.purchase_orders SET product_id = 'P' + RIGHT('0000' + CAST(CAST(CAST(product_id AS DECIMAL(10,2)) AS INT) AS VARCHAR(4)), 4) WHERE product_id NOT LIKE 'P%';
UPDATE stg.sales_orders    SET product_id = 'P' + RIGHT('0000' + CAST(CAST(CAST(product_id AS DECIMAL(10,2)) AS INT) AS VARCHAR(4)), 4) WHERE product_id NOT LIKE 'P%';
UPDATE stg.returns         SET product_id = 'P' + RIGHT('0000' + CAST(CAST(CAST(product_id AS DECIMAL(10,2)) AS INT) AS VARCHAR(4)), 4) WHERE product_id NOT LIKE 'P%';

ALTER TABLE stg.inventory       ADD CONSTRAINT FK_inventory_products FOREIGN KEY (product_id) REFERENCES stg.products(product_id);
ALTER TABLE stg.purchase_orders ADD CONSTRAINT FK_po_products        FOREIGN KEY (product_id) REFERENCES stg.products(product_id);
ALTER TABLE stg.sales_orders    ADD CONSTRAINT FK_sales_products     FOREIGN KEY (product_id) REFERENCES stg.products(product_id);
ALTER TABLE stg.returns         ADD CONSTRAINT FK_returns_products   FOREIGN KEY (product_id) REFERENCES stg.products(product_id);

COMMIT TRANSACTION;
GO

-- ============================================================================
-- BLOCK 6: Verify the product_id fix: counts before and after, and orphan rows
-- What it does: Read only.
-- Source: README_SQL section 2.4 Fixing the product_id format
-- ============================================================================
SELECT check_name, actual, expected,
       CASE WHEN actual = expected THEN 'OK' ELSE 'XXX' END AS result
FROM (
  SELECT 'bad_id_products' AS check_name, CAST(COUNT(*) AS VARCHAR(30)) AS actual, '0' AS expected FROM stg.products WHERE product_id NOT LIKE 'P[0-9][0-9][0-9][0-9]' UNION ALL
  SELECT 'bad_id_inventory',  CAST(COUNT(*) AS VARCHAR(30)), '0' FROM stg.inventory       WHERE product_id NOT LIKE 'P[0-9][0-9][0-9][0-9]' UNION ALL
  SELECT 'bad_id_po',         CAST(COUNT(*) AS VARCHAR(30)), '0' FROM stg.purchase_orders WHERE product_id NOT LIKE 'P[0-9][0-9][0-9][0-9]' UNION ALL
  SELECT 'bad_id_sales',      CAST(COUNT(*) AS VARCHAR(30)), '0' FROM stg.sales_orders    WHERE product_id NOT LIKE 'P[0-9][0-9][0-9][0-9]' UNION ALL
  SELECT 'bad_id_returns',    CAST(COUNT(*) AS VARCHAR(30)), '0' FROM stg.returns         WHERE product_id NOT LIKE 'P[0-9][0-9][0-9][0-9]' UNION ALL
  SELECT 'products_min_id',   MIN(product_id), 'P0001' FROM stg.products UNION ALL
  SELECT 'products_max_id',   MAX(product_id), 'P0080' FROM stg.products UNION ALL
  SELECT 'returns_distinct_products', CAST(COUNT(DISTINCT product_id) AS VARCHAR(30)), '77' FROM stg.returns UNION ALL
  SELECT 'dimproduct_rows',   CAST(COUNT(*) AS VARCHAR(30)), '80' FROM dw.DimProduct UNION ALL
  SELECT 'dimproduct_cost_flags', CAST(SUM(CAST(unit_cost_is_estimated AS INT)) AS VARCHAR(30)), '4' FROM dw.DimProduct UNION ALL
  SELECT 'products_sum_cost', CAST(SUM(unit_cost) AS VARCHAR(30)), '600014.20' FROM dw.DimProduct UNION ALL
  SELECT 'fk_total',          CAST((SELECT COUNT(*) FROM sys.foreign_keys WHERE schema_id = SCHEMA_ID('stg')) AS VARCHAR(30)), '9' UNION ALL
  SELECT 'fk_not_trusted',    CAST((SELECT COUNT(*) FROM sys.foreign_keys WHERE schema_id = SCHEMA_ID('stg') AND is_not_trusted = 1) AS VARCHAR(30)), '0'
) x;

-- ============================================================================
-- BLOCK 7: Check the column types of the imported sales table
-- What it does: Read only.
-- Source: README_SQL section 3.1 Importing the updated sales table
-- ============================================================================
USE SupplyChainDB;
GO
SELECT TABLE_SCHEMA, TABLE_NAME, COLUMN_NAME, DATA_TYPE, CHARACTER_MAXIMUM_LENGTH
FROM INFORMATION_SCHEMA.COLUMNS
WHERE COLUMN_NAME = 'product_id'
  AND (TABLE_NAME = 'sales_orders' OR TABLE_NAME LIKE '%sales_orders_updated_temp%');

-- ============================================================================
-- BLOCK 8: Verify the original 5,876 sales rows are unchanged
-- What it does: Read only.
-- Source: README_SQL section 3.2 Verifying the original rows are unchanged (read only)
-- ============================================================================
USE SupplyChainDB;
GO
WITH new_fixed AS (
    SELECT
        order_id,
        'P' + RIGHT('0000' + CAST(CAST(product_id AS INT) AS VARCHAR(10)), 4) AS product_id,
        warehouse_id,
        customer_id,
        CAST(order_date AS DATE) AS order_date,
        CAST(ship_date AS DATE) AS ship_date,
        CAST(delivery_date AS DATE) AS delivery_date,
        CAST(quantity AS INT) AS quantity,
        status
    FROM dbo.[dbo.sales_orders_updated_temp]
),
old_rows AS (
    SELECT order_id, product_id, warehouse_id, customer_id,
           order_date, ship_date, delivery_date, quantity, status
    FROM stg.sales_orders
)
SELECT COUNT(*) AS Mismatched_Original_Rows
FROM (
    SELECT * FROM old_rows
    EXCEPT
    SELECT * FROM new_fixed
) x;

-- ============================================================================
-- BLOCK 9: Check the 8 new orders against the fixed file before inserting
-- What it does: Read only.
-- Source: README_SQL section 3.3 Checking the 8 new orders before inserting (read only)
-- ============================================================================
USE SupplyChainDB;
GO
WITH new_fixed AS (
    SELECT
        order_id,
        'P' + RIGHT('0000' + CAST(CAST(product_id AS INT) AS VARCHAR(10)), 4) AS product_id,
        warehouse_id,
        customer_id,
        CAST(order_date AS DATE) AS order_date,
        CAST(ship_date AS DATE) AS ship_date,
        CAST(delivery_date AS DATE) AS delivery_date,
        CAST(quantity AS INT) AS quantity,
        status
    FROM dbo.[dbo.sales_orders_updated_temp]
)
SELECT n.*,
       r.return_id, r.return_date, r.quantity AS return_qty,
       CASE WHEN p.product_id IS NULL THEN 'NO' ELSE 'OK' END AS product_ok,
       CASE WHEN w.warehouse_id IS NULL THEN 'NO' ELSE 'OK' END AS warehouse_ok,
       CASE WHEN n.quantity >= r.quantity THEN 'OK' ELSE 'NO' END AS qty_ok,
       CASE WHEN n.status <> 'Cancelled' THEN 'OK' ELSE 'NO' END AS status_ok,
       CASE WHEN n.order_date <= r.return_date THEN 'OK' ELSE 'NO' END AS date_ok,
       CASE WHEN n.product_id = r.product_id THEN 'OK' ELSE 'NO' END AS return_product_ok
FROM new_fixed n
LEFT JOIN stg.sales_orders s ON s.order_id = n.order_id
LEFT JOIN stg.products p ON p.product_id = n.product_id
LEFT JOIN stg.warehouses w ON w.warehouse_id = n.warehouse_id
LEFT JOIN stg.returns r ON r.order_id = n.order_id
WHERE s.order_id IS NULL
ORDER BY n.order_id;

-- ============================================================================
-- BLOCK 10: Insert the 8 missing sales orders inside a transaction
-- What it does: Opens a transaction; nothing is saved until block 11 commits.
-- Source: README_SQL section 3.4 Inserting the 8 new orders (inside a transaction)
-- ============================================================================
USE SupplyChainDB;
GO
BEGIN TRANSACTION;

INSERT INTO stg.sales_orders
    (order_id, product_id, warehouse_id, customer_id, order_date, ship_date, delivery_date, quantity, status)
SELECT
    n.order_id,
    'P' + RIGHT('0000' + CAST(CAST(n.product_id AS INT) AS VARCHAR(10)), 4),
    n.warehouse_id,
    n.customer_id,
    CAST(n.order_date AS DATE),
    CAST(n.ship_date AS DATE),
    CAST(n.delivery_date AS DATE),
    CAST(n.quantity AS INT),
    n.status
FROM dbo.[dbo.sales_orders_updated_temp] n
WHERE n.order_id IN ('SO000286','SO000352','SO000587','SO001104',
                     'SO001580','SO003703','SO004395','SO005290')
  AND NOT EXISTS (SELECT 1 FROM stg.sales_orders s WHERE s.order_id = n.order_id);

SELECT @@ROWCOUNT AS Rows_Inserted;
SELECT COUNT(*) AS Total_Orders FROM stg.sales_orders;
SELECT COUNT(*) AS Duplicate_Orders FROM (
    SELECT order_id FROM stg.sales_orders GROUP BY order_id HAVING COUNT(*) > 1) d;
SELECT COUNT(*) AS Orphan_Returns
FROM stg.returns r
LEFT JOIN stg.sales_orders s ON r.order_id = s.order_id
WHERE s.order_id IS NULL;

-- ============================================================================
-- BLOCK 11: Commit the 8 orders and verify 5,884 orders and no open transaction
-- What it does: Commits block 10 and verifies the result. Run it only right after block 10, in the same session; running it alone returns an error because no transaction is open. The two SELECT statements on their own are safe to run any time and change nothing.
-- Source: README_SQL section 3.4 Inserting the 8 new orders (inside a transaction)
-- ============================================================================
COMMIT TRANSACTION;
SELECT COUNT(*) AS Total_Orders FROM stg.sales_orders;
SELECT @@TRANCOUNT AS Open_Transactions;   -- expected 5884 and 0

-- ============================================================================
-- BLOCK 12: Add the foreign key from returns to sales orders
-- What it does: Run once.
-- Source: README_SQL section 3.5 Foreign key from returns to sales orders
-- ============================================================================
USE SupplyChainDB;
GO
IF (SELECT COUNT(*) FROM stg.returns r
    LEFT JOIN stg.sales_orders s ON r.order_id = s.order_id
    WHERE s.order_id IS NULL) = 0
BEGIN
    ALTER TABLE stg.returns
    ADD CONSTRAINT FK_returns_sales_orders
    FOREIGN KEY (order_id) REFERENCES stg.sales_orders(order_id);
    PRINT 'FK added';
END
ELSE
    PRINT 'Orphan returns still exist - FK not added';

-- ============================================================================
-- BLOCK 13: The 13 data quality checks in one query (every Issue_Count should be 0)
-- What it does: Read only; 12 return 0, the returns check returns 20.
-- Source: README_SQL section 3.6 Data quality checks
-- ============================================================================
USE SupplyChainDB;
GO
SELECT 'PO: delivered before order date' AS Check_Name, COUNT(*) AS Issue_Count
FROM stg.purchase_orders WHERE actual_delivery_date < order_date
UNION ALL
SELECT 'PO: expected date before order date', COUNT(*)
FROM stg.purchase_orders WHERE expected_delivery_date < order_date
UNION ALL
SELECT 'PO: received more than ordered', COUNT(*)
FROM stg.purchase_orders WHERE quantity_received > quantity_ordered
UNION ALL
SELECT 'PO: non-positive quantity ordered', COUNT(*)
FROM stg.purchase_orders WHERE quantity_ordered <= 0
UNION ALL
SELECT 'Sales: ship before order date', COUNT(*)
FROM stg.sales_orders WHERE ship_date < order_date
UNION ALL
SELECT 'Sales: delivery before ship date', COUNT(*)
FROM stg.sales_orders WHERE delivery_date < ship_date
UNION ALL
SELECT 'Sales: non-positive quantity', COUNT(*)
FROM stg.sales_orders WHERE quantity <= 0
UNION ALL
SELECT 'Returns: return before order date', COUNT(*)
FROM stg.returns r JOIN stg.sales_orders s ON s.order_id = r.order_id
WHERE r.return_date < s.order_date
UNION ALL
SELECT 'Returns: qty more than order qty', COUNT(*)
FROM stg.returns r JOIN stg.sales_orders s ON s.order_id = r.order_id
WHERE r.quantity > s.quantity
UNION ALL
SELECT 'Inventory: negative stock', COUNT(*)
FROM stg.inventory WHERE stock_on_hand < 0
UNION ALL
SELECT 'Inventory: safety stock above reorder point', COUNT(*)
FROM stg.inventory WHERE safety_stock > reorder_point
UNION ALL
SELECT 'Products: price below cost', COUNT(*)
FROM stg.products WHERE unit_price < unit_cost
UNION ALL
SELECT 'Suppliers: reliability outside 0-1', COUNT(*)
FROM stg.suppliers WHERE reliability_score NOT BETWEEN 0 AND 1;

-- ============================================================================
-- BLOCK 14: List the 20 returns whose quantity is above the ordered quantity
-- What it does: Read only.
-- Source: README_SQL section 3.6 Data quality checks
-- ============================================================================
SELECT r.return_id, r.order_id, r.product_id, r.reason,
       r.quantity AS return_qty, s.quantity AS order_qty,
       r.quantity - s.quantity AS excess,
       s.status
FROM stg.returns r
JOIN stg.sales_orders s ON s.order_id = r.order_id
WHERE r.quantity > s.quantity
ORDER BY excess DESC, r.return_id;

-- ============================================================================
-- BLOCK 15: Row count of each of the five dimension tables
-- What it does: Read only.
-- Source: README_SQL section 4.1 Dimensions
-- ============================================================================
SELECT 'DimDate' AS tbl, COUNT(*) AS rows_count FROM dw.DimDate
UNION ALL SELECT 'DimProduct', COUNT(*) FROM dw.DimProduct
UNION ALL SELECT 'DimSupplier', COUNT(*) FROM dw.DimSupplier
UNION ALL SELECT 'DimWarehouse', COUNT(*) FROM dw.DimWarehouse;

SELECT MIN(full_date) AS min_date, MAX(full_date) AS max_date FROM dw.DimDate;

-- ============================================================================
-- BLOCK 16: Check the DimDate date range covers every date used by the facts
-- What it does: Read only.
-- Source: README_SQL section 4.1 Dimensions
-- ============================================================================
SELECT MIN(d) AS min_date, MAX(d) AS max_date
FROM (
    SELECT order_date AS d FROM stg.sales_orders UNION ALL
    SELECT ship_date FROM stg.sales_orders UNION ALL
    SELECT delivery_date FROM stg.sales_orders UNION ALL
    SELECT order_date FROM stg.purchase_orders UNION ALL
    SELECT expected_delivery_date FROM stg.purchase_orders UNION ALL
    SELECT actual_delivery_date FROM stg.purchase_orders UNION ALL
    SELECT [date] FROM stg.inventory UNION ALL
    SELECT return_date FROM stg.returns
) x;

-- ============================================================================
-- BLOCK 17: Rebuild dw.DimProduct from staging (truncate, then insert)
-- What it does: Changes the dimension table.
-- Source: README_SQL section 4.1 Dimensions
-- ============================================================================
TRUNCATE TABLE dw.DimProduct;
GO
INSERT INTO dw.DimProduct (product_id, product_name, category, sub_category, unit_cost, unit_price, unit_cost_is_estimated)
SELECT product_id, product_name, category, sub_category, unit_cost, unit_price,
       CASE WHEN product_id IN ('P0007','P0023','P0051','P0062') THEN 1 ELSE 0 END
FROM stg.products
ORDER BY product_id;
GO

-- ============================================================================
-- BLOCK 18: Verify every dimension: row counts, sums and flags against expected values
-- What it does: Read only; every row should say OK.
-- Source: README_SQL section 4.1 Dimensions
-- ============================================================================
SELECT check_name, actual, expected,
       CASE WHEN actual = expected THEN 'OK' ELSE 'XXX' END AS result
FROM (
  SELECT 'rows' AS check_name, CAST(COUNT(*) AS VARCHAR(30)) AS actual, '487' AS expected FROM dw.DimDate UNION ALL
  SELECT 'min_date', CONVERT(VARCHAR(10), MIN(full_date), 23), '2025-09-01' FROM dw.DimDate UNION ALL
  SELECT 'max_date', CONVERT(VARCHAR(10), MAX(full_date), 23), '2026-12-31' FROM dw.DimDate UNION ALL
  SELECT 'first_day_name', day_name, 'Monday' FROM dw.DimDate WHERE full_date = '2025-09-01' UNION ALL
  SELECT 'inventory_dates_not_in_dim',
         CAST((SELECT COUNT(DISTINCT [date]) FROM stg.inventory i
               WHERE NOT EXISTS (SELECT 1 FROM dw.DimDate d WHERE d.full_date = i.[date])) AS VARCHAR(30)), '0' UNION ALL
  SELECT 'inventory_dates_not_monday',
         CAST((SELECT COUNT(*) FROM stg.inventory i
               JOIN dw.DimDate d ON d.full_date = i.[date] WHERE d.day_of_week_number <> 1) AS VARCHAR(30)), '0' UNION ALL
  SELECT 'po_actual_dates_not_in_dim',
         CAST((SELECT COUNT(*) FROM stg.purchase_orders p
               WHERE p.actual_delivery_date IS NOT NULL
                 AND NOT EXISTS (SELECT 1 FROM dw.DimDate d WHERE d.full_date = p.actual_delivery_date)) AS VARCHAR(30)), '0'
) x;

SELECT check_name, actual, expected,
       CASE WHEN actual = expected THEN 'OK' ELSE 'XXX' END AS result
FROM (
  SELECT 'warehouse_rows' AS check_name, CAST(COUNT(*) AS VARCHAR(30)) AS actual, '5' AS expected FROM dw.DimWarehouse UNION ALL
  SELECT 'warehouse_sum_capacity', CAST(SUM(capacity) AS VARCHAR(30)), '304735' FROM dw.DimWarehouse UNION ALL
  SELECT 'supplier_rows', CAST(COUNT(*) AS VARCHAR(30)), '12' FROM dw.DimSupplier UNION ALL
  SELECT 'supplier_sum_lead', CAST(SUM(lead_time_days) AS VARCHAR(30)), '267.0' FROM dw.DimSupplier UNION ALL
  SELECT 'supplier_sum_rel',  CAST(SUM(reliability_score) AS VARCHAR(30)), '9.56' FROM dw.DimSupplier UNION ALL
  SELECT 'supplier_lead_flags', CAST(SUM(CAST(lead_time_is_estimated AS INT)) AS VARCHAR(30)), '4' FROM dw.DimSupplier UNION ALL
  SELECT 'supplier_rel_flags',  CAST(SUM(CAST(reliability_is_estimated AS INT)) AS VARCHAR(30)), '1' FROM dw.DimSupplier UNION ALL
  SELECT 'product_rows', CAST(COUNT(*) AS VARCHAR(30)), '80' FROM dw.DimProduct UNION ALL
  SELECT 'product_sum_cost',  CAST(SUM(unit_cost)  AS VARCHAR(30)), '600014.20' FROM dw.DimProduct UNION ALL
  SELECT 'product_sum_price', CAST(SUM(unit_price) AS VARCHAR(30)), '814502.85' FROM dw.DimProduct UNION ALL
  SELECT 'product_cost_flags', CAST(SUM(CAST(unit_cost_is_estimated AS INT)) AS VARCHAR(30)), '4' FROM dw.DimProduct UNION ALL
  SELECT 'product_categories', CAST(COUNT(DISTINCT category) AS VARCHAR(30)), '5' FROM dw.DimProduct
) x;

-- ============================================================================
-- BLOCK 19: Create dw.DimCustomer, with the UNKNOWN customer flagged
-- What it does: Run once, after the sales table is final.
-- Source: README_SQL section 4.1 Dimensions
-- ============================================================================
USE SupplyChainDB;
GO
CREATE TABLE dw.DimCustomer (
    customer_key INT IDENTITY(1,1) PRIMARY KEY,
    customer_id  VARCHAR(15) NOT NULL UNIQUE,
    is_unknown   BIT NOT NULL
);
GO
INSERT INTO dw.DimCustomer (customer_id, is_unknown)
SELECT DISTINCT customer_id,
       CASE WHEN customer_id = 'UNKNOWN' THEN 1 ELSE 0 END
FROM stg.sales_orders;
GO
SELECT COUNT(*) AS customers,
       SUM(CAST(is_unknown AS INT)) AS unknown_rows
FROM dw.DimCustomer;
SELECT COUNT(DISTINCT customer_id) AS expected FROM stg.sales_orders;

-- ============================================================================
-- BLOCK 20: Create and load dw.FactSales (5,884 rows)
-- What it does: Builds the fact table from staging and the dimensions.
-- Source: README_SQL section 4.2 `dw.FactSales` (5,884 rows)
-- ============================================================================
USE SupplyChainDB;
GO
CREATE TABLE dw.FactSales (
    sales_key         INT IDENTITY(1,1) PRIMARY KEY,
    order_id          VARCHAR(15) NOT NULL UNIQUE,
    order_date_key    INT NOT NULL,
    ship_date_key     INT NOT NULL,
    delivery_date_key INT NULL,
    product_key       INT NOT NULL,
    warehouse_key     INT NOT NULL,
    customer_key      INT NOT NULL,
    status            VARCHAR(20) NOT NULL,
    quantity          INT NOT NULL,
    revenue           DECIMAL(12,2) NOT NULL,
    cost              DECIMAL(12,2) NOT NULL,
    gross_profit      DECIMAL(12,2) NOT NULL,
    days_to_ship      INT NULL,
    days_to_deliver   INT NULL
);

-- ============================================================================
-- BLOCK 21: Create and load dw.FactPurchaseOrders (1,800 rows)
-- What it does: Builds the fact table.
-- Source: README_SQL section 4.3 `dw.FactPurchaseOrders` (1,800 rows)
-- ============================================================================
USE SupplyChainDB;
GO
CREATE TABLE dw.FactPurchaseOrders (
    po_key              INT IDENTITY(1,1) PRIMARY KEY,
    po_id               VARCHAR(15) NOT NULL UNIQUE,
    order_date_key      INT NOT NULL,
    expected_date_key   INT NOT NULL,
    actual_date_key     INT NULL,
    product_key         INT NOT NULL,
    supplier_key        INT NOT NULL,
    warehouse_key       INT NOT NULL,
    status              VARCHAR(25) NOT NULL,
    quantity_ordered    INT NOT NULL,
    quantity_received   INT NULL,
    qty_received_imputed BIT NOT NULL,
    fill_rate           DECIMAL(6,4) NULL,
    delay_days          INT NULL,
    actual_lead_days    INT NULL
);
GO
INSERT INTO dw.FactPurchaseOrders
    (po_id, order_date_key, expected_date_key, actual_date_key, product_key,
     supplier_key, warehouse_key, status, quantity_ordered, quantity_received,
     qty_received_imputed, fill_rate, delay_days, actual_lead_days)
SELECT
    po.po_id,
    od.date_key,
    ed.date_key,
    ad.date_key,
    p.product_key,
    su.supplier_key,
    w.warehouse_key,
    po.status,
    po.quantity_ordered,
    po.quantity_received,
    po.qty_received_imputed,
    CASE WHEN po.quantity_received IS NULL THEN NULL
         ELSE CAST(po.quantity_received AS DECIMAL(10,4)) / po.quantity_ordered END,
    DATEDIFF(DAY, po.expected_delivery_date, po.actual_delivery_date),
    DATEDIFF(DAY, po.order_date, po.actual_delivery_date)
FROM stg.purchase_orders po
JOIN dw.DimDate od      ON od.full_date = po.order_date
JOIN dw.DimDate ed      ON ed.full_date = po.expected_delivery_date
LEFT JOIN dw.DimDate ad ON ad.full_date = po.actual_delivery_date
JOIN dw.DimProduct p    ON p.product_id = po.product_id
JOIN dw.DimSupplier su  ON su.supplier_id = po.supplier_id
JOIN dw.DimWarehouse w  ON w.warehouse_id = po.warehouse_id;
GO
SELECT COUNT(*) AS fact_rows,
       (SELECT COUNT(*) FROM stg.purchase_orders) AS source_rows,
       SUM(CASE WHEN actual_date_key IS NULL THEN 1 ELSE 0 END) AS no_actual_date
FROM dw.FactPurchaseOrders;

-- ============================================================================
-- BLOCK 22: Create and load dw.FactInventory (10,600 rows)
-- What it does: Builds the fact table.
-- Source: README_SQL section 4.4 `dw.FactInventory` (10,600 rows)
-- ============================================================================
USE SupplyChainDB;
GO
CREATE TABLE dw.FactInventory (
    inventory_key    INT IDENTITY(1,1) PRIMARY KEY,
    inventory_id     VARCHAR(15) NOT NULL UNIQUE,
    date_key         INT NOT NULL,
    product_key      INT NOT NULL,
    warehouse_key    INT NOT NULL,
    stock_on_hand    INT NOT NULL,
    reorder_point    INT NOT NULL,
    safety_stock     INT NOT NULL,
    stock_value      DECIMAL(14,2) NOT NULL,
    below_reorder    BIT NOT NULL,
    below_safety     BIT NOT NULL
);
GO
INSERT INTO dw.FactInventory
    (inventory_id, date_key, product_key, warehouse_key, stock_on_hand,
     reorder_point, safety_stock, stock_value, below_reorder, below_safety)
SELECT
    i.inventory_id,
    d.date_key,
    p.product_key,
    w.warehouse_key,
    i.stock_on_hand,
    i.reorder_point,
    i.safety_stock,
    i.stock_on_hand * p.unit_cost,
    CASE WHEN i.stock_on_hand < i.reorder_point THEN 1 ELSE 0 END,
    CASE WHEN i.stock_on_hand < i.safety_stock THEN 1 ELSE 0 END
FROM stg.inventory i
JOIN dw.DimDate d      ON d.full_date = i.date
JOIN dw.DimProduct p   ON p.product_id = i.product_id
JOIN dw.DimWarehouse w ON w.warehouse_id = i.warehouse_id;
GO
SELECT COUNT(*) AS fact_rows,
       (SELECT COUNT(*) FROM stg.inventory) AS source_rows
FROM dw.FactInventory;

-- ============================================================================
-- BLOCK 23: Create and load dw.FactReturns (295 rows)
-- What it does: Builds the fact table.
-- Source: README_SQL section 4.5 `dw.FactReturns` (295 rows)
-- ============================================================================
USE SupplyChainDB;
GO
CREATE TABLE dw.FactReturns (
    return_key               INT IDENTITY(1,1) PRIMARY KEY,
    return_id                VARCHAR(15) NOT NULL UNIQUE,
    sales_key                INT NOT NULL,
    return_date_key          INT NOT NULL,
    product_key              INT NOT NULL,
    reason                   VARCHAR(30) NOT NULL,
    quantity                 INT NOT NULL,
    return_value             DECIMAL(12,2) NOT NULL,
    exceeds_order_qty        BIT NOT NULL
);
GO
INSERT INTO dw.FactReturns
    (return_id, sales_key, return_date_key, product_key, reason, quantity,
     return_value, exceeds_order_qty)
SELECT
    r.return_id,
    fs.sales_key,
    d.date_key,
    p.product_key,
    r.reason,
    r.quantity,
    r.quantity * p.unit_price,
    CASE WHEN r.quantity > s.quantity THEN 1 ELSE 0 END
FROM stg.returns r
JOIN stg.sales_orders s ON s.order_id = r.order_id
JOIN dw.FactSales fs    ON fs.order_id = r.order_id
JOIN dw.DimDate d       ON d.full_date = r.return_date
JOIN dw.DimProduct p    ON p.product_id = r.product_id;
GO
SELECT COUNT(*) AS fact_rows,
       (SELECT COUNT(*) FROM stg.returns) AS source_rows,
       SUM(CAST(exceeds_order_qty AS INT)) AS flagged
FROM dw.FactReturns;

-- ============================================================================
-- BLOCK 24: Create the four wide views used for quick checks and cross-checking
-- What it does: Run once; Power BI does not use these views.
-- Source: README_SQL section 5. SQL views (`dw.vw_*`)
-- ============================================================================
USE SupplyChainDB;
GO
CREATE VIEW dw.vw_SalesDetail AS
SELECT
    f.order_id, d.full_date AS order_date, d.year_month, d.calendar_year,
    p.product_id, p.product_name, p.category, p.sub_category,
    w.warehouse_name, w.location,
    c.customer_id, c.is_unknown AS customer_unknown,
    f.status, f.quantity, f.revenue, f.cost, f.gross_profit,
    f.days_to_ship, f.days_to_deliver,
    CASE WHEN f.status = 'Cancelled' THEN 1 ELSE 0 END AS is_cancelled,
    CASE WHEN f.status = 'Delayed'   THEN 1 ELSE 0 END AS is_delayed
FROM dw.FactSales f
JOIN dw.DimDate d      ON d.date_key = f.order_date_key
JOIN dw.DimProduct p   ON p.product_key = f.product_key
JOIN dw.DimWarehouse w ON w.warehouse_key = f.warehouse_key
JOIN dw.DimCustomer c  ON c.customer_key = f.customer_key;
GO
CREATE VIEW dw.vw_SupplierPerformance AS
SELECT
    s.supplier_id, s.supplier_name, s.country,
    s.lead_time_days AS promised_lead_days, s.reliability_score,
    COUNT(*) AS total_pos,
    SUM(f.quantity_ordered) AS qty_ordered,
    SUM(f.quantity_received) AS qty_received,
    CAST(SUM(f.quantity_received) * 1.0 / NULLIF(SUM(CASE WHEN f.quantity_received IS NOT NULL THEN f.quantity_ordered END), 0) AS DECIMAL(6,4)) AS fill_rate,
    AVG(CAST(f.delay_days AS DECIMAL(8,2))) AS avg_delay_days,
    CAST(SUM(CASE WHEN f.delay_days <= 0 THEN 1 ELSE 0 END) * 1.0 / NULLIF(COUNT(f.delay_days), 0) AS DECIMAL(6,4)) AS on_time_rate,
    AVG(CAST(f.actual_lead_days AS DECIMAL(8,2))) AS avg_actual_lead_days
FROM dw.FactPurchaseOrders f
JOIN dw.DimSupplier s ON s.supplier_key = f.supplier_key
GROUP BY s.supplier_id, s.supplier_name, s.country, s.lead_time_days, s.reliability_score;
GO
CREATE VIEW dw.vw_InventoryStatus AS
SELECT
    d.full_date AS snapshot_date,
    p.product_id, p.product_name, p.category, p.sub_category,
    w.warehouse_name, w.location, w.capacity,
    f.stock_on_hand, f.reorder_point, f.safety_stock, f.stock_value,
    f.below_reorder, f.below_safety
FROM dw.FactInventory f
JOIN dw.DimDate d      ON d.date_key = f.date_key
JOIN dw.DimProduct p   ON p.product_key = f.product_key
JOIN dw.DimWarehouse w ON w.warehouse_key = f.warehouse_key;
GO
CREATE VIEW dw.vw_ReturnsAnalysis AS
SELECT
    r.return_id, fs.order_id, d.full_date AS return_date, d.year_month,
    p.product_id, p.product_name, p.category, p.sub_category,
    r.reason, r.quantity AS return_qty, fs.quantity AS order_qty,
    r.return_value, r.exceeds_order_qty
FROM dw.FactReturns r
JOIN dw.FactSales fs ON fs.sales_key = r.sales_key
JOIN dw.DimDate d    ON d.date_key = r.return_date_key
JOIN dw.DimProduct p ON p.product_key = r.product_key;
GO
SELECT 'vw_SalesDetail' AS view_name, COUNT(*) AS rows_count FROM dw.vw_SalesDetail
UNION ALL SELECT 'vw_SupplierPerformance', COUNT(*) FROM dw.vw_SupplierPerformance
UNION ALL SELECT 'vw_InventoryStatus', COUNT(*) FROM dw.vw_InventoryStatus
UNION ALL SELECT 'vw_ReturnsAnalysis', COUNT(*) FROM dw.vw_ReturnsAnalysis;

-- ============================================================================
-- BLOCK 25: Back up the database before the temporary import tables are dropped
-- What it does: Run once; the backup file must exist before block 26.
-- Source: README_SQL section 7. Cleanup of temporary import tables
-- ============================================================================
USE master;
GO
BACKUP DATABASE SupplyChainDB
TO DISK = 'C:\Temp\SupplyChainDB_before_cleanup.bak'
WITH INIT, COMPRESSION;
GO
RESTORE VERIFYONLY
FROM DISK = 'C:\Temp\SupplyChainDB_before_cleanup.bak';

-- ============================================================================
-- BLOCK 26: Drop the temporary import tables after the verified backup
-- What it does: Changes the database; run only after block 25 succeeded.
-- Source: README_SQL section 7. Cleanup of temporary import tables
-- ============================================================================
USE SupplyChainDB;
GO
IF EXISTS (
    SELECT 1
    FROM sys.foreign_keys fk
    JOIN sys.tables t ON t.object_id = fk.referenced_object_id
    WHERE SCHEMA_NAME(t.schema_id) = 'dbo'
)
    PRINT 'STOP: some table depends on a dbo table. Nothing was dropped.';
ELSE
BEGIN
    DROP TABLE IF EXISTS dbo.suppliers_temp;
    DROP TABLE IF EXISTS dbo.warehouses_temp;
    DROP TABLE IF EXISTS dbo.products_temp;
    DROP TABLE IF EXISTS dbo.inventory_temp;
    DROP TABLE IF EXISTS dbo.purchase_orders_temp;
    DROP TABLE IF EXISTS dbo.sales_orders_temp;
    DROP TABLE IF EXISTS dbo.returns_temp;
    DROP TABLE IF EXISTS dbo.[dbo.sales_orders_updated_temp];
    PRINT 'Dropped the 8 temp tables.';
END
GO
SELECT SCHEMA_NAME(schema_id) AS schema_name, name FROM sys.tables ORDER BY 1, 2;

-- ============================================================================
-- BLOCK 27: Hand-off check: revenue excluding Cancelled orders (711.98M)
-- What it does: Read only; used to confirm the Power BI total.
-- Source: README_SQL section 8. Hand-off to Power BI
-- ============================================================================
SELECT SUM(revenue) AS revenue_no_cancelled
FROM SupplyChainDB.dw.FactSales
WHERE status <> 'Cancelled';
