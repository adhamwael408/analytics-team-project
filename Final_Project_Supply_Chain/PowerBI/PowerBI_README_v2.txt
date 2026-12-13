# Supply Chain Inventory Analytics - Power BI Dashboard

Power BI layer of the Supply Chain Inventory Analytics graduation project (DEPI round 5).
This repository folder contains the Power BI report only. The data preparation that builds the
`dw` tables in SQL Server is documented separately and is not part of this folder.

---

## 1. Dashboard Overview

A single Power BI report (`Supply_Chain_Dashboard.pbix`, PBIR format) built on the `SupplyChainDB`
database in SQL Server. It covers four operational areas - sales, procurement and suppliers,
inventory, and returns - and closes with a page of recommendations.

| Item | Value |
|---|---|
| Pages | 9 (7 report pages + 2 utility pages) |
| Page size | 1920 x 1080 px, scaling set to FitToPage |
| DAX measures | 57, in 4 display folders, all in the measure table `measures (3)` |
| Model tables | 11: 4 fact tables, 5 dimensions, 2 measure tables |
| Relationships | 13 (documented in the presentation; Needs Verification - see section 5) |
| Bookmarks | 6 |
| Report file format | PBIR |

The seven report pages are Welcome, Executive Overview, Sales Analysis, Procurement & Suppliers,
Inventory Management, Returns Analysis and Recommendations & Insights. The two utility pages are
`Category Details` (a drill-through target) and `ToolTip` (a custom tooltip page, 400 x 300 px).

Every analysis page carries a slicer bar, a dynamic title that names the active filter selection, KPI
cards with a month-over-month reference label, and navigation buttons. The slicer bar is not the same on
every page: four pages filter by Year, Location and Category, Returns Analysis filters by Year, Reason
and Category, and Recommendations & Insights offers Year and Category only (section 12).

---

## 2. Business Objectives

The report is built to answer five practical questions for the business:

1. **Report trading performance.** Revenue, gross profit, margin, orders and units in one place, with
   the change against the previous month next to each figure.
2. **Measure supplier reliability.** How many purchase orders arrive late, by how many days, and which
   suppliers and categories are responsible.
3. **Keep stock inside its limits.** Compare stock on hand with the reorder point, safety stock and
   warehouse capacity, and show which items have already fallen below those limits.
4. **Quantify returns.** How many units come back, at what rate, at what value, and for which reasons.
5. **Move from findings to actions.** One page pairs each finding with its evidence and a
   recommendation, and links to the page that supports it.

Each objective maps to a measure set and a page; nothing in the report is decorative.

---

## 3. Business Questions

The project's original business-question list lives in the Business Analysis document. The questions
the dashboard itself is built to answer are below, grouped by the page that answers them.

| # | Question | Page |
|---|---|---|
| 1 | What are revenue, gross profit, margin and order volume, and how do they compare with last month? | Executive Overview |
| 2 | Is the late purchase-order rate inside the 15% target shown on the gauge? | Executive Overview |
| 3 | Which category, warehouse and product currently lead on revenue and profit? | Executive Overview |
| 4 | How is the cancellation rate moving month to month? | Executive Overview |
| 5 | How do revenue and profit move month to month? | Sales Analysis |
| 6 | How is revenue split by category, and which five products earn the most? | Sales Analysis |
| 7 | What share of orders is delivered, delayed or cancelled, and how do cancellation and delay rates differ by category? | Sales Analysis |
| 8 | How many purchase orders are late, and what share of the total is that? | Procurement & Suppliers |
| 9 | Which suppliers and categories carry the highest late-PO rate? | Procurement & Suppliers |
| 10 | How does quantity ordered compare with quantity received each month? | Procurement & Suppliers |
| 11 | What are the average lead time and average delay days? | Procurement & Suppliers |
| 12 | What stock and stock value is held right now, by category? | Inventory Management |
| 13 | Which items sit below the reorder point or below safety stock? | Inventory Management |
| 14 | How does stock compare with warehouse capacity, and how fully is capacity used? | Inventory Management |
| 15 | How has the stock level moved over time, and where do shortages recur? | Inventory Management |
| 16 | How many units are returned, and at what return rate? | Returns Analysis |
| 17 | What is the return value, and how does it trend by month? | Returns Analysis |
| 18 | Which products are returned most, and which reasons dominate? | Returns Analysis |
| 19 | What should be done about each finding, and what evidence supports it? | Recommendations & Insights |

---

## 4. Data Sources

The report connects to the **SQL Server database `SupplyChainDB`** (`dw` schema). No CSV or Excel file
is loaded into the report; the model is fed from the warehouse tables below.

Fact tables:

| Table | Columns used in the DAX |
|---|---|
| `dw FactSales` | `revenue`, `gross_profit`, `quantity`, `status` (values used: `Cancelled`, `Delayed`) |
| `dw FactPurchaseOrders` | `quantity_ordered`, `quantity_received`, `delay_days`, `actual_lead_days` |
| `dw FactReturns` | `quantity`, `return_value`, `reason` |
| `dw FactInventory` | `stock_on_hand`, `stock_value`, `reorder_point`, `safety_stock`, `below_reorder`, `below_safety`, `date_key` |

Dimension tables:

| Table | Columns used in the DAX, or note |
|---|---|
| `dw DimDate` | `full_date`, `calendar_year`, `year_month` |
| `dw DimProduct` | `category`, `product_name`, plus a sub-category field |
| `dw DimWarehouse` | `warehouse_name`, `location`, `capacity` |
| `dw DimCustomer` | not referenced by the DAX; `customer_key` in the model |
| `dw DimSupplier` | not referenced by the DAX; `supplier_key` in the model. It is the supplier dimension behind "Late PO % by Supplier" |

Notes:

- The DAX in this report references the tables with a `dw ` prefix and single quotes, for example
  `'dw FactSales'`. Any DAX added to this model must use the same form.
- The model contains exactly eleven tables, in this query order: `dw DimCustomer`, `dw DimDate`,
  `dw DimProduct`, `dw DimSupplier`, `dw DimWarehouse`, `dw FactInventory`, `dw FactPurchaseOrders`,
  `dw FactReturns`, `dw FactSales`, plus two measure tables, `Measures (2)` and `measures (3)`.
- All 57 measures live in `measures (3)`. `Measures (2)` is in the model and appears to hold no
  measures. **Needs Verification:** its purpose.
- `dw DimCustomer` and `dw DimSupplier` are in the model but no DAX measure names them. The columns the
  visuals group by on those two tables **need verification**.
- `dw DimProduct` must also carry a sub-category field, because the `Category Details` page has a
  "Revenue by Sub-category" visual. Its column name **needs verification**.

---

## 5. Data Model & Relationships

The model is a star schema: four fact tables, five dimensions, and two measure tables that hold the DAX.

