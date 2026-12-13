# Cleaning Documentation: step by step, with code and real examples
Supply Chain & Inventory Analytics. Companion to `README_Cleaning_Review.md`.
Legend: **Raw** = `*_raw.csv`; **Notebook** = `*_clean.csv` produced by `data_cleaning_python.ipynb`; **Fixed** = output of `cleaning_fixed.py`.

## 0. Row counts: before vs after

| Table | Raw | Notebook | Fixed | What changed |
|---|---:|---:|---:|---|
| suppliers | 12 | 12 | 12 | values fixed, no rows removed |
| warehouses | 5 | 5 | 5 | names standardised |
| products | 84 | 77 | 80 | 4 duplicates removed; notebook also dropped 3 (missing supplier) |
| inventory | 10,759 | 10,600 | 10,600 | 159 duplicates removed |
| purchase_orders | 1,836 | 1,800 | 1,800 | 36 duplicates removed |
| sales_orders | 6,090 | 5,719 | 5,884 | 90 duplicates; 124 zero-quantity; notebook also dropped 162 missing-customer rows; fixed keeps those and adds 8 orders by hand (see section 3) |
| returns | 295 | 295 | 295 | reasons standardised |

Common first step in every table: read the raw file, inspect with `.info()`, `.isnull().sum()`, `.duplicated().sum()`, `.unique()`, then clean, then `assert` the result.

---

## 1. Warehouses (5 rows, no rows removed)
**Problem:** names with spaces and mixed case.

| id | Raw | Notebook | Fixed |
|---|---|---|---|
| WH01 | `'  Ahmedabad DC  '` | Ahmedabad Dc | Ahmedabad DC |
| WH03 | `'bengaluru dc'` | Bengaluru Dc | Bengaluru DC |
| WH04 | `'  Delhi NCR DC  '` | Delhi Ncr Dc | Delhi NCR DC |
| WH05 | `'CHENNAI DC'` | Chennai Dc | Chennai DC |

**Notebook code:**
```python
warehouses["warehouse_name"] = warehouses["warehouse_name"].str.strip().str.title()
```
`title()` turns the acronyms DC/NCR into `Dc`/`Ncr`. **Fixed code** adds:
```python
.str.replace(r"\bDc\b", "DC", regex=True).str.replace(r"\bNcr\b", "NCR", regex=True)
```
Checks: no nulls, no duplicates, capacity 41,998 to 78,050 (no outliers). Last-snapshot stock is 25% to 57% of each warehouse's capacity.

---

## 2. Products (84 → 80)
**Problems found in raw:**
- 4 exact duplicate rows (P0028, P0032, P0064, P0070).
- 20 spellings of 5 categories (`'  Grocery  '`, `'PERSONAL CARE'`, `'home & kitchen'`, ...).
- `unit_cost`: 1 missing (P0023) and 3 negative (P0007, P0051, P0062, all exactly `-471.379738`).
- 3 missing `supplier_id` (P0016, P0047, P0060).

**Notebook code:**
```python
products = products.drop_duplicates()
for col in ["category", "sub_category"]:
    products[col] = products[col].str.strip().str.title()
products["unit_cost"] = products["unit_cost"].abs()
products["unit_cost"] = products.groupby("category")["unit_cost"].transform(lambda s: s.fillna(s.median()))
products = products.dropna(subset=["supplier_id"])       # drops 3 products
```

| Product | Raw | Notebook | Fixed |
|---|---|---|---|
| P0007 Laptops | cost `-471.38`, price 12,159 | cost **471.38** (ratio 25.8x) | cost 8,625.27 (ratio 1.41x) |
| P0023 Men | cost missing, price 579.56 | cost **7,435.16** (above price) | cost 462.41 |
| P0016 / P0047 / P0060 | supplier missing | **row dropped** | kept, supplier SUP007 / SUP011 / recovered from POs |

