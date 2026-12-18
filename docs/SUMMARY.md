# Written summary

## Model design and final grain

The final table, `fct_sales_pipeline_health`, has one row per CRM opportunity (20 rows). Every opportunity from the source is included. Opportunities that don't qualify for the active pipeline are not removed; they are marked with `is_eligible = false` and an `ineligibility_reason` that says why. That way the table always matches the source, and the metrics simply filter on the flags.

The project is built in four layers:

| Layer | Models | What it does |
|---|---|---|
| Raw (seeds) | 4 CSVs, loaded as text | An exact copy of the source files |
| Staging (views) | `stg_crm__opportunities`, `stg_crm__tasks`, `stg_crm__opportunity_stage_history`, `stg_crm__sales_people` | Trims text, sets data types and turns blanks into NULL. No business rules |
| Intermediate (views) | `int_opportunity_latest_stage`, `int_opportunity_task_summary` | Finds each opportunity's latest stage and pipeline category, and counts its open and overdue tasks and latest task activity |
| Mart (table) | `fct_sales_pipeline_health` | Brings the owner, stage and task details together for each opportunity and applies the eligibility, stale and follow-up rules |

A few design choices:
- Every date calculation uses one `reporting_date` setting (default `2026-08-21`, the day after the latest activity in the data). The results are repeatable, and the whole pipeline can be re-run for any other date.
- The SQL uses functions that work across databases (`dbt.datediff`, `||`), so the models can move to Redshift without changes.
- `follow_up_reason` lists every reason an opportunity needs attention (stale, overdue tasks, no recent follow-up), so the follow-up queue explains itself.
- The semantic layer uses the latest dbt 1.12 format, where the semantic model, entity and dimensions are defined on the model's own columns. The main entity is `opportunity`, the default date is `created_date`, and the dimensions allow slicing by team lead, owner, role, stage, pipeline category, eligibility and follow-up status.
- There are five metrics: eligible active pipeline amount, stale pipeline amount, stale opportunity count, stale pipeline rate (stale amount divided by eligible amount), and pipeline requiring follow-up amount (the task-related metric). A dashboard exposure links the table and all five metrics.

## Notable assumptions

- Days are counted as whole calendar days. "Stale" means more than 14 days in the current stage, and "recent follow-up" means task activity in the last 14 days.
- If two stage changes have the same timestamp (OPP-020), the one with the higher `stage_event_id` counts as the latest.
- Recent follow-up follows the brief exactly: if any task was completed, the latest completion date is used, even if a newer task was created afterwards (for example OPP-011). The latest task creation date is used only when no task has been completed.
- A task is overdue when it is still open and its due date is before the reporting date. A task with no due date is never overdue.
- Data quality issues and how they are handled:
  - OPP-013's owner (E404) is not in the sales team list, so it is not eligible.
  - A stage that isn't in the mapping ("Discovery") is treated as `unknown`.
  - Tasks with no opportunity (T025, T026) are left out.
  - OPP-010 has no amount. It stays NULL, is flagged with `is_amount_missing`, and counts as 0 in totals.
- The stale pipeline rate is based on amount, not count, so large stuck deals carry more weight.

## Validation performed

- `dbt build` passed with 56 checks and 0 errors. This includes:
  - Standard tests: `unique` and `not_null` on the opportunity ID, `accepted_values` on `pipeline_category` and `task_status`, `not_null` on every flag, and a `relationships` test back to the source.
  - Business-rule tests: the table has exactly one row per source opportunity; eligible rows pass every rule; the stale and follow-up flags only apply to eligible rows; the follow-up flag matches its formula; and overdue ≤ open ≤ total tasks.
  - Unit tests on small made-up data: the tie-break, the stage mapping, the overdue rules, tasks with no due date, the activity fallback and orphan tasks.
- To make sure the tests really catch mistakes, I broke the tie-break on purpose. The unit test failed and dbt skipped the 28 steps that depend on it. After I fixed it, everything passed again.
- `mf validate-configs` found 0 errors and 0 warnings in the semantic layer.
- I checked four opportunities by hand (OPP-001, OPP-004, OPP-006, OPP-011), working from the raw CSVs, and they matched the final table. The MetricFlow results matched plain SQL on the table, and the Power BI measures matched both: 1,070,000, 849,000, 7, 79.3% and 849,000.
- The exact commands and their output are in [`validation_output.md`](validation_output.md).

## Limitations and recommended follow-up

- The dashboard reads a CSV export of the final table, because dbt Core can't serve the semantic layer to BI tools. The metric formulas are therefore repeated in Power BI and checked against MetricFlow. In production, I would connect Power BI to the dbt Semantic Layer (dbt Cloud) or directly to Redshift.
- The recent follow-up rule should be confirmed with Sales Ops. Followed exactly, it ignores a newer open task when an older task was completed; using whichever date is later may match what they intend.
- The stage mapping could move into a small reference file owned by Sales Ops, and someone needs to decide where "Discovery" belongs.
- About 232K of pipeline has owners who are inactive or missing. These deals should be reassigned, and a warning-level test could flag new cases automatically.
- Saving a daily snapshot of the table (dbt snapshots) would show whether the stale rate is improving over time.
- With only 20 opportunities, a single deal can move the rates a lot.