| Table | Type | Role |
|---|---|---|
| `dw FactSales` | Fact | One row per sales line; the base for revenue, profit and order-status measures |
| `dw FactPurchaseOrders` | Fact | One row per purchase order; lead time and delay |
| `dw FactReturns` | Fact | One row per return; quantity, return value and reason |
| `dw FactInventory` | Fact | Stock snapshot per item and date (`date_key`) |
| `dw DimDate` | Dimension | Date table; `full_date`, `calendar_year`, `year_month` |
| `dw DimProduct` | Dimension | `category`, `product_name`, sub-category |
| `dw DimWarehouse` | Dimension | `warehouse_name`, `location`, `capacity` |
| `dw DimCustomer` | Dimension | `customer_key`; not referenced by any measure |
| `dw DimSupplier` | Dimension | `supplier_key`; the supplier dimension behind "Late PO % by Supplier" |
| `measures (3)` | Measure table | All 57 measures |
| `Measures (2)` | Measure table | Appears to hold no measures. **Needs Verification:** its purpose |

The join keys the model uses, as visible in the DAX and the visuals, are `date_key`, `product_key`,
`warehouse_key`, `customer_key` and `supplier_key`.

The presentation and the project documentation state that the model has **13 relationships**. **Needs
Verification:** the exact relationship list cannot be extracted from the .pbix. Confirm the key pairs,
the cardinality of each relationship, and whether any relationship is inactive, in Model view, before
relying on this section.

Evidence for each fact-to-dimension link, from the visuals and measures:

| Fact table | Dimensions it is sliced by | Evidence |
|---|---|---|
| `dw FactSales` | `dw DimDate`, `dw DimProduct`, `dw DimWarehouse` | Revenue by Month, Revenue by Category, Revenue by Warehouse |
| `dw FactPurchaseOrders` | `dw DimDate`, `dw DimProduct`, `dw DimWarehouse`, `dw DimSupplier` | Ordered vs Received by Month, Late PO % by Category, Late PO % by Supplier, POs by Warehouse |
| `dw FactReturns` | `dw DimDate`, `dw DimProduct` | Returned Units and Return Rate by Month, Top Returned Products |
| `dw FactInventory` | `dw DimDate`, `dw DimProduct`, `dw DimWarehouse` | Stock Level Trend, Inventory Value by Category, Stock vs. Capacity by warehouse |

One consequence of this shape is visible in the report: Returns Analysis filters by
`dw FactReturns[reason]` rather than by warehouse location, and its dynamic title measure has no location
branch. `dw FactReturns` therefore has no warehouse filter path in the current model.

---

## 6. Tools & Technologies

| Tool | Role in this folder |
|---|---|
| Power BI Desktop | Builds and runs the report; the deliverable is a PBIR-format `.pbix` |
| DAX | All 57 measures (aggregation, ratios, time intelligence, dynamic text) |
| SQL Server (`SupplyChainDB`, `dw` schema) | Data source for the model; the database must be reachable for a refresh |
| Power BI report features | Bookmarks, a drill-through page, a custom tooltip page, action buttons, dynamic titles |

Data cleaning, transformation and the SQL scripts that build the `dw` tables are separate pieces of
the project. They are not part of this Power BI folder and are not described here.

---

## 7. Dashboard Architecture

The report is layered so a reader moves from summary to detail to action:

1. **Welcome** - cover page with a single action button that enters the report.
2. **Executive Overview** - the summary layer: headline KPIs, month-over-month movement, revenue and
   profit trend, category and warehouse split, late-PO gauge against a 15% target, and a dynamic
   insights card.
3. **Four analytical pages** - Sales Analysis, Procurement & Suppliers, Inventory Management and
   Returns Analysis. Each page takes one area, states it in a dynamic title, and breaks it into KPI
   cards plus four or five charts.
4. **Recommendations & Insights** - six finding/evidence/recommendation rows, each with an arrow
   button that navigates to the page that supports it.
5. **Utility pages** - `Category Details` (drill-through target) and `ToolTip` (custom tooltip,
   400 x 300 px), both hidden from normal navigation.

Shared components on every analysis page:

- A slicer bar. Four pages use **Year**, **Location** and **Category**; Returns Analysis uses **Year**,
  **Reason** and **Category**; Recommendations & Insights uses **Year** and **Category** only.
- A dynamic title pill that reads the current filter selection (see the title measures in section 10).
- KPI cards with a green/red reference label showing the change against the previous month.
- Navigation buttons and a set of small icons stored as image visuals.

Six bookmarks exist in the report. **Needs Verification:** their names and what each one resets or applies.

---

## 8. Dashboard Pages

Card and visual counts below are the counts in the .pbix, and each page's KPI measures are the cards' own
field bindings. On every analysis page one card displays the dynamic page title instead of a KPI, and
each KPI card also binds the measures that produce its month-over-month reference label
(`Revenue MoM % Latest`, `GP MoM`, `MoM Label`; the Executive Overview cancellation and margin cards use
`Cancel MoM pt` and `Margin MoM pt`, and its orders card uses `Orders MoM`).

### 8.1 Welcome

- **Purpose:** cover page. Names the project and opens the report.
- **Cards:** 0. **Slicers:** 0.
- **Visuals (1 total):** 1 action button (no title stored).
- **Answers:** nothing analytical. It is the entry point.

### 8.2 Executive Overview

- **Purpose:** one screen that answers "how is the business doing this month, and how does that compare
  with last month".
- **Visuals (28 total):** 7 cards, 3 slicers, 5 charts - 1 line and clustered column combo
  "Revenue & Profit by Month", 1 donut "Revenue by Warehouse", 1 clustered bar "Revenue by Category",
  1 line chart "Cancellation Rate by Month", 1 gauge "Late PO % vs 15% Target" - 6 action buttons and
  7 image visuals.
- **KPIs (6 KPI cards plus 1 title card):** `Total Revenue`, `Gross Profit`, `Gross Margin %`,
  `All Orders`, `Cancellation Rate`, and the Dynamic Insights card, which is bound to `Top Product`,
  `Top Category` and `Top Warehouse`. The seventh card displays `Dynamic Title`. The gauge uses
  `Late PO %`. (`Sales Insight` is a single-line version of the same three Top measures.)
- **Slicers (3):** `dw DimDate[calendar_year]`, `dw DimWarehouse[location]`, `dw DimProduct[category]`.
- **Questions answered:** 1, 2, 3 and 4 from section 3.

### 8.3 Sales Analysis

- **Purpose:** explains where revenue and profit come from and how orders end up.
- **Visuals (27 total):** 7 cards, 3 slicers, 5 charts - 2 clustered column charts
  "Cancellation & Order Delay Rate by Category" and "Revenue by Category", 1 line chart
  "Revenue by Month", 1 column chart "Order Status Breakdown", 1 bar chart "Top 5 Products by Revenue" -
  6 action buttons and 6 images.
- **KPIs (6 KPI cards plus 1 title card):** `Total Revenue`, `Gross Profit`, `Gross Margin %`,
  `Units Sold`, `Total Orders`, `Cancellation Rate`. The seventh card displays `SalesTitle`.
- **Slicers (3):** `dw DimDate[calendar_year]`, `dw DimWarehouse[location]`, `dw DimProduct[category]`.
- **Related measures in the model:** `Delay Rate` (the delay half of the cancellation and delay chart),
  `Avg Order Value`, `Revenue % of Total`, `Revenue LM`.
