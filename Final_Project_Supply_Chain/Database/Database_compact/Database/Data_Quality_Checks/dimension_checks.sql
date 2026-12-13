-- ============================================================================
-- Supplementary check: row counts, sums and flags for every dimension
-- Read only. Every row should read OK. Requires the four dimensions to exist.
-- Source: BLOCK 18 in ../SupplyChainDB_SQL_Scripts.sql.
-- ============================================================================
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
