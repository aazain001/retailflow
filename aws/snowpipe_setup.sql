-- Daily ingestion, option A — Snowpipe (production-like, auto-ingest).
-- Run AFTER aws/snowflake_setup.sql, which creates the stage and RAW tables.
-- Snowpipe tracks which files it has already loaded, so a file is never
-- loaded twice, even if the pipe is paused and resumed.
--
-- Setup in AWS first (one time, in the Snowflake docs order):
--   1. Storage integration (already referenced by the S3_LANDING stage).
--   2. S3 event notification -> SQS queue that Snowflake owns.
--      Snowflake shows the queue ARN with: SHOW PIPES / DESCRIBE PIPE.
--   3. Grant the Snowflake IAM role permission to read that queue.
-- If you skip step 2, the pipe still works — load it manually with:
--   ALTER PIPE RETAILFLOW.RAW.PIPE_ORDERS REFRESH;
-- That manual refresh is the honest portfolio version: same pipe, no
-- SQS wiring needed to demo it.

CREATE PIPE IF NOT EXISTS RETAILFLOW.RAW.PIPE_ORDERS
    AUTO_INGEST = TRUE
AS
    COPY INTO RETAILFLOW.RAW.RAW_ORDERS
    FROM @RETAILFLOW.RAW.S3_LANDING/orders/
    FILE_FORMAT = (TYPE = 'CSV' SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"')
    ON_ERROR = 'SKIP_FILE';

-- Repeat the pattern for the other two sources if you need them piped too:
-- CREATE PIPE IF NOT EXISTS RETAILFLOW.RAW.PIPE_CUSTOMERS
--     AUTO_INGEST = TRUE
-- AS COPY INTO RETAILFLOW.RAW.RAW_CUSTOMERS
--    FROM @RETAILFLOW.RAW.S3_LANDING/customers/
--    FILE_FORMAT = (TYPE = 'CSV' SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"')
--    ON_ERROR = 'SKIP_FILE';

-- Check what a pipe has loaded (use this in an interview demo):
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.COPY_HISTORY(
--   TABLE_NAME => 'RETAILFLOW.RAW.RAW_ORDERS', START_TIME => DATEADD(day, -1, CURRENT_TIMESTAMP())));