- **Questions answered:** 5, 6 and 7.

### 8.4 Procurement & Suppliers

- **Purpose:** shows how reliably purchase orders are delivered, and who is late.
- **Visuals (25 total):** 6 cards, 3 slicers, 4 charts - 1 clustered column chart
  "Ordered vs Received by Month", 1 clustered bar "Late PO % by Category", 1 column chart
  "Late PO % by Supplier", 1 donut "POs by Warehouse" - 1 table (no title stored), 6 action buttons and
  5 images.
- **KPIs (5 KPI cards plus 1 title card):** `Total POs`, `Late POs`, `Late PO %`, `Avg Lead Time`,
  `Avg Delay Days`. The sixth card displays `Procurement & Suppliers Title`.
- **Slicers (3):** `dw DimDate[calendar_year]`, `dw DimWarehouse[location]`, `dw DimProduct[category]`.
- **Related measures:** `Qty Ordered`, `Qty Received`, `Fill Rate %`, `Procurement Insight`.
- **Questions answered:** 8, 9, 10 and 11.
- **Note:** the page name is "Procurement & Suppliers". The screenshot file in this repository is named
  `04_Procurement_and_Supplier_Performance.png`; see section 15.

### 8.5 Inventory Management

- **Purpose:** shows how much stock is held, whether it is inside its limits, and how much warehouse
  space it uses.
- **Visuals (26 total):** 6 cards, 3 slicers, 4 charts - 1 donut "Inventory Value by Category",
  1 clustered column chart "Stock vs. Capacity by warehouse", 1 line chart "Stock Level Trend",
  1 column chart "Most Frequent Shortages" - 1 table "Items Below Reorder Point", 6 action buttons and
  6 images.
- **KPIs (5 KPI cards plus 1 title card):** `Total Stock`, `Stock Value`, `Capacity Utilization %`,
  `Below Safety`, `Below Reorder`. The sixth card displays `inventory Title`.
- **Slicers (3):** `dw DimDate[calendar_year]`, `dw DimWarehouse[location]`, `dw DimProduct[category]`.
- **Related measures:** `Warehouse Capacity`, `Reorder Point`, `Safety Stock Level`, `Shortage Weeks`,
  `Below Reorder Flag`. The stock measures are evaluated at the latest `date_key` in `dw FactInventory`,
  so they read as a snapshot rather than a sum over time.
- **Questions answered:** 12, 13, 14 and 15.

### 8.6 Returns Analysis

- **Purpose:** quantifies returned units, return rate and return value, and shows what is coming back.
- **Visuals (26 total):** 6 cards, 3 slicers, 5 charts - 1 clustered bar "Top Returned Products",
  1 line and clustered column combo "Returned Units and Return Rate by Month", 1 area chart
  "Return Value by Month", 1 clustered bar and 1 clustered column chart with no title stored - 6 action
  buttons and 6 images.
- **KPIs (5 KPI cards plus 1 title card):** `Total Returns`, `Returned Units`, `Return Rate %`,
  `Return Value`, `Return Value % of Revenue`. The sixth card displays `Returns Title`.
- **Slicers (3):** `dw DimDate[calendar_year]`, `dw FactReturns[reason]`, `dw DimProduct[category]`.
  `reason` is a column on the fact table, not a dimension, so this page filters the fact table directly
  for its reason selection. There is no location slicer, because returns have no warehouse path in the
  model.
- **Questions answered:** 16, 17 and 18.

### 8.7 Recommendations & Insights

- **Purpose:** turns the findings into actions. Each row states the finding, shows the evidence from the
  model, gives a recommendation, and offers a button to the page behind it.
- **Visuals (22 total):** 6 cards, 2 slicers, 12 action buttons, 1 shape and 1 image.
- **Cards (6, all evidence measures; no title card):** `Ev Revenue`, `Ev Late PO`, `Ev Cancel`,
  `Ev Returns`, `Ev Capacity`, `Ev Stock`.
- **Slicers (2):** `dw DimDate[calendar_year]` and `dw DimProduct[category]`. No location slicer, so this
  page does not respond to warehouse location.
- **Questions answered:** 19.

### 8.8 Category Details (drill-through page)

- **Purpose:** drill-through target. Reached by drilling from a category on another page.
- **Visuals (9 total):** 4 cards, 1 clustered bar "Revenue by Sub-category", 1 table "Top 10 Products",
  1 image, 1 shape, 1 action button (back to the previous page).
- **Cards (4):** `Total Revenue`, `Gross Profit`, `Return Rate %`, and one card that displays `Orders MoM`.
- **Slicers:** none.
- **Answers:** "what sits inside this category" - the detail behind a category-level figure.
- **Needs Verification:** the field the page is drilled through on.

### 8.9 ToolTip (custom tooltip page)

- **Purpose:** a tooltip canvas attached to report visuals, 400 x 300 px.
- **Visuals (4 total):** 4 cards. **Slicers:** none.
- **Cards (4):** `Returned Units`, `Return Value`, `Return Rate %`, and one card that displays
  `Orders MoM`.
- **Needs Verification:** which visuals the tooltip is attached to.

---

## 9. Key Performance Indicators (KPIs)

Every KPI below is a DAX measure in the report. The expression is in section 10.

**Revenue and profit**

| KPI | Measure | Definition |
|---|---|---|
| Total revenue | `Total Revenue` | Sum of `dw FactSales[revenue]`, excluding orders with status `Cancelled` |
| Gross profit | `Gross Profit` | Sum of `dw FactSales[gross_profit]`, excluding `Cancelled` |
| Gross margin % | `Gross Margin %` | `Gross Profit` / `Total Revenue` |
| Units sold | `Units Sold` | Sum of `dw FactSales[quantity]`, excluding `Cancelled` |
| Total orders | `Total Orders` | Count of sales rows, excluding `Cancelled` |
| All orders | `All Orders` | Count of all sales rows, including `Cancelled` (the denominator for the rate measures) |
| Average order value | `Avg Order Value` | `Total Revenue` / `Total Orders` |
| Revenue share | `Revenue % of Total` | Revenue of the current selection over revenue with the product filter removed |

**Order outcomes**

| KPI | Measure | Definition |
|---|---|---|
| Cancellation rate | `Cancellation Rate` | `Cancelled` rows / all sales rows |
| Delay rate | `Delay Rate` | `Delayed` rows / all sales rows |

**Procurement**

| KPI | Measure | Definition |
|---|---|---|
| Total POs | `Total POs` | Count of `dw FactPurchaseOrders` rows |
| Late POs | `Late POs` | POs with `delay_days > 0` |
| Late PO % | `Late PO %` | `Late POs` / `Total POs` |
| Average lead time | `Avg Lead Time` | Average `actual_lead_days` |
| Average delay days | `Avg Delay Days` | Average `delay_days` over POs that are actually late |
| Fill rate % | `Fill Rate %` | `Qty Received` / `Qty Ordered` |

**Inventory**

