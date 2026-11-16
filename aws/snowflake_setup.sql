-- Run this once in Snowflake (ACCOUNTADMIN or a role with CREATE privileges).
-- Replace <your-bucket> and <your-storage-integration> with your AWS setup.
-- Cost control: XS warehouse, auto-suspend after 60 seconds.

CREATE DATABASE IF NOT EXISTS RETAILFLOW;
CREATE SCHEMA IF NOT EXISTS RETAILFLOW.RAW;
CREATE SCHEMA IF NOT EXISTS RETAILFLOW.STAGING;
CREATE SCHEMA IF NOT EXISTS RETAILFLOW.MARTS;
CREATE SCHEMA IF NOT EXISTS RETAILFLOW.SNAPSHOTS;

CREATE WAREHOUSE IF NOT EXISTS RETAILFLOW_WH_XS
    WITH WAREHOUSE_SIZE = 'XSMALL'
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = TRUE;

-- External stage pointing at the S3 landing zone (see README).
-- Create a storage integration in AWS first; do not hard-code keys here.
CREATE STAGE IF NOT EXISTS RETAILFLOW.RAW.S3_LANDING
    URL = 's3://<your-bucket>/retailflow/raw/'
    STORAGE_INTEGRATION = <your-storage-integration>
    FILE_FORMAT = (TYPE = 'CSV' SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"');

-- Raw tables: land exactly as the file looks, dbt does the cleaning.
CREATE TABLE IF NOT EXISTS RETAILFLOW.RAW.RAW_ORDERS (
    order_id VARCHAR, customer_id VARCHAR, product_id VARCHAR,
    order_date VARCHAR, quantity VARCHAR, unit_price VARCHAR,
    order_status VARCHAR, _loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);
CREATE TABLE IF NOT EXISTS RETAILFLOW.RAW.RAW_CUSTOMERS (
    customer_id VARCHAR, customer_name VARCHAR, email VARCHAR,
    city VARCHAR, country VARCHAR, signup_date VARCHAR,
    _loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);
CREATE TABLE IF NOT EXISTS RETAILFLOW.RAW.RAW_PRODUCTS (
    product_id VARCHAR, product_name VARCHAR, category VARCHAR,
    sub_category VARCHAR, list_price VARCHAR,
    _loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

-- Example load (repeat per file / automate with Snowpipe later):
-- COPY INTO RETAILFLOW.RAW.RAW_ORDERS
--   FROM @RETAILFLOW.RAW.S3_LANDING/orders/
--   FILE_FORMAT = (TYPE = 'CSV' SKIP_HEADER = 1);

-- Read-only user for the Phase 2 LLM box. It can read MARTS, nothing else.
CREATE ROLE IF NOT EXISTS RETAILFLOW_READONLY;
GRANT USAGE ON WAREHOUSE RETAILFLOW_WH_XS TO ROLE RETAILFLOW_READONLY;
GRANT USAGE ON DATABASE RETAILFLOW TO ROLE RETAILFLOW_READONLY;
GRANT USAGE ON SCHEMA RETAILFLOW.MARTS TO ROLE RETAILFLOW_READONLY;
GRANT SELECT ON ALL TABLES IN SCHEMA RETAILFLOW.MARTS TO ROLE RETAILFLOW_READONLY;
-- Create the user in the Snowflake console and grant it this role.
