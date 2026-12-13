-- ============================================================================
-- Supplementary check: verification of the product_id fix
-- Read only. Every row should read OK. The DimProduct lines only return
-- meaningful values once block 17 has rebuilt dw.DimProduct.
-- Source: BLOCK 6 in ../SupplyChainDB_SQL_Scripts.sql.
-- ============================================================================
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