| KPI | Measure | Definition |
|---|---|---|
| Total stock | `Total Stock` | `stock_on_hand` at the latest `date_key` |
| Stock value | `Stock Value` | `stock_value` at the latest `date_key` |
| Reorder point | `Reorder Point` | Sum of `reorder_point` at the latest `date_key` |
| Safety stock | `Safety Stock Level` | Sum of `safety_stock` at the latest `date_key` |
| Items below reorder | `Below Reorder` | Inventory rows flagged `below_reorder` at the latest `date_key` |
| Items below safety | `Below Safety` | Inventory rows flagged `below_safety` at the latest `date_key` |
| Shortage weeks | `Shortage Weeks` | Inventory rows flagged `below_reorder` across all dates |
| Warehouse capacity | `Warehouse Capacity` | Sum of `dw DimWarehouse[capacity]` |
| Capacity utilisation % | `Capacity Utilization %` | `DIVIDE([Total Stock], [Warehouse Capacity])` |

On capacity utilisation, precisely: the numerator is the latest inventory snapshot in units
(`Total Stock` filters `dw FactInventory[date_key]` to its maximum), and the denominator is the summed
static capacity of the warehouses in scope (`Warehouse Capacity = SUM('dw DimWarehouse'[capacity])`,
which is not date-filtered by design). Units over units, so the ratio is dimensionally consistent. Two
consequences: the figure is a snapshot rather than a period average, and it moves with the Location
slicer, because the denominator only counts the warehouses the slicer leaves in scope. The report shows
34.2% on the current snapshot, meaning most capacity is unused.

**Returns**

| KPI | Measure | Definition |
|---|---|---|
| Total returns | `Total Returns` | Count of `dw FactReturns` rows |
| Returned units | `Returned Units` | Sum of `dw FactReturns[quantity]` |
| Return value | `Return Value` | Sum of `dw FactReturns[return_value]` |
| Return rate % | `Return Rate %` | `Returned Units` / `Units Sold` |
| Return value % of revenue | `Return Value % of Revenue` | `Return Value` / `Total Revenue` |

**Month-over-month indicators**

`Revenue MoM % Latest`, `GP MoM`, `Orders MoM` and `Margin MoM pt` produce the movement shown beside the
KPI figures. Each of the four uses `REMOVEFILTERS('dw DimDate')` with explicit date ranges taken from the
last date that has sales, so they ignore the Year slicer by design and always compare the latest month
with the one before it. `Cancel MoM pt` follows the same pattern, expressed as a percentage-point
difference. `Revenue LM` is different: it uses `DATEADD('dw DimDate'[full_date], -1, MONTH)` and
therefore does respect the date filters. `MoM Label` turns `Revenue MoM % Latest` into the
"vs last month" text shown beside a figure.

---

## 10. DAX Measures & Calculations

All 57 measures live in one dedicated measure table (the internal table name in the .pbix is `measures (3)`), organised into four display folders. Expressions below are copied verbatim from the final .pbix; no formula has been rewritten or simplified.

Folder counts: 1 Basic (25), 2 Advanced (15), 3 Dynamic (11), Recommendation Dax (6).

Two groups of measures in this table behave differently and are easy to confuse.
`Revenue MoM % Latest`, `GP MoM`, `Orders MoM`, `Margin MoM pt` and `Cancel MoM pt` all use
`REMOVEFILTERS('dw DimDate')` with explicit date ranges taken from the last date that has sales, so they
ignore the Year slicer by design and always compare the latest month with the one before it.
`Revenue LM` is different: it uses `DATEADD('dw DimDate'[full_date], -1, MONTH)` and therefore does
respect the date filters.

### 1 Basic - core aggregates

#### Total Revenue

```dax
CALCULATE(
    SUM('dw FactSales'[revenue]),
    'dw FactSales'[status] <> "Cancelled"
)
```

#### Gross Profit

```dax
CALCULATE(
    SUM('dw FactSales'[gross_profit]),
    'dw FactSales'[status] <> "Cancelled"
)
```

#### Units Sold

```dax
CALCULATE(
    SUM('dw FactSales'[quantity]),
    'dw FactSales'[status] <> "Cancelled"
)
```

#### Total Orders

```dax
CALCULATE(
    COUNTROWS('dw FactSales'),
    'dw FactSales'[status] <> "Cancelled"
)
```

#### All Orders

```dax
COUNTROWS('dw FactSales')
```

#### Gross Margin %

```dax
DIVIDE([Gross Profit], [Total Revenue])
```

#### Cancellation Rate

```dax
DIVIDE(
    CALCULATE(COUNTROWS('dw FactSales'), 'dw FactSales'[status] = "Cancelled"),
    COUNTROWS('dw FactSales')
)
```

#### Delay Rate

```dax
DIVIDE(
    CALCULATE(COUNTROWS('dw FactSales'), 'dw FactSales'[status] = "Delayed"),
    COUNTROWS('dw FactSales')
)
```

#### Total POs

```dax
COUNTROWS('dw FactPurchaseOrders')
```

#### Qty Ordered

```dax
SUM('dw FactPurchaseOrders'[quantity_ordered])
```

#### Qty Received

```dax
SUM('dw FactPurchaseOrders'[quantity_received])
```

#### Late POs

```dax
CALCULATE(
    COUNTROWS('dw FactPurchaseOrders'),
    'dw FactPurchaseOrders'[delay_days] > 0
)
```

#### Avg Lead Time

```dax
AVERAGE('dw FactPurchaseOrders'[actual_lead_days])
```

#### Total Returns

```dax
COUNTROWS('dw FactReturns')
```

#### Returned Units

```dax
SUM('dw FactReturns'[quantity])
```

#### Return Value

```dax
SUM('dw FactReturns'[return_value])
```

#### Total Stock

```dax
CALCULATE(SUM('dw FactInventory'[stock_on_hand]), 'dw FactInventory'[date_key] = MAX('dw FactInventory'[date_key]))
```

#### Stock Value

```dax
CALCULATE(SUM('dw FactInventory'[stock_value]), 'dw FactInventory'[date_key] = MAX('dw FactInventory'[date_key]))
```

#### Warehouse Capacity

```dax
SUM('dw DimWarehouse'[capacity])
```

#### Below Reorder

```dax
CALCULATE(COUNTROWS('dw FactInventory'), 'dw FactInventory'[below_reorder] = TRUE(), 'dw FactInventory'[date_key] = MAX('dw FactInventory'[date_key]))
```

#### Below Safety

```dax
CALCULATE(COUNTROWS('dw FactInventory'), 'dw FactInventory'[below_safety] = TRUE(), 'dw FactInventory'[date_key] = MAX('dw FactInventory'[date_key]))
```

#### Reorder Point

```dax
CALCULATE(SUM('dw FactInventory'[reorder_point]), 'dw FactInventory'[date_key] = MAX('dw FactInventory'[date_key]))
```

#### Safety Stock Level

```dax
CALCULATE(SUM('dw FactInventory'[safety_stock]), 'dw FactInventory'[date_key] = MAX('dw FactInventory'[date_key]))
```

