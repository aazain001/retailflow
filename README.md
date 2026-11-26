# RetailFlow — E-commerce Analytics on AWS + Snowflake + dbt (+ LLM box)

End-to-end ELT pipeline for e-commerce data, built to be interview-ready:
raw files in AWS S3 → Snowflake RAW → dbt staging / intermediate / marts →
one unified Streamlit dashboard (fixed KPIs + charts on top, LLM box below).
Power BI in Fabric remains the optional Phase 3 executive view — see below.

1. \*\*Status (Nov 2026): core complete — S3 → Snowflake → dbt → Streamlit
dashboard live with real numbers, LLM box working (Groq free tier).\*\*

This is the Snowflake + dbt counterpart to a Microsoft Fabric project
(PySpark / Delta Lake / medallion / Power BI, DP-600). Same business questions,
different stack — so the trade-offs are real, not just tool names.

## Architecture

```
CSV files
  → AWS S3 (landing, year/month/day partitions)
  → Snowflake external stage + COPY INTO RETAILFLOW.RAW.*
  → dbt: staging (clean) → intermediate (join) → marts (star schema)
  → Streamlit dashboard on MARTS (KPIs + charts, fixed SQL, read-only)
  → Phase 2, in the same dashboard: LLM box → validated SELECT only → MARTS (read-only)
  → Optional Phase 3: Power BI in Fabric on the same MARTS (executive view)
```

## What the marts answer

- Repeat purchase rate, customer lifetime value, category revenue
- Top customers / products, revenue by category and month
- Customer movement over time (SCD Type 2 snapshot)

## Models

| Layer | Models | Why it matters |
| --- | --- | --- |
| Staging | `stg_orders`, `stg_customers`, `stg_products` | Types, dedupe, no business logic |
| Intermediate | `int_order_lines` | One grain, one join, reused by marts |
| Marts | `dim_customers`, `dim_products`, `fact_orders` | Star schema, the only tables BI / LLM may use |
| Snapshots | `snap_customers` | SCD Type 2 on city / country |
| Tests | `unique`, `not_null`, `accepted_values` + custom `revenue_reconciles` | Mart revenue must match staging revenue |

`fact_orders` is incremental on `order_date`, so late-arriving orders are
handled without a full refresh.

## Phase 2 — Unified Streamlit dashboard with LLM box inside (app/)

One page, two parts, same marts:

- **Top — fixed dashboard:** total revenue, total orders, customers,
  revenue by category, revenue by month, top 10 customers. All fixed SQL,
  no LLM involved.
- **Bottom — LLM box:** ask in plain English, get SQL + table + chart:

> "Top 5 customers by revenue last quarter?"

Flow: Streamlit input → LLM (schema + examples in the prompt) → `sql_guard.py`
validates it (SELECT only, allow-listed tables only, LIMIT enforced) →
Snowflake read-only user runs it → table + chart.

The LLM never writes to the warehouse. That guardrail is the point.

Note: a Power BI dashboard is NOT made the same way as this Streamlit
dashboard — Power BI is drag-and-drop in Power BI Desktop with DAX and a
semantic model, Streamlit is Python code in `app.py`. They show the same
marts, but one is built visually and the other is built in code. That is
why this project keeps both: Power BI for business users, Streamlit for
the interactive + LLM demo.

## Daily ingestion — what happens when a file lands in S3 every day

Files are partitioned by date and never overwritten:

```
s3://<your-bucket>/retailflow/raw/orders/date=2026-11-04/orders.csv
```

Two ingestion options, both in `aws/` — pick one, don't run both on the same files:

- **Option A — Snowpipe (`aws/snowpipe_setup.sql`, production-like):**
  S3 event → Snowpipe loads `RAW` within minutes and tracks loaded files,
  so a file is never loaded twice. Manual demo version:
  `ALTER PIPE RETAILFLOW.RAW.PIPE_ORDERS REFRESH;`
- **Option B — Scheduled COPY (`aws/daily_load.sql`, simpler to show):**
  At 06:00 IST, load only the new date folder. Replace `<YYYY-MM-DD>` with
  that date. Note: plain COPY does not track files like Snowpipe does,
  so check COPY\_HISTORY before re-running a date. The COPY uses an explicit
  column list because the RAW tables have an extra `_loaded_at` column the
  CSVs do not have.

Then the daily timer runs dbt (`.github/workflows/dbt-schedule.yml`,
`00:30 UTC = 06:00 IST`, plus manual `workflow_dispatch`):

```
File lands 2am → COPY / Snowpipe loads RAW → 6am dbt build →
incremental fact_orders processes only new order_dates → tests pass →
Streamlit dashboard shows the new day
```

A late file is still picked up on the next run, because the incremental
watermark is the max `order_date` already in the mart, not yesterday's
calendar date. If a run fails, it fails visibly in GitHub Actions — the
mart is not silently updated with bad data.

## Setup — Phase 1

1. Create the S3 bucket and Snowflake objects in `aws/snowflake_setup.sql`.
   Use an XS warehouse with auto-suspend so trial credits last.
2. Copy `dbt_project/profiles.yml.example` to `~/.dbt/profiles.yml`
   (never into this repo) and fill in your Snowflake values.
3. Install dbt for Snowflake, then from `dbt_project/`:

```bash
   dbt deps
   dbt build
   dbt docs generate && dbt docs serve
```

## Setup — Phase 2

```bash
cd app
pip install -r requirements.txt
cp ../.env.example ../.env   # fill in keys, never commit .env
streamlit run app.py
```

LLM key: free Groq key at console.groq.com — set `LLM_API_KEY`,
`LLM_BASE_URL=https://api.groq.com/openai/v1` and
`LLM_MODEL=openai/gpt-oss-120b` in `.env`. No card needed.

## Tech

AWS S3 · Snowflake · dbt Core · SQL · Python · Streamlit · LLM text-to-SQL
· GitHub Actions · Power BI

## Resume bullets

- Built an end-to-end ELT pipeline on AWS S3, Snowflake and dbt Core,
  modelling e-commerce orders into a star-schema warehouse
- Modelled `dim_customers`, `dim_products` and `fact_orders` with dbt,
  adding data tests, SCD Type 2 snapshots and incremental loads for
  late-arriving orders
- Added a natural-language query layer (Streamlit + LLM text-to-SQL) with
  SELECT-only, allow-listed-table guardrails and a read-only Snowflake user
- Set up GitHub Actions CI for `dbt build` and docs on every pull request

## Interview story (60 seconds)

"I first built this in Fabric with PySpark and Delta Lake. Then I rebuilt the
same business problem in Snowflake + dbt to compare ELT approaches. Fabric
gave me a unified lakehouse; Snowflake + dbt gave me version-controlled,
testable SQL transformations. The LLM box sits on top of the same marts —
it writes SQL, a guardrail validates it, and a read-only user runs it."