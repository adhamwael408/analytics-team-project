"""
Supply Chain & Inventory Analytics - cleaning pipeline v2 (proposed fixes).
Usage:  python cleaning_fixed.py <folder_with_raw_csvs> <output_folder>
Differences vs. data_cleaning_python.ipynb are marked with  # FIX-n
"""
import sys, os
import numpy as np, pandas as pd

RAW, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
read = lambda t: pd.read_csv(os.path.join(RAW, f"{t}_raw.csv"))
save = lambda df, t: df.to_csv(os.path.join(OUT, f"{t}_clean.csv"), index=False)

# FIX-1: explicit date parsing. format="mixed"+dayfirst=True silently swaps day/month
# for ISO (YYYY-MM-DD) strings and for the mm/dd/yyyy order_date columns.
def parse_dates(s):
    s = s.astype("string").str.strip()
    out = pd.Series(pd.NaT, index=s.index, dtype="datetime64[ns]")
    def put(mask, fmt): out.loc[mask] = pd.to_datetime(s[mask], format=fmt, errors="coerce")
    put(s.str.match(r"^\d{4}-\d{2}-\d{2}$").fillna(False), "%Y-%m-%d")
    put(s.str.match(r"^\d{2}-\d{2}-\d{4}$").fillna(False), "%d-%m-%Y")
    put(s.str.match(r"^[A-Za-z]{3} \d{1,2}, \d{4}$").fillna(False), "%b %d, %Y")
    sl = s.str.match(r"^\d{2}/\d{2}/\d{4}$").fillna(False)
    if sl.any():                       # decide dd/mm vs mm/dd from the column itself
        a, b = s[sl].str[:2].astype(int), s[sl].str[3:5].astype(int)
        put(sl, "%m/%d/%Y" if (b > 12).any() and not (a > 12).any() else "%d/%m/%Y")
    assert not (out.isna() & s.notna()).any(), "unparsed dates"
    return out

# ---------------- suppliers ----------------
sup = read("suppliers")
sup["country"] = sup["country"].str.strip().str.title()
sup.loc[sup["lead_time_days"] < 0, "lead_time_days"] = np.nan          # -1 = sentinel
sup["lead_time_days"] = sup["lead_time_days"].fillna(sup["lead_time_days"].median())
sup["reliability_score"] = sup["reliability_score"].fillna(sup["reliability_score"].median())
save(sup, "suppliers")

# ---------------- warehouses ----------------
wh = read("warehouses")
wh["warehouse_name"] = (wh["warehouse_name"].str.strip().str.title()
                        .str.replace(r"\bDc\b", "DC", regex=True)       # FIX-2: keep acronyms
                        .str.replace(r"\bNcr\b", "NCR", regex=True))
save(wh, "warehouses")

# ---------------- products ----------------
prod = read("products").drop_duplicates()
for c in ["category", "sub_category"]:
    prod[c] = prod[c].str.strip().str.title()
# FIX-3: negative unit_cost is a sentinel (-471.379738 on 3 different products), not a sign typo:
# abs() produced cost=471 vs typical ~7,000 (price/cost ratio up to 25x). Treat as missing.
prod.loc[prod["unit_cost"] < 0, "unit_cost"] = np.nan
# impute from the product's own price using the category's median cost/price ratio
ratio = (prod["unit_cost"] / prod["unit_price"]).groupby(prod["category"]).transform("median")
prod["unit_cost"] = prod["unit_cost"].fillna((prod["unit_price"] * ratio).round(2))
# FIX-4: do NOT drop products with missing supplier_id (dropping orphaned ~750 child rows).
# Every product maps to exactly one supplier in purchase_orders, so recover it from there.
po_raw = read("purchase_orders").drop_duplicates()
sup_map = po_raw.groupby("product_id")["supplier_id"].agg(lambda x: x.mode()[0])
prod["supplier_id"] = prod["supplier_id"].fillna(prod["product_id"].map(sup_map))
assert prod["supplier_id"].notna().all() and (prod["unit_cost"] > 0).all()
save(prod, "products")