**Fixed code:**
```python
prod.loc[prod["unit_cost"] < 0, "unit_cost"] = np.nan           # sentinel, not a sign typo
ratio = (prod["unit_cost"] / prod["unit_price"]).groupby(prod["category"]).transform("median")
prod["unit_cost"] = prod["unit_cost"].fillna((prod["unit_price"] * ratio).round(2))
sup_map = po_raw.groupby("product_id")["supplier_id"].agg(lambda x: x.mode()[0])
prod["supplier_id"] = prod["supplier_id"].fillna(prod["product_id"].map(sup_map))
```
Why: dropping the 3 products leaves 750 orphan rows elsewhere (477 inventory, 73 purchase orders, 190 sales orders, 10 returns). Each product has exactly one supplier in `purchase_orders` (80 of 80), so the missing value can be recovered. Result: price/cost ratio 1.16 to 1.59 for all products.

---

## 3. Sales orders (6,090 → 5,884)
**Problems found in raw:**
- 90 exact duplicates.
- 3 date formats per column: `2026-05-25`, `18-05-2026`, `28/07/2026`. In `order_date` the slash format is **month/day** (`07/26/2026`), in the other date columns it is day/month.
- 12 spellings of 3 statuses (`'delivered'`, `'DELIVERED'`, `'  Delivered  '`, ...).
- 124 orders with quantity 0 (after dedup); 162 missing `customer_id`; 177 missing `delivery_date`.

**Notebook code:**
```python
for col in ["order_date", "ship_date", "delivery_date"]:
    sales_orders[col] = pd.to_datetime(sales_orders[col], format="mixed", dayfirst=True)
sales_orders = sales_orders.drop_duplicates()
sales_orders["status"] = sales_orders["status"].str.strip().str.title()
sales_orders = sales_orders[sales_orders["quantity"] > 0]
sales_orders = sales_orders.dropna(subset=["customer_id"])
```
**The date bug, with real rows** (`dayfirst=True` swaps day and month whenever both are 12 or less, including on ISO strings):

| Order | Raw order_date / ship_date | Notebook | Fixed (correct) |
|---|---|---|---|
| SO000004 | `02/01/2026` / `01-02-2026` | 2026-01-02 / 2026-02-01 (shipped before ordered) | 2026-02-01 / 2026-02-01 |
| SO000035 | `10/05/2025` / `2025-10-07` | 2025-05-10 / 2025-07-10 | 2025-10-05 / 2025-10-07 |
| SO000005 | `2025-10-01` / `2025-10-02` | 2025-01-10 / 2025-02-10 | 2025-10-01 / 2025-10-02 |

**Fixed code:** an explicit parser (`parse_dates` in `cleaning_fixed.py`) that matches each format with a regex and detects dd/mm vs mm/dd per column from the data (the position that ever exceeds 12). Proof it is right: 0 orders shipped before ordered (notebook: 598), 0 delivered before shipped (notebook: 794), date range exactly 2025-09-01 to 2026-08-31.

**8 orders added by hand (FIX-9).** 8 returns pointed to orders that had quantity 0 in the raw file and were removed. The team (Adham) added these 8 orders to the sales table with **placeholder values** (customer `UNKNOWN`, quantity 3 to 6, warehouse and dates that are not the raw ones; 40 units, about 0.06% of revenue), kept in `manual_additions/sales_orders_8_added_by_adham.csv`; `cleaning_fixed.py` appends them (delete that file to skip the step). Result: 5,884 rows, and every return joins to an order. The raw values (quantity 0) are still in `raw_data/`.

Other changes in Fixed: zero-quantity orders still dropped (quantity 0 is invalid); missing `customer_id` kept as `UNKNOWN` (157 rows) so revenue is not lost. Left as is, not fixable: 137 `Delivered` orders with no delivery date and 275 of 286 `Cancelled` orders that have one.

---

## 4. Purchase orders (1,836 → 1,800)
**Problems found in raw:** 36 duplicates; 3 date formats (same swap bug, `order_date` slash = month/day); 12 spellings of 3 statuses; 44 negative `quantity_received`; 79 missing `quantity_received`; 90 missing `actual_delivery_date`.

