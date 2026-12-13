
# Python: Data Cleaning and EDA

Part of the Supply Chain & Inventory Management Analytics System. Python cleans the 7 raw CSV tables, then explores them before they go into SQL Server.

## Folders

- [03_Python_Data_Cleaning](03_Python_Data_Cleaning/): the cleaning script, its documentation and the data
  - [cleaning_fixed.py](03_Python_Data_Cleaning/cleaning_fixed.py): the cleaning pipeline
  - [Cleaning_Documentation.md](03_Python_Data_Cleaning/Cleaning_Documentation.md): every decision and why
  - [raw_data](03_Python_Data_Cleaning/raw_data/): the 7 raw tables
  - [clean_data](03_Python_Data_Cleaning/clean_data/): the 7 cleaned tables
  - [manual_additions](03_Python_Data_Cleaning/manual_additions/): the 8 sales orders added by hand
- [04_EDA](04_EDA/): exploratory analysis
  - [EDA_Analysis.ipynb](04_EDA/EDA_Analysis.ipynb): the notebook
  - [charts](04_EDA/charts/): the 7 charts

## Cleaning in numbers

- Sales orders: 6,090 rows to 5,884 (90 duplicates and 124 zero-quantity rows removed, 8 orders added by hand)
- Date errors: 598 to 0
- Duplicates removed: 159 inventory, 36 purchase orders, 4 products
- 20 returns above the ordered quantity are kept and flagged (qty_check)

## How to run

    python cleaning_fixed.py raw_data clean_data

Run it from inside 03_Python_Data_Cleaning. The EDA notebook reads ../03_Python_Data_Cleaning/clean_data/, so run it from the 04_EDA folder.