#### Shortage Weeks

```dax
CALCULATE(COUNTROWS('dw FactInventory'), 'dw FactInventory'[below_reorder] = TRUE())
```

#### Below Reorder Flag

```dax
IF ( [Total Stock] < [Reorder Point], 1, 0 )
```

### 2 Advanced - ratios, time intelligence and context-aware measures

#### Avg Order Value

```dax
DIVIDE([Total Revenue], [Total Orders])
```

#### Revenue LM

```dax
CALCULATE(
    [Total Revenue],
    DATEADD('dw DimDate'[full_date], -1, MONTH)
)
```

#### MoM Label

```dax
VAR v = [Revenue MoM % Latest]
RETURN IF(ISBLANK(v), "", IF(v >= 0, "▲ ", "▼ ") & FORMAT(ABS(v), "0.0%") & " vs last month")
```

#### Revenue % of Total

```dax
DIVIDE(
    [Total Revenue],
    CALCULATE([Total Revenue], ALL('dw DimProduct'))
)
```

#### Late PO %

```dax
DIVIDE([Late POs], [Total POs])
```

#### Fill Rate %

```dax
DIVIDE([Qty Received], [Qty Ordered])
```

#### Avg Delay Days

```dax
CALCULATE(
    AVERAGE('dw FactPurchaseOrders'[delay_days]),
    'dw FactPurchaseOrders'[delay_days] > 0
)
```

#### Return Rate %

```dax
DIVIDE([Returned Units], [Units Sold])
```

#### Return Value % of Revenue

```dax
DIVIDE([Return Value], [Total Revenue])
```

#### Revenue MoM % Latest

```dax
VAR LastD = CALCULATE(MAX('dw DimDate'[full_date]), 'dw FactSales')
VAR S1 = DATE(YEAR(LastD), MONTH(LastD), 1)
VAR S0 = EDATE(S1, -1)
VAR Cur = CALCULATE([Total Revenue], REMOVEFILTERS('dw DimDate'), FILTER(ALL('dw DimDate'), 'dw DimDate'[full_date] >= S1 && 'dw DimDate'[full_date] <= LastD))
VAR Prev = CALCULATE([Total Revenue], REMOVEFILTERS('dw DimDate'), FILTER(ALL('dw DimDate'), 'dw DimDate'[full_date] >= S0 && 'dw DimDate'[full_date] < S1))
RETURN DIVIDE(Cur - Prev, Prev)
```

#### GP MoM

```dax
VAR L = CALCULATE(MAX('dw DimDate'[full_date]), 'dw FactSales')
VAR S1 = DATE(YEAR(L), MONTH(L), 1)
VAR S0 = EDATE(S1, -1)
VAR Cur = CALCULATE([Gross Profit], REMOVEFILTERS('dw DimDate'), 'dw DimDate'[full_date] >= S1, 'dw DimDate'[full_date] <= L)
VAR Prev = CALCULATE([Gross Profit], REMOVEFILTERS('dw DimDate'), 'dw DimDate'[full_date] >= S0, 'dw DimDate'[full_date] < S1)
RETURN DIVIDE(Cur - Prev, Prev)
```

#### Orders MoM

```dax
VAR L = CALCULATE(MAX('dw DimDate'[full_date]), 'dw FactSales')
VAR S1 = DATE(YEAR(L), MONTH(L), 1)
VAR S0 = EDATE(S1, -1)
VAR Cur = CALCULATE([All Orders], REMOVEFILTERS('dw DimDate'), 'dw DimDate'[full_date] >= S1, 'dw DimDate'[full_date] <= L)
VAR Prev = CALCULATE([All Orders], REMOVEFILTERS('dw DimDate'), 'dw DimDate'[full_date] >= S0, 'dw DimDate'[full_date] < S1)
RETURN DIVIDE(Cur - Prev, Prev)
```

#### Margin MoM pt

```dax
VAR L = CALCULATE(MAX('dw DimDate'[full_date]), 'dw FactSales')
VAR S1 = DATE(YEAR(L), MONTH(L), 1)
VAR S0 = EDATE(S1, -1)
VAR Cur = CALCULATE([Gross Margin %], REMOVEFILTERS('dw DimDate'), 'dw DimDate'[full_date] >= S1, 'dw DimDate'[full_date] <= L)
VAR Prev = CALCULATE([Gross Margin %], REMOVEFILTERS('dw DimDate'), 'dw DimDate'[full_date] >= S0, 'dw DimDate'[full_date] < S1)
RETURN (Cur - Prev) * 100
```

#### Cancel MoM pt

```dax
VAR L = CALCULATE(MAX('dw DimDate'[full_date]), 'dw FactSales')
VAR S1 = DATE(YEAR(L), MONTH(L), 1)
VAR S0 = EDATE(S1, -1)
VAR Cur = CALCULATE([Cancellation Rate], REMOVEFILTERS('dw DimDate'), 'dw DimDate'[full_date] >= S1, 'dw DimDate'[full_date] <= L)
VAR Prev = CALCULATE([Cancellation Rate], REMOVEFILTERS('dw DimDate'), 'dw DimDate'[full_date] >= S0, 'dw DimDate'[full_date] < S1)
RETURN (Cur - Prev) * 100
```

#### Capacity Utilization %

```dax
DIVIDE([Total Stock], [Warehouse Capacity])
```

### 3 Dynamic - measures that build text for titles, labels and the insight card

#### Top Category

```dax
VAR t = ADDCOLUMNS(VALUES('dw DimProduct'[category]), "p", [Gross Profit])
RETURN MAXX(TOPN(1, t, [p], DESC), 'dw DimProduct'[category])
```

#### Top Warehouse

```dax
VAR t = ADDCOLUMNS(VALUES('dw DimWarehouse'[warehouse_name]), "r", [Total Revenue])
RETURN MAXX(TOPN(1, t, [r], DESC), 'dw DimWarehouse'[warehouse_name])
```

#### Top Product

```dax
VAR t = ADDCOLUMNS(VALUES('dw DimProduct'[product_name]), "r", [Total Revenue])
RETURN MAXX(TOPN(1, t, [r], DESC), 'dw DimProduct'[product_name])
```

#### Sales Insight

```dax
"Top: " & [Top Category] & " | " & [Top Warehouse] & " | " & FORMAT([MoM Label], "+0.0%;-0.0%")
```

#### Procurement Insight

```dax
"Late: " & FORMAT([Late PO %], "0%") & " | Delay: " & FORMAT([Avg Delay Days], "0.0") & "d"
```

#### Dynamic Title

```dax
"Supply Chain Overview | " &
IF(ISFILTERED('dw DimDate'[calendar_year]), SELECTEDVALUE('dw DimDate'[calendar_year], "Multiple Years"), "All Years") &
" | " &
IF(ISFILTERED('dw DimWarehouse'[location]), SELECTEDVALUE('dw DimWarehouse'[location], "Multiple Locations"), "All Locations") &
" | " &
IF(ISFILTERED('dw DimProduct'[category]), SELECTEDVALUE('dw DimProduct'[category], "Multiple Categories"), "All Categories")
```

