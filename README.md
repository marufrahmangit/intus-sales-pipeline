# Sales Pipeline Follow-up – dbt + DuckDB + Power BI

Technical exercise for the Intus Windows Analytics Engineer role. It shows Sales Operations which active opportunities are stale or need follow-up, and why.

![Dashboard](dashboard/sales_pipeline_follow_up.png)

## Submission at a glance

| Deliverable | Where |
|---|---|
| dbt models (final mart `fct_sales_pipeline_health`, one row per opportunity) | [`models/`](models/) |
| Tests and documentation | [`models/**/_*.yml`](models/), [`tests/`](tests/) |
| Semantic model and 5 metrics (latest dbt 1.12 spec) | [`models/marts/_marts.yml`](models/marts/_marts.yml) |
| Exposure | [`models/marts/_exposures.yml`](models/marts/_exposures.yml) |
| Dashboard | [`dashboard/`](dashboard/): `.pbix`, `.pdf`, `.png` |
| Validation commands and output | [`docs/validation_output.md`](docs/validation_output.md) |
| Written summary | [`docs/SUMMARY.md`](docs/SUMMARY.md) |

## Quick start

Requires Python 3.10–3.13.

```bash
python -m venv .venv
source .venv/bin/activate          # Windows PowerShell: .venv\Scripts\Activate.ps1
pip install -r requirements.txt

dbt build                          # loads seeds, builds models, runs all tests
mf validate-configs                # validates the semantic layer
python scripts/run_validation.py   # re-runs every check and saves docs/validation_output.md
python scripts/export_for_powerbi.py   # exports the mart to CSV for the dashboard
```

No database setup is needed: DuckDB creates `intus_sales_pipeline.duckdb` locally, and `profiles.yml` is included.

To evaluate the pipeline on a different date:
```bash
dbt build --vars '{reporting_date: "2026-09-01"}'
```

## Project structure

```
seeds/                      4 source CSVs (loaded as text into the raw schema)
models/
  staging/                  stg_crm__* : typed, trimmed copies of each source
  intermediate/             int_opportunity_latest_stage, int_opportunity_task_summary (+ unit tests)
  marts/                    fct_sales_pipeline_health, semantic model, metrics, exposure
  utilities/                metricflow_time_spine
macros/                     reporting_date(), generate_schema_name()
tests/                      singular business-rule tests
scripts/                    run_validation.py, export_for_powerbi.py
dashboard/                  Power BI file, PDF, screenshot and data snapshot
docs/                       SUMMARY.md, validation_output.md, notes.md
```

## Results (reporting date 21 Aug 2026)

| Metric | Value |
|---|---|
| Eligible active pipeline amount | 1,070,000 |
| Stale pipeline amount | 849,000 |
| Stale opportunity count | 7 |
| Stale pipeline rate | 79.3% |
| Pipeline requiring follow-up amount | 849,000 |

**Risk:** 79% of the eligible pipeline is stale, and 95% of the stale amount sits in Proposal and Negotiation (33–34 days on average). All of Casey Nguyen's eligible pipeline is stale.

**Action:** hold a weekly review that starts with the 50+ day late-stage deals, and reassign the 232K of pipeline whose owners are inactive or missing.

## Stack

dbt Core 1.12.8 · dbt-duckdb 1.12.0 · dbt-metricflow 0.16.0 · DuckDB · Power BI Desktop
