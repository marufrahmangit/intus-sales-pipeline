"""Export the final mart to CSV for the Power BI dashboard.

Run after `dbt build`, from the project root:
    python scripts/export_for_powerbi.py
"""
from pathlib import Path

import duckdb

DB_PATH = "intus_sales_pipeline.duckdb"
OUT_PATH = Path("dashboard/fct_sales_pipeline_health.csv")

OUT_PATH.parent.mkdir(exist_ok=True)
with duckdb.connect(DB_PATH, read_only=True) as con:
    con.sql("select * from marts.fct_sales_pipeline_health order by opportunity_id").write_csv(str(OUT_PATH))
    rows = con.execute("select count(*) from marts.fct_sales_pipeline_health").fetchall()[0][0]
print(f"Exported {rows} rows to {OUT_PATH}")
