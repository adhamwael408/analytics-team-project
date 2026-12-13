# Supply Chain & Inventory Management Analytics System

End-to-end analytics for a distribution business: raw operational CSVs are cleaned in Python, modelled into a SQL Server star schema, and reported in a 7-page Power BI dashboard.

DEPI Round 5 graduation project. Supervisor: Dr. Sarah Abdelmoaty.

## Team

| Name | Role |
| --- | --- |
| Adham Wael El-Sayed | Team leader; documentation, business questions, project follow-up, Power BI dashboard DAX and data model |
| Alaa Mansour Abdel Halim | Python data cleaning and exploratory data analysis |
| Roqa Ahmed Abdullah | SQL Server database: staging, star schema, data quality checks |

## Pipeline

1. Raw CSV files for sales, purchasing, inventory and returns, covering Sep 2025 to Aug 2026: 5,884 sales orders, 12 suppliers, 10,600 inventory records.
2. Python: cleaning and exploratory data analysis.
3. SQL Server database `SupplyChainDB`: the cleaned files are loaded into the staging schema `stg`, cleaned and validated, then modelled into a star schema in `dw` (5 dimensions, 4 fact tables).
4. Power BI: the dashboard reads the `dw` tables and reports on seven pages: Welcome, Executive Overview, Sales Analysis, Procurement & Supplier Performance, Inventory Management, Returns Analysis, and Recommendations & Insights.

## Repository structure

```
Final_Project_Supply_Chain/
├── README.md        this file
├── Database/        SQL Server work: SupplyChainDB_SQL_Scripts.sql, README, ERD, data quality checks, views
├── Python/          03_Python_Data_Cleaning/ (cleaning_fixed.py, Cleaning_Documentation.md, raw_data/, clean_data/, manual_additions/) and 04_EDA/ (EDA_Analysis.ipynb, charts/)
└── PowerBI/         the .pbix dashboard file, a README explaining the pages and measures, and screenshots of the seven pages
```

The final report, the presentation and the booklet are submitted with the project and linked from the booklet; they are not stored in this repository.

## Results

| Metric | Value |
| --- | --- |
| Revenue, excluding cancelled orders | 711.98M |
| Gross margin | 26.3% |
| Late purchase orders | 50.7%, average delay 8.97 days |
| Return rate | 1.08% |
| Return value | 7.91M |
| Stock value | 759.81M |
| Capacity utilization | 34.2% |

These are the figures reported on the dashboard, the presentation and the booklet.

## Tools

Python (pandas, numpy, matplotlib, seaborn), SQL Server with SSMS, Power BI with DAX.

## How to reproduce

Before running the script, two things have to exist in SQL Server:

- The database `SupplyChainDB`.
- The seven CSV files imported as temporary staging tables (`dbo.sales_orders_temp`, `dbo.purchase_orders_temp`, `dbo.inventory_temp`, `dbo.returns_temp`, `dbo.products_temp`, `dbo.suppliers_temp`, `dbo.warehouses_temp`), which the script's second block loads from.

Then:

1. Open `Database/SupplyChainDB_SQL_Scripts.sql` in SSMS and run it block by block, top to bottom. Blocks 1 to 3 create and fill the `stg` schema; the later blocks build and check the `dw` tables.
2. Create `dw.DimDate`, `dw.DimSupplier` and `dw.DimWarehouse` in SSMS before the blocks that query them; the script itself creates `dw.DimCustomer`, the four fact tables and the views, and rebuilds `dw.DimProduct` from staging.
3. Open the `.pbix` file in `PowerBI/` and point it at the `SupplyChainDB` instance.

The script is an ordered record of what was run, not a single-click rebuild: it expects the temporary tables from step 1 and the three dimensions from step 2 to be in place first.