# ---------------- inventory ----------------
inv = read("inventory")
inv["date"] = parse_dates(inv["date"])
inv = inv.drop_duplicates()
# FIX-5: negative stock = invalid reading -> missing then forward-fill (clip(0) manufactured
# ~111 fake zero-stock rows, which inflates every stock-out metric)
inv.loc[inv["stock_on_hand"] < 0, "stock_on_hand"] = np.nan
inv = inv.sort_values(["product_id", "warehouse_id", "date"])
for c in ["stock_on_hand", "reorder_point"]:
    inv[c] = inv.groupby(["product_id", "warehouse_id"])[c].transform(lambda s: s.ffill().bfill())
assert inv[["stock_on_hand", "reorder_point"]].notna().all().all()
save(inv, "inventory")

# ---------------- purchase orders ----------------
po = read("purchase_orders")
for c in ["order_date", "expected_delivery_date", "actual_delivery_date"]:
    po[c] = parse_dates(po[c])
po = po.drop_duplicates()
po["status"] = po["status"].str.strip().str.title()
# FIX-6: negative received = invalid -> missing (not 0). Missing received is then:
#   Received           -> = ordered
#   Partially Received -> ordered * median fill-rate of partial orders (NOT = ordered, that
#                         contradicts the status). Flagged in qty_received_imputed.
po.loc[po["quantity_received"] < 0, "quantity_received"] = np.nan
po["qty_received_imputed"] = False
fill = (po["quantity_received"] / po["quantity_ordered"])[po["status"] == "Partially Received"].median()
m = po["quantity_received"].isna() & (po["status"] == "Received")
po.loc[m, "quantity_received"] = po.loc[m, "quantity_ordered"]; po.loc[m, "qty_received_imputed"] = True
m = po["quantity_received"].isna() & (po["status"] == "Partially Received")
po.loc[m, "quantity_received"] = (po.loc[m, "quantity_ordered"] * fill).round()
po.loc[m, "qty_received_imputed"] = True
save(po, "purchase_orders")

# ---------------- sales orders ----------------
so = read("sales_orders")
for c in ["order_date", "ship_date", "delivery_date"]:
    so[c] = parse_dates(so[c])
so = so.drop_duplicates()
so["status"] = so["status"].str.strip().str.title()
so = so[so["quantity"] > 0]                                    # zero-quantity = invalid order
so["customer_id"] = so["customer_id"].fillna("UNKNOWN")        # FIX-7: keep revenue rows
# FIX-9: 8 returns point to orders that are not in the sales table (their orders had quantity 0 in the raw
# file and were removed above). The team added these 8 orders by hand (file made by Adham) with PLACEHOLDER
# values (customer UNKNOWN, quantity, warehouse and dates are not from the raw data), so that the returns
# join to a sales order. They add 40 units (about 0.06% of revenue). Remove the file to skip this step.
extra_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "manual_additions", "sales_orders_8_added_by_adham.csv")
if os.path.exists(extra_path):
    extra = pd.read_csv(extra_path, parse_dates=["order_date", "ship_date", "delivery_date"])
    so = pd.concat([so, extra], ignore_index=True).sort_values("order_id").reset_index(drop=True)
save(so, "sales_orders")

# ---------------- returns ----------------
ret = read("returns")
ret["return_date"] = parse_dates(ret["return_date"])
ret["reason"] = ret["reason"].str.strip().str.title().fillna("Unknown")
# FIX-8: flag (do NOT change) returns whose quantity is inconsistent with the order. We cannot know
# whether the order quantity or the returned quantity is wrong, so the values stay as they are.
ordered_qty = ret["order_id"].map(so.set_index("order_id")["quantity"])
ret["qty_check"] = np.where(ordered_qty.isna(), "order_not_found",
                   np.where(ret["quantity"] > ordered_qty, "exceeds_order", "ok"))
save(ret, "returns")
print("done ->", OUT)
