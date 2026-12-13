-- ============================================================================
-- Detail query for check 9: the returns whose quantity is above the order quantity
-- Read only. Returns the 20 rows the check flags.
-- Source: BLOCK 14 in ../SupplyChainDB_SQL_Scripts.sql. Results: data_quality_checks_results.md
-- ============================================================================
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
