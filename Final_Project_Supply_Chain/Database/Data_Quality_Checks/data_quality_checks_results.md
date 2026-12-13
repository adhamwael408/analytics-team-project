# Data Quality Checks

The checks that were run against the staging layer of `SupplyChainDB`, and what each one returned.

| File | What it is |
|---|---|
| `data_quality_checks_13.sql` | The 13 checks, exactly as they were run, in one query (block 13 of 27) |
| `returns_quantity_above_order_qty.sql` | The detail query that lists the rows flagged by check 9 (block 14 of 27) |
| `product_id_fix_checks.sql` | Supplementary check: verification of the `product_id` fix (block 06 of 27) |
| `dimension_checks.sql` | Supplementary check: row counts, sums and flags for every dimension (block 18 of 27) |

All four files are read only. They select data and change nothing.

## The 13 checks

Run as one query against the `stg` schema. `Issue_Count` is the number of rows that break the rule, so 0 means the check passed.

| # | Check | Rule tested | Result |
|---|---|---|---|
| 1 | PO: delivered before order date | `actual_delivery_date < order_date` | 0 |
| 2 | PO: expected date before order date | `expected_delivery_date < order_date` | 0 |
| 3 | PO: received more than ordered | `quantity_received > quantity_ordered` | 0 |
| 4 | PO: non-positive quantity ordered | `quantity_ordered <= 0` | 0 |
| 5 | Sales: ship before order date | `ship_date < order_date` | 0 |
| 6 | Sales: delivery before ship date | `delivery_date < ship_date` | 0 |
| 7 | Sales: non-positive quantity | `quantity <= 0` | 0 |
| 8 | Returns: return before order date | `return_date < order_date` | 0 |
| 9 | Returns: qty more than order qty | `return quantity > order quantity` | **20** |
| 10 | Inventory: negative stock | `stock_on_hand < 0` | 0 |
| 11 | Inventory: safety stock above reorder point | `safety_stock > reorder_point` | 0 |
| 12 | Products: price below cost | `unit_price < unit_cost` | 0 |
| 13 | Suppliers: reliability outside 0-1 | `reliability_score NOT BETWEEN 0 AND 1` | 0 |

**Result: 12 checks returned 0 and check 9 returned 20.**

## Check 9: the 20 flagged returns

| Item | Value |
|---|---|
| Return rows affected | 20 of 295 |
| Excess over the ordered quantity | 1 to 3 units per row |
| Total excess | 34 units out of 755 returned units |
| Order status of all 20 | Delivered |

What was done about it:

- No value was changed and no row was removed. The order quantity and the return quantity are both plausible, so there is no way to tell which one is wrong.
- Each row is flagged in `dw.FactReturns` with `exceeds_order_qty = 1` (20 rows). The flag is set in block 23.
- The issue is written up as a data limitation in the project report, not hidden.

## Supplementary checks

Two more verification queries ran during the build. Both return one row per check with an `OK` or `XXX` result, and every row returned `OK`.

| File | Block | Checks | What it verifies | Result |
|---|---|---|---|---|
| `product_id_fix_checks.sql` | 6 | 13 | No `product_id` outside the `P0000` pattern in 5 tables, ID range `P0001` to `P0080`, 77 distinct products in returns, `DimProduct` has 80 rows, 4 estimated cost flags, sum of `unit_cost` 600,014.20, 9 foreign keys in `stg` and none untrusted | All OK |
| `dimension_checks.sql` | 18 | 19 | `DimDate` has 487 rows from 2025-09-01 to 2026-12-31 and 2025-09-01 is a Monday, every inventory and purchase date exists in `DimDate`, warehouse capacity sums to 304,735, supplier lead times to 267.0 and reliability to 9.56, 4 lead-time and 1 reliability estimated flags, `DimProduct` sums to 600,014.20 cost and 814,502.85 price over 5 categories | All OK |

The two files also cover a few values that are only meaningful after a later step: the `DimProduct` lines in `product_id_fix_checks.sql` need block 17, and `dimension_checks.sql` needs the four dimensions to exist.

## Note on coverage

The 13 checks cover dates, quantities, flags and key integrity. Other data issues found during cleaning (for example supplier country values, status against received quantity, and missing dates) are not of the kind these checks test. They are documented in the project's cleaning and EDA report and in the report's data limitations section, not here.