#### Cancel Subtitle

```dax
VAR T =
    ADDCOLUMNS(
        VALUES('dw DimDate'[year_month]),
        "Rate", [Cancellation Rate]
    )
VAR Mx = MAXX(T, [Rate])
VAR M = MAXX(FILTER(T, [Rate] = Mx), 'dw DimDate'[year_month])
RETURN
    "Peak in " & M & " (" & FORMAT(Mx, "0.00%") & ")  |  Overall " & FORMAT([Cancellation Rate], "0.0%")
```

#### SalesTitle

```dax
"Sales Analysis | " &
IF(ISFILTERED('dw DimDate'[calendar_year]), SELECTEDVALUE('dw DimDate'[calendar_year], "Multiple Years"), "All Years") &
" | " &
IF(ISFILTERED('dw DimWarehouse'[location]), SELECTEDVALUE('dw DimWarehouse'[location], "Multiple Locations"), "All Locations") &
" | " &
IF(ISFILTERED('dw DimProduct'[category]), SELECTEDVALUE('dw DimProduct'[category], "Multiple Categories"), "All Categories")
```

#### Procurement & Suppliers Title

```dax
"Procurement & Suppliers | " &
IF(ISFILTERED('dw DimDate'[calendar_year]), SELECTEDVALUE('dw DimDate'[calendar_year], "Multiple Years"), "All Years") &
" | " &
IF(ISFILTERED('dw DimWarehouse'[location]), SELECTEDVALUE('dw DimWarehouse'[location], "Multiple Locations"), "All Locations") &
" | " &
IF(ISFILTERED('dw DimProduct'[category]), SELECTEDVALUE('dw DimProduct'[category], "Multiple Categories"), "All Categories")
```

#### inventory Title

```dax
"Inventory Management | " &
IF(ISFILTERED('dw DimDate'[calendar_year]), SELECTEDVALUE('dw DimDate'[calendar_year], "Multiple Years"), "All Years") &
" | " &
IF(ISFILTERED('dw DimWarehouse'[location]), SELECTEDVALUE('dw DimWarehouse'[location], "Multiple Locations"), "All Locations") &
" | " &
IF(ISFILTERED('dw DimProduct'[category]), SELECTEDVALUE('dw DimProduct'[category], "Multiple Categories"), "All Categories")
```

#### Returns Title

```dax
"Returns Analysis | " &
IF(ISFILTERED('dw DimDate'[calendar_year]), SELECTEDVALUE('dw DimDate'[calendar_year], "Multiple Years"), "All Years") &
" | " &
IF(ISFILTERED('dw FactReturns'[reason]), SELECTEDVALUE('dw FactReturns'[reason], "Multiple reason"), " All Reasons") &
" | " &
IF(ISFILTERED('dw DimProduct'[category]), SELECTEDVALUE('dw DimProduct'[category], "Multiple Categories"), "All Categories")
```

### Recommendation Dax - evidence text used on the Recommendations & Insights page

#### Ev Revenue

```dax
"Revenue " & FORMAT([Total Revenue] / 1000000, "0.00") & "M with a gross margin of " & FORMAT([Gross Margin %], "0.0%") & ". Revenue is flat month to month."
```

#### Ev Late PO

```dax
"Late PO rate is " & FORMAT([Late PO %], "0.0%") & ", far above a healthy level. Late suppliers are delaying stock."
```

#### Ev Cancel

```dax
"Cancellation rate is " & FORMAT([Cancellation Rate], "0.0%") & " of orders. It peaked in Aug-26 at 6.42%."
```

#### Ev Returns

```dax
"Return rate is " & FORMAT([Return Rate %], "0.00%") & " with a return value of " & FORMAT([Return Value] / 1000000, "0.00") & "M. Aug-26 was the highest month."
```

#### Ev Capacity

```dax
"Capacity utilization is only " & FORMAT([Capacity Utilization %], "0.0%") & ". Most warehouse space is unused."
```

#### Ev Stock

```dax
COALESCE ( [Below Safety], 0 ) & " items are below safety stock and "
    & COALESCE ( [Below Reorder], 0 ) & " are below the reorder point."
```

---

## 11. Visualizations & Analytical Approach

Visual counts per page, as stored in the .pbix:

| Page | Total visuals | Cards | Slicers | Charts | Tables | Buttons | Images / shape |
|---|---|---|---|---|---|---|---|
| Welcome | 1 | - | - | - | - | 1 | - |
| Executive Overview | 28 | 7 | 3 | 5 | - | 6 | 7 |
| Sales Analysis | 27 | 7 | 3 | 5 | - | 6 | 6 |
| Procurement & Suppliers | 25 | 6 | 3 | 4 | 1 | 6 | 5 |
| Inventory Management | 26 | 6 | 3 | 4 | 1 | 6 | 6 |
| Returns Analysis | 26 | 6 | 3 | 5 | - | 6 | 6 |
| Recommendations & Insights | 22 | 6 | 2 | - | - | 12 | 1 shape + 1 image |
| Category Details | 9 | 4 | - | 1 | 1 | 1 | 1 image + 1 shape |
| ToolTip | 4 | 4 | - | - | - | - | - |

Chart types used across the report:

| Chart type | Where | What it is used for |
|---|---|---|
| Line and clustered column combo | Executive Overview, Returns Analysis | Two measures with different units on one time axis (revenue with profit; returned units with return rate) |
| Line chart | Executive Overview, Sales Analysis, Inventory Management | A single rate or level over time |
| Area chart | Returns Analysis | Return value over time, where the magnitude matters more than the exact point |
| Clustered column chart | Sales Analysis, Procurement & Suppliers, Inventory Management | Comparing categories or months on one measure |
| Clustered bar chart | Executive Overview, Procurement & Suppliers, Returns Analysis, Category Details | Ranking categories where the labels are long |
| Column chart | Sales Analysis, Procurement & Suppliers, Inventory Management | Order status split, late-PO rate by supplier, shortage frequency |
| Donut chart | Executive Overview, Procurement & Suppliers, Inventory Management | Part-to-whole share (revenue by warehouse, POs by warehouse, inventory value by category) |
| Gauge | Executive Overview | A single rate against a stated target (late PO % against 15%) |
| Table | Procurement & Suppliers, Inventory Management, Category Details | Detail lists: items below reorder point, top 10 products, the supplier table |
| Card | Every analysis page | One KPI per card, with a month-over-month reference label |

The analytical approach is consistent across pages:

- **One message per visual.** Each chart carries a single comparison, and its title says what the
  comparison is.
- **Ranking is explicit.** "Top 5 Products by Revenue" and "Top 10 Products" limit the list instead of
  relying on the reader to sort.
- **Rates, not just totals.** Cancellation, delay, late-PO, fill, return and capacity-utilisation rates
  are all separate measures, so a large volume cannot hide a bad ratio.
- **Snapshot measures for stock.** Inventory measures filter to the latest `date_key`, so a card reads
  as today's position and a trend chart reads as history.
