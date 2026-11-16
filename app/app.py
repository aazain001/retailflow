"""RetailFlow — Unified dashboard with the LLM box inside (Streamlit).

Layout (confirmed 2026-11-04):
  Top:    fixed KPIs + charts from the dbt marts — no LLM involved.
  Bottom: LLM box — plain English in, validated SQL + table + chart out.

Run:  streamlit run app/app.py
Needs: .env with SNOWFLAKE_* (read-only user) and LLM_API_KEY / LLM_MODEL.
See ../.env.example. Never commit .env.
"""

import os
import streamlit as st
import pandas as pd
import snowflake.connector
from dotenv import load_dotenv

from prompts import SYSTEM_PROMPT, build_user_prompt
from sql_guard import validate_sql

load_dotenv()

st.set_page_config(page_title="RetailFlow Dashboard", layout="wide")
st.title("RetailFlow Dashboard")
st.caption("Fixed KPIs and charts on top, ask-anything LLM box below — both read from the same dbt marts.")


def run_query(sql: str) -> pd.DataFrame:
    """All queries — fixed dashboard and LLM box — go through this one path,
    with the read-only Snowflake user. No query in this app ever writes."""
    conn = snowflake.connector.connect(
        account=os.environ["SNOWFLAKE_ACCOUNT"],
        user=os.environ["SNOWFLAKE_READONLY_USER"],
        password=os.environ["SNOWFLAKE_READONLY_PASSWORD"],
        warehouse=os.environ.get("SNOWFLAKE_WAREHOUSE", "RETAILFLOW_WH_XS"),
        database=os.environ.get("SNOWFLAKE_DATABASE", "RETAILFLOW"),
        schema="MARTS",
    )
    try:
        cursor = conn.cursor()
        cursor.execute(sql)
        rows = cursor.fetchall()
        columns = [col[0] for col in cursor.description]
        return pd.DataFrame(rows, columns=columns)
    finally:
        conn.close()


def generate_sql(question: str) -> str:
    """Swap the provider here without changing the rest of the app.
    Uses an OpenAI-compatible API (OpenAI, Groq, Azure OpenAI with a
    compatible endpoint). Set LLM_BASE_URL if your provider needs it.
    """
    from openai import OpenAI

    client = OpenAI(
        api_key=os.environ["LLM_API_KEY"],
        base_url=os.environ.get("LLM_BASE_URL") or None,
    )
    response = client.chat.completions.create(
        model=os.environ.get("LLM_MODEL", "gpt-4o-mini"),
        messages=[
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": build_user_prompt(question)},
        ],
        temperature=0,
    )
    return response.choices[0].message.content.strip()


def show_chart(df: pd.DataFrame) -> None:
    """Bar chart when the result looks chartable: label + one numeric column."""
    if len(df.columns) >= 2 and len(df) > 0 and pd.api.types.is_numeric_dtype(df.iloc[:, 1]):
        st.bar_chart(df.set_index(df.columns[0]).iloc[:, 0])


# ---------------------------------------------------------------- dashboard
try:
    kpis = run_query(
        """
        SELECT
            SUM(revenue) AS total_revenue,
            COUNT(DISTINCT order_id) AS total_orders,
            COUNT(DISTINCT customer_id) AS customers
        FROM MARTS.FACT_ORDERS
        """
    ).iloc[0]

    col1, col2, col3 = st.columns(3)
    col1.metric("Total revenue", f"{kpis['TOTAL_REVENUE']:,.2f}")
    col2.metric("Total orders", f"{int(kpis['TOTAL_ORDERS']):,}")
    col3.metric("Customers", f"{int(kpis['CUSTOMERS']):,}")

    chart_col1, chart_col2 = st.columns(2)
    with chart_col1:
        st.subheader("Revenue by category")
        by_category = run_query(
            """
            SELECT category, SUM(revenue) AS revenue
            FROM MARTS.FACT_ORDERS
            GROUP BY category
            ORDER BY revenue DESC
            """
        )
        st.bar_chart(by_category.set_index("CATEGORY"))

    with chart_col2:
        st.subheader("Revenue by month")
        by_month = run_query(
            """
            SELECT DATE_TRUNC('month', order_date) AS month, SUM(revenue) AS revenue
            FROM MARTS.FACT_ORDERS
            GROUP BY month
            ORDER BY month
            """
        )
        st.line_chart(by_month.set_index("MONTH"))

    st.subheader("Top 10 customers by lifetime revenue")
    top_customers = run_query(
        """
        SELECT customer_name, lifetime_revenue
        FROM MARTS.DIM_CUSTOMERS
        ORDER BY lifetime_revenue DESC
        LIMIT 10
        """
    )
    st.dataframe(top_customers, use_container_width=True)

except Exception as exc:
    st.warning(
        "Dashboard charts need a live Snowflake connection (see .env.example). "
        f"Reason: {exc}"
    )

# ------------------------------------------------------------------ LLM box
st.divider()
st.subheader("Ask your data")
st.caption(
    "The LLM only writes SQL. sql_guard.py checks it — SELECT only, "
    "allow-listed mart tables only, LIMIT enforced — before it runs, read-only."
)

question = st.text_input(
    "Ask a question",
    placeholder="e.g. Top 5 customers by revenue last quarter?",
)

if st.button("Ask") and question:
    try:
        with st.spinner("Generating SQL…"):
            raw_sql = generate_sql(question)
        sql = validate_sql(raw_sql)
        st.code(sql, language="sql")

        with st.spinner("Running on Snowflake (read-only)…"):
            df = run_query(sql)

        st.dataframe(df, use_container_width=True)
        show_chart(df)
        st.success(f"{len(df)} rows returned.")
    except Exception as exc:  # Plain reason, never a stack trace / secret
        st.error(str(exc))
