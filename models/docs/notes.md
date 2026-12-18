# Working notes – Intus Sales Pipeline task

## Setup
- dbt Core 1.12.8 + dbt-duckdb 1.12.0, Python 3.13, Windows 11.
- Stayed on dbt v1 (not v2): DuckDB works locally, and MetricFlow can validate the semantic layer on v1.
- Reporting date is a dbt var: `reporting_date = 2026-08-21` (day after the latest activity in the data).
  Override: `dbt build --vars '{reporting_date: "2026-09-01"}'`. Used via the `reporting_date()` macro.
- Clarification email sent to Mr Evaldas about the reporting date and environment.

## Model structure
| Layer | Models | Materialization | Purpose |
|---|---|---|---|
| raw (seeds) | 4 CSVs | table | Exact copy of source, all columns loaded as text |
| staging | stg_crm__opportunities, stg_crm__tasks, stg_crm__opportunity_stage_history, stg_crm__sales_people | view | Trim, cast types, blank → NULL. No business logic |
| intermediate | int_opportunity_latest_stage, int_opportunity_task_summary | view | Latest stage + category; task counts and latest activity |
| marts | fct_sales_pipeline_health | table | One row per opportunity with all flags |

## Data issues found and how I handled them
| Issue | Where | Handling |
|---|---|---|
| Owner not in sales people | OPP-013 (E404) | Not eligible, reason "Owner not found" |
| Inactive owner | OPP-007, OPP-012 | Not eligible |
| Owner role not Rep/Manager | OPP-008 (SDR), OPP-009 (Account Executive) | Not eligible |
| Test record | OPP-015 | Not eligible |
| Stage outside mapping ("Discovery") | OPP-019 | Category = unknown |
| Two stage events at the same timestamp | OPP-020 | Higher stage_event_id wins → Negotiation |
| Missing amount | OPP-010 | Kept NULL, flagged `is_amount_missing`, adds 0 to sums |
| Tasks with no opportunity | T025, T026 | Excluded (orphans) |
| Open task with no due date | T014 | Never overdue |

## Assumptions
- Day counts are whole calendar days between dates. Stale = more than 14 days; recent follow-up = 14 days or fewer.
- Recent follow-up follows the brief literally: if any task was completed, use the latest completion date,
  even if a newer task was created later (e.g. OPP-011: completed 16 Jul, new task 7 Aug → latest activity 16 Jul).
- Opportunities with no tasks have no recent follow-up.
- Opportunities with no stage history would be "unknown" (none in this data).
- Eligibility reasons are checked in the brief's order; the first failing rule is shown.

## Results (reporting date 2026-08-21)
- 20 rows, 20 unique opportunities.
- 10 eligible, 7 stale, 7 requiring follow-up (the same 7 deals).

## Tests
- Generic (YAML): unique/not_null on IDs, accepted_values on task_status and pipeline_category,
  not_null on all flags, relationships from mart to staging.
- Singular (tests/*.sql): one row per source opportunity; eligible deals pass every rule;
  stale/follow-up only for eligible; follow-up flag matches its formula; overdue ≤ open ≤ total tasks.
- Unit tests: tie-break and category mapping; overdue rules, NULL due date, activity fallback, orphan tasks.

## Validation log
- `dbt debug` → All checks passed.
- `dbt build` → PASS=53, WARN=0, ERROR=0.
- Mutation test: changed tie-break `stage_event_id desc` → `asc`. The unit test failed
  (ERROR=1, SKIP=28 downstream). Restored → PASS=53.
- Manual reconciliation from raw CSVs vs the mart:
  - OPP-006: 52 days in stage (stale); T008 overdue (due 15 Jul, open); T009 not overdue (due 25 Aug);
    no completed tasks → latest creation 10 Aug = 11 days → recent follow-up. Matches.
  - OPP-001, OPP-004, OPP-011 also checked. Match.

## To do
- [ ] Semantic model + 5 metrics
- [ ] Exposure
- [ ] Power BI dashboard (.pbix + PDF)
- [ ] Final validation commands and output
- [ ] Written summary + README