- **Text is generated by DAX.** The insight card, the page titles and the recommendation evidence are
  measures, not static text boxes, so they follow the current filter selection.

---

## 12. Interactive Features & Filters

**Slicers.** Each page carries its own slicers, and they are not synced between pages, so a selection made
on one page does not carry to the next.

| Page | Slicers |
|---|---|
| Executive Overview | 3: `dw DimDate[calendar_year]`, `dw DimWarehouse[location]`, `dw DimProduct[category]` |
| Sales Analysis | 3: the same three fields |
| Procurement & Suppliers | 3: the same three fields |
| Inventory Management | 3: the same three fields |
| Returns Analysis | 3: `dw DimDate[calendar_year]`, `dw FactReturns[reason]`, `dw DimProduct[category]` |
| Recommendations & Insights | 2: `dw DimDate[calendar_year]`, `dw DimProduct[category]` (no location slicer) |
| Welcome, Category Details, ToolTip | none |

`dw FactReturns[reason]` is a column on the fact table, not a dimension, so Returns Analysis filters the
fact table directly for its reason selection. Recommendations & Insights has no location slicer at all,
so warehouse location is not part of that page's filter context.

**Dynamic titles.** Each page title is a measure that states the active selection:

| Page | Title measure |
|---|---|
| Executive Overview | `Dynamic Title` |
| Sales Analysis | `SalesTitle` |
| Procurement & Suppliers | `Procurement & Suppliers Title` |
| Inventory Management | `inventory Title` |
| Returns Analysis | `Returns Title` |

Each returns "All Years", "All Locations", "All Categories" (or the selected value) by testing
`ISFILTERED` on `dw DimDate[calendar_year]`, `dw DimWarehouse[location]` and
`dw DimProduct[category]`. `Returns Title` tests `dw FactReturns[reason]` in place of location.

**Drill-through.** `Category Details` is a drill-through target page. It shows the four cards, a
revenue-by-sub-category chart and a top-10 product table for the drilled selection, with a button to
return to the previous page.

**Custom tooltip.** `ToolTip` (400 x 300 px) holds four cards and is attached to report visuals as a
hover tooltip.

**Bookmarks.** Six bookmarks exist. **Needs Verification:** their names and behaviour.

**Navigation.** Action buttons move between pages, from Recommendations & Insights to the page behind each
finding, and back from the drill-through page.

**The month-over-month measures and the Year slicer.** `Revenue MoM % Latest`, `GP MoM`, `Orders MoM`,
`Margin MoM pt` and `Cancel MoM pt` remove the date filter (`REMOVEFILTERS('dw DimDate')`) and take
explicit ranges from the last date that has sales. Changing the Year slicer therefore does not change the
movement they show: they always compare the latest month in the model with the month before it.
`Revenue LM` uses `DATEADD('dw DimDate'[full_date], -1, MONTH)` and does follow the date filters.

---

## 13. Key Business Insights

These are the findings the report is built to surface. Items 1 to 6 restate the six evidence measures
on the Recommendations & Insights page; the figures inside those strings are produced at run time by
the measures in section 10. Item 7 draws the procurement and inventory pages together.

1. **Revenue is large but flat.** `Ev Revenue` states the revenue in millions and the gross margin, and
   says revenue is flat month to month. `Revenue MoM % Latest` and `Revenue LM` provide the movement
   behind that statement.
2. **Late purchase orders are the main operational problem.** `Ev Late PO` reports a late-PO rate far
   above a healthy level and points at late suppliers delaying stock. The gauge on Executive Overview
   places that rate against a 15% target.
3. **Cancellations are a recurring cost.** `Ev Cancel` reports the cancellation rate and identifies the
   month in which it peaked. `Cancel Subtitle` builds the same comparison as a chart subtitle, reading
   the peak month and its rate out of `dw DimDate[year_month]`.
4. **Returns are measurable, not anecdotal.** `Ev Returns` reports the return rate and the return value,
   and names the highest month. Returns Analysis then breaks the figure down by product and by reason.
5. **Warehouse space is under-used.** `Ev Capacity` reports capacity utilisation and concludes that
   most warehouse space is unused, which is visible on Inventory Management as stock against capacity.
6. **Stock is sitting below its own limits.** `Ev Stock` counts the items below safety stock and the
   items below the reorder point at the latest snapshot, which is the same population listed in the
   "Items Below Reorder Point" table.
7. **Supplier performance and the stock position are one story.** The late-PO ranking by supplier on
   Procurement & Suppliers and the items below reorder point on Inventory Management read together as
   a single operational problem. The report does not test a causal link between the two; it places them
   where both can be read at once.

---

## 14. Business Recommendations

Each recommendation below is tied to the measure that evidences it and to the page that shows it.

| Recommendation | Evidence measure | Page |
|---|---|---|
| Put the worst suppliers on a formal delivery plan - agreed dates, a penalty for late delivery, and a review of the late-PO rate by supplier each month | `Late PO %`, `Late POs`, `Avg Delay Days` | Procurement & Suppliers |
| Shorten the order-to-delivery cycle where lead time is the driver, rather than holding extra stock against it | `Avg Lead Time`, `Fill Rate %` | Procurement & Suppliers |
| Find out why orders are cancelled and fix the cause at the point it happens; a cancellation is lost revenue that also distorts every rate in the report | `Cancellation Rate`, `Cancel MoM pt` | Sales Analysis |
| Treat returns as a cost line: attack the products with the highest returned units and the reasons that dominate, then track `Return Rate %` monthly | `Return Rate %`, `Return Value`, `Return Value % of Revenue` | Returns Analysis |
| Act on the items already below safety stock and below the reorder point, and review the reorder point itself for the items that keep reappearing in "Most Frequent Shortages" | `Below Safety`, `Below Reorder`, `Shortage Weeks` | Inventory Management |
| Use the unused warehouse capacity deliberately - consolidate slow-moving stock, or reconsider the capacity cost of space that is not being used | `Capacity Utilization %`, `Total Stock`, `Warehouse Capacity` | Inventory Management |
| Keep the six findings on one page with their evidence and re-read that page each month, so the same problems do not stay open across periods | the six `Recommendation Dax` measures | Recommendations & Insights |

---

## 15. Dashboard Screenshots

![Welcome](Dashboard_Screenshots/01_Welcome.png)
*Welcome - the cover page and the single button that enters the report.*

![Executive Overview](Dashboard_Screenshots/02_Executive_Overview.png)
*Executive Overview - headline KPIs with month-over-month labels, revenue and profit by month, revenue by category and warehouse, the late-PO gauge against the 15% target, cancellation rate by month and the dynamic insights card.*

![Sales Analysis](Dashboard_Screenshots/03_Sales_Analysis.png)
*Sales Analysis - revenue by month, revenue by category, the top five products, the order status split, and cancellation and delay rates by category.*

![Procurement & Suppliers](Dashboard_Screenshots/04_Procurement_and_Supplier_Performance.png)
*Procurement & Suppliers - purchase order KPIs, ordered versus received by month, late-PO rate by category and by supplier, and POs by warehouse.*