**Notebook code:**
```python
for col in ["order_date", "expected_delivery_date", "actual_delivery_date"]:
    purchases[col] = pd.to_datetime(purchases[col], format="mixed", dayfirst=True)
purchases = purchases.drop_duplicates()
purchases["status"] = purchases["status"].str.strip().str.title()
purchases["quantity_received"] = purchases["quantity_received"].clip(lower=0)
mask = purchases["quantity_received"].isnull() & (purchases["status"] != "In Transit")
purchases.loc[mask, "quantity_received"] = purchases.loc[mask, "quantity_ordered"]
```
Issues: 40 `Partially Received` orders were filled with received = ordered (contradicts the status); negative values became 0. **Fixed:** negatives to missing; `Received` gets ordered; `Partially Received` gets ordered x median fill rate (0.90); every imputed row flagged in `qty_received_imputed` (112 rows). Dates use the explicit parser: expected-before-order 358 → 0, actual-before-order 295 → 0.

---

## 5. Inventory (10,759 → 10,600)
**Problems found in raw:** 159 duplicates; 4 date formats (`2025-09-01`, `01-09-2025`, `01/09/2025`, `Sep 01, 2025`); 200 missing `stock_on_hand`, 190 missing `reorder_point`; 110 negative stock.

**Notebook code:**
```python
inventory["date"] = pd.to_datetime(inventory["date"], format="mixed", dayfirst=True)
inventory = inventory.drop_duplicates()
inventory["stock_on_hand"] = inventory["stock_on_hand"].clip(lower=0)
inventory = inventory.sort_values(["product_id", "warehouse_id", "date"])
# forward/back-fill stock_on_hand and reorder_point within each product-warehouse
```
Issues: `clip(lower=0)` turned 110 invalid readings into fake zero stock (zero-stock rows 7 → 118), and dates are corrupted in 1,017 rows. **Fixed:** negatives to missing then forward-fill (zeros stay 7); explicit dates. Check: 200 product-warehouse pairs x 53 weekly Mondays = 10,600 rows exactly.

---

## 6. Suppliers (12 rows) and Returns (295 rows)
**Suppliers:** country had 8 casing variants for 6 countries; `lead_time_days` had 2 missing and one `-1`; `reliability_score` 1 missing.
```python
suppliers["country"] = suppliers["country"].str.strip().str.title()
suppliers.loc[suppliers["lead_time_days"] < 0, "lead_time_days"] = np.nan
suppliers["lead_time_days"] = suppliers["lead_time_days"].fillna(suppliers["lead_time_days"].median())   # 22.5
suppliers["reliability_score"] = suppliers["reliability_score"].fillna(suppliers["reliability_score"].median())  # 0.83
```
Open problem: 9 of 12 supplier names do not match their country (e.g. "India Supplier 1" is in Bangladesh).

**Returns:** 12 missing `reason` and mixed casing/spaces; dates 2 formats.
```python
returns["return_date"] = parse_dates(returns["return_date"])
returns["reason"] = returns["reason"].str.strip().str.title().fillna("Unknown")
```
Fixed result: 0 returns dated before their order (notebook: 58).

**Quantity check (flag, not a fix).** 20 returns have a quantity above the original order (e.g. RET00034: ordered 1, returned 4; 34 extra units out of 755 returned), and 8 returns point to orders that are not in the sales table (zero-quantity orders removed in cleaning). We cannot tell whether the ordered quantity or the returned quantity is wrong, and capping the return at the order quantity would just hide the problem, so **the values are left unchanged** and a new column `qty_check` marks each row:
```python
ordered_qty = ret["order_id"].map(so.set_index("order_id")["quantity"])
ret["qty_check"] = np.where(ordered_qty.isna(), "order_not_found",
                   np.where(ret["quantity"] > ordered_qty, "exceeds_order", "ok"))
```
Result with the 8 added orders: 275 `ok`, 20 `exceeds_order`, 0 `order_not_found` (without them: 267, 20, 8). Analysts can report return metrics with and without the flagged rows.

---

## 7. Final validation (what `verify.py` prints)
Notebook logic reproduces the shipped clean files exactly; fixed output matches `ref/`; no orphans (products, suppliers, warehouses); date logic has 0 violations; inventory has 200 x 53 rows; outliers by IQR: inventory stock 88 of 10,600 (0.8%), all other numeric columns 0; no impossible values remain.
