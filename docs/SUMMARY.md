# Written summary

## Model design and final grain

Grain: `fct_sales_pipeline_health` has one row per CRM opportunity (20 rows). I keep every source opportunity. I don't drop the ineligible ones. I flag them with `is_eligible = false` and an `ineligibility_reason`. This way the mart reconciles back to the source, and the semantic metrics filter on the flags.

Layers:

| Layer | Models | Role |
|---|---|---|
| Raw (seeds) | 4 CSVs, loaded as text | Exact copy of the source |
| Staging (views) | `stg_crm__opportunities`, `stg_crm__tasks`, `stg_crm__opportunity_stage_history`, `stg_crm__sales_people` | Trim, cast types, turn blanks into NULL. No business logic |
| Intermediate (views) | `int_opportunity_latest_stage`, `int_opportunity_task_summary` | Latest stage and pipeline category. Open, overdue and latest task activity per opportunity |
| Mart (table) | `fct_sales_pipeline_health` | Joins owner, stage and tasks onto each opportunity and applies the eligibility, stale and follow-up rules |

Design choices:
- All time logic runs against one `reporting_date` var (default `2026-08-21`, the day after the latest activity in the data), through a `reporting_date()` macro. Results are reproducible, and I can re-run them for any date.
- I use cross-database SQL (`dbt.datediff`, `||`), so the models stay portable to Redshift.
- `follow_up_reason` lists every condition that applies (stale, overdue tasks, no recent follow-up). The queue explains itself.
- Semantic layer: I use the latest dbt 1.12 spec (semantic model nested on the model, entity and dimensions on columns, simple metrics). The primary entity is `opportunity`. The default time dimension is `created_date`. Dimensions cover team lead, owner, role, stage, pipeline category, eligibility and follow-up status.
- Metrics: eligible active pipeline amount, stale pipeline amount, stale opportunity count, stale pipeline rate (stale amount divided by eligible amount), and pipeline requiring follow-up amount (the task metric). A dashboard exposure links the mart and all five metrics.

## Notable assumptions

- Days are whole calendar days between dates. Stale means more than 14 days in the current stage. Recent follow-up means activity within the last 14 days.
- Latest stage ties: when two stage events share a timestamp (OPP-020), the higher `stage_event_id` wins.
- Recent follow-up follows the brief literally. If any task was completed, I use the latest completion, even if a newer task was created later (e.g. OPP-011). I use the latest task creation only when no task was completed.
- Overdue means an open task with a due date before the reporting date. Tasks with no due date are never overdue.
- Data quality:
  - Owner E404 is not in the roster, so OPP-013 is not eligible.
  - Stages outside the mapping ("Discovery") become `unknown`.
  - Tasks with no opportunity (T025, T026) are excluded.
  - The missing amount on OPP-010 stays NULL. I flag it with `is_amount_missing`, and it counts as 0 in sums.
- The stale pipeline rate is amount-based, so larger stuck deals weigh more.

## Validation performed

- `dbt build`: PASS=56, ERROR=0. This covers seeds, models and these tests:
  - Generic tests: `unique` and `not_null` on the key, `accepted_values` on `pipeline_category` and `task_status`, `not_null` on every flag, and a `relationships` test back to staging.
  - Singular business-rule tests: grain equals the source opportunity count; eligible rows pass every rule; stale and follow-up apply only to eligible rows; the follow-up flag matches its formula; overdue <= open <= total tasks.
  - Unit tests: the tie-break and category mapping; overdue rules, NULL due dates, the activity fallback and orphan tasks.
- Mutation test: I reversed the tie-break on purpose. The unit test failed and dbt skipped the 28 downstream nodes. After I restored it, all tests passed.
- `mf validate-configs`: 0 errors and 0 warnings on semantics, semantic models, dimensions, entities and metrics.
- Reconciliation: I checked OPP-001, OPP-004, OPP-006 and OPP-011 by hand from the raw CSVs against the mart. MetricFlow results matched direct SQL on the mart. The Power BI DAX measures matched both (1,070,000, 849,000, 7, 79.3%, 849,000).
- The full commands and output are in [`validation_output.md`](validation_output.md).

## Limitations and recommended follow-up

- The dashboard reads a CSV snapshot of the mart, because dbt Core cannot serve the Semantic Layer to BI tools. So the metric logic is repeated in DAX and reconciled against MetricFlow. In production I would connect Power BI to the dbt Semantic Layer (dbt Cloud) or to Redshift directly.
- Confirm the recent-follow-up rule with Sales Ops. The literal rule ignores a newer open task when an older one was completed. Using the latest of completion or creation may match intent better.
- Move the stage mapping into a seed owned by Sales Ops, and decide where "Discovery" belongs.
- Owner data quality: about 232K of pipeline has inactive or missing owners. Add an owner reassignment process, and a warn-level relationship test from opportunities to sales people.
- Track the trend: snapshot the mart daily (dbt snapshots) so stale rates can be compared over time.
- Small sample: with 20 opportunities, the rates swing on single deals.