![Inventory Management](Dashboard_Screenshots/05_Inventory_Management.png)
*Inventory Management - stock and stock value, items below reorder point and safety stock, inventory value by category, stock against capacity, stock level trend and the most frequent shortages.*

![Returns Analysis](Dashboard_Screenshots/06_Returns_Analysis.png)
*Returns Analysis - returned units, return rate and return value, top returned products, and the monthly trend of returned units, return rate and return value.*

![Recommendations & Insights](Dashboard_Screenshots/07_Recommendations_and_Insights.png)
*Recommendations & Insights - six findings, each with its evidence, a recommendation and a button to the page behind it.*

**Before these images render:** the seven files are not in this package yet. They have to be uploaded to
`PowerBI/Dashboard_Screenshots/` with exactly these names, or GitHub shows a broken image on each line
above.

Note on the fourth file name: the page is called **Procurement & Suppliers** in the report. The path here
is `04_Procurement_and_Supplier_Performance.png`. **Needs Verification:** confirm that name against the
file actually saved, and if it differs, rename this line and the tree in section 16 to match.

The two utility pages (`Category Details`, `ToolTip`) are not screenshotted here; they are reached from
inside the report.

---

## 16. Project Files Structure

```
PowerBI/
├── README.md
├── Supply_Chain_Dashboard.pbix
└── Dashboard_Screenshots/
    ├── 01_Welcome.png
    ├── 02_Executive_Overview.png
    ├── 03_Sales_Analysis.png
    ├── 04_Procurement_and_Supplier_Performance.png
    ├── 05_Inventory_Management.png
    ├── 06_Returns_Analysis.png
    └── 07_Recommendations_and_Insights.png
```

| File | What it is |
|---|---|
| `README.md` | This document |
| `Supply_Chain_Dashboard.pbix` | The Power BI report: 9 pages, 57 DAX measures, the report model |
| `Dashboard_Screenshots/` | One full-page screenshot per report page, named as referenced in section 15 |

---

## 17. How to Open & Use the Dashboard

1. Install **Power BI Desktop** (free, Windows). The report was built and saved in PBIR format, so use a
   current version of Power BI Desktop.
2. Open `Supply_Chain_Dashboard.pbix`.
3. When Power BI prompts for the data source, it needs access to the `SupplyChainDB` database on SQL
   Server. Without that connection the report cannot refresh (see section 18). If the model uses
   DirectQuery rather than Import, the pages will not load at all; which storage mode the model uses
   needs verification.
4. Pages are set to FitToPage, so each page scales to the window. Use the navigation buttons on the
   pages, or the page tabs at the bottom of the canvas.
5. To use the filters: pick a Year, Location and Category in the slicer bar. The page title updates to
   show the selection.
6. To see category detail: right-click a category on a chart and drill through to `Category Details`.
   Use the button on that page to go back.
7. To see the tooltip: hover a visual that has the `ToolTip` page attached.
8. The Recommendations & Insights page is the place to start a review: read the six rows, then follow
   each arrow button to the page that supports the finding.

---

## 18. Data Refresh & SQL Server Connection

The `.pbix` connects to the SQL Server database **`SupplyChainDB`**, reading the `dw` schema tables
listed in section 4. No connection string, server name or credential is stored in this repository, and
none should be added to it.

Refreshing the report requires the machine running Power BI Desktop (or the Power BI service) to reach
that SQL Server instance with its own credentials. Nothing in this repository sets up a scheduled
refresh, a gateway or stored credentials; if any of those exist for this project, they are configured
outside the repository and **need verification** before being described here.

---

## 19. Limitations & Assumptions

**Model**

- The relationship list is not verified from the file. The presentation and documentation state 13
  relationships; the exact key pairs, the cardinality and any inactive relationship **need verification**
  in Model view.
- `dw DimCustomer` and `dw DimSupplier` are in the model but no measure references them, so their columns
  and the fields the visuals group by on them **need verification**.
- `Measures (2)` appears to hold no measures; its purpose **needs verification**.
- The storage mode of the model (Import or DirectQuery) **needs verification**. The refresh behaviour in
  sections 17 and 18 assumes the ordinary case: the data is loaded into the model and a refresh re-reads
  it from SQL Server.
- `dw FactReturns` has no warehouse filter path, which is why Returns Analysis filters by reason instead of
  location.

**Measures**

- The month-over-month measures `Revenue MoM % Latest`, `GP MoM`, `Orders MoM`, `Margin MoM pt` and
  `Cancel MoM pt` ignore the Year slicer by design: they remove the date filter and compare the latest
  month in `dw FactSales` with the month before it. `Revenue LM` is the exception and does follow the date
  filters.
- `Capacity Utilization %` divides a snapshot numerator (latest inventory units) by a static denominator
  (summed warehouse capacity that is not date-filtered). It is a point-in-time reading, and it moves with
  the Location slicer.
- `Shortage Weeks` counts inventory rows flagged `below_reorder` across all dates rather than counting
  distinct weeks, so it is a row count, not a calendar count. Read it as a volume of shortage records.
- Three evidence measures contain fixed text: `Ev Cancel` names the peak month and its rate in the string,
  `Ev Returns` names the highest month, and `Ev Revenue` states that revenue is flat. Those phrases do not
  change with the slicers, so the numbers around them can move while the sentence does not.
- The 15% late-PO target on the gauge is a reference level set for the dashboard. It is not a contractual
  or industry figure.
- `Gross Margin %` uses `Gross Profit` / `Total Revenue`, both of which exclude `Cancelled` orders;
  `All Orders` is the only measure that counts every row.

**Report**

- The seven screenshots referenced in section 15 must be uploaded at those exact paths before the images
  render on GitHub.
- The six bookmarks **need verification**: their names and behaviour.
- Two report details **need verification**: the field `Category Details` is drilled through on, and which
  visuals carry the `ToolTip` page.

**Data**

- The date range of the data, and whether the final month in the date table is complete, **need
  verification**. Read the last point of any trend chart with that in mind.
- The report shows no data-quality caveats of its own. Data preparation and its known issues are
  documented in the rest of the project, not here.

---

## 20. Future Improvements

- Record the model properly: document all 13 relationships, their keys and any inactive ones in section 5.
- Give every measure a description in the model, so a reader of the .pbix sees the definition in the
  formula bar tooltip.
- Replace the fixed sentences in `Ev Cancel`, `Ev Returns` and `Ev Revenue` with measures that compute
  the peak month and the trend, so the wording follows the filter selection.
- Make the MoM measures respond to the Year slicer, or label them explicitly as "latest month vs
  previous month" on the cards.
- Make the slicers consistent across pages (Returns Analysis uses Reason in place of Location), or
  document the difference on the page.
- Add a data-quality or assumptions page to the report, so the caveats travel with the dashboard.
- Add a scheduled refresh through a gateway once the environment for it exists, and document it in
  section 18.
- Add the two utility pages to the screenshot set so the repository shows the whole report.

---

*Project: Supply Chain Inventory Analytics - DEPI round 5. Power BI report, 9 pages, 57 DAX measures.*
