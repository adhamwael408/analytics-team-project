-- ============================================================================
-- Data quality checks: the 13 checks, exactly as they were run
-- Read only. Run against SupplyChainDB after the staging layer is loaded.
-- Source: BLOCK 13 in ../SupplyChainDB_SQL_Scripts.sql. Results: data_quality_checks_results.md
-- ============================================================================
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
