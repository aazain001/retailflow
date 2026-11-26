-- Daily ingestion, option B — scheduled COPY (simpler to show in a portfolio).
-- Run this at 06:00 IST each day, AFTER the previous day's file has landed.
-- It loads ONLY one date folder, never the whole bucket, so a daily run
-- stays small even as history grows.
--
-- Replace <YYYY-MM-DD> with yesterday's date, e.g. 2026-11-04, or pass it
-- in from your scheduler. Do NOT run this twice for the same date without
-- checking COPY_HISTORY first — plain COPY does not track files the way
-- Snowpipe does, so use Snowpipe (snowpipe_setup.sql) if you need
-- exactly-once loading in production.
--
-- Folder layout this expects (see README, Daily ingestion):
--   s3://<your-bucket>/retailflow/raw/orders/date=<YYYY-MM-DD>/orders.csv

-- NOTE: the column list is required. The RAW tables have an extra
-- _loaded_at column (DEFAULT CURRENT_TIMESTAMP()) that the CSVs do not
-- have, so a plain positional COPY fails with "Number of columns in file
-- does not match that of the corresponding table". Listing the file's
-- columns explicitly lets _loaded_at fill itself in automatically.
-- (MATCH_BY_COLUMN_NAME + PARSE_HEADER was tried and kept erroring, so
-- the explicit column list is the reliable approach here.)
COPY INTO RETAILFLOW.RAW.RAW_ORDERS (order_id, customer_id, product_id, order_date, quantity, unit_price, order_status)
    FROM @RETAILFLOW.RAW.S3_LANDING/orders/date=<YYYY-MM-DD>/
    FILE_FORMAT = (TYPE = 'CSV' SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"')
    ON_ERROR = 'SKIP_FILE';

COPY INTO RETAILFLOW.RAW.RAW_CUSTOMERS (customer_id, customer_name, email, city, country, signup_date)
    FROM @RETAILFLOW.RAW.S3_LANDING/customers/date=<YYYY-MM-DD>/
    FILE_FORMAT = (TYPE = 'CSV' SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"')
    ON_ERROR = 'SKIP_FILE';

COPY INTO RETAILFLOW.RAW.RAW_PRODUCTS (product_id, product_name, category, sub_category, list_price)
    FROM @RETAILFLOW.RAW.S3_LANDING/products/date=<YYYY-MM-DD>/
    FILE_FORMAT = (TYPE = 'CSV' SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"')
    ON_ERROR = 'SKIP_FILE';

-- After a successful load, run dbt (see .github/workflows/dbt-schedule.yml).
-- dbt's incremental fact_orders then processes only order_date values
-- newer than the max already in the mart, so a late file is still picked
-- up on the next run — the watermark is the mart, not the calendar.