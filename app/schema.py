"""The ONLY tables the LLM is allowed to query. This is the contract.

If a question needs anything else, the app should say so instead of guessing
a table or column. Keep this in sync with dbt_project/models/marts/marts.yml.
"""

ALLOWED_TABLES = {
    "MARTS.DIM_CUSTOMERS": [
        "customer_id", "customer_name", "email", "city", "country",
        "signup_date", "total_orders", "lifetime_revenue",
        "first_order_date", "last_order_date",
    ],
    "MARTS.DIM_PRODUCTS": [
        "product_id", "product_name", "category", "sub_category", "list_price",
    ],
    "MARTS.FACT_ORDERS": [
        "order_id", "customer_id", "product_id", "category",
        "order_date", "quantity", "revenue", "order_status",
    ],
}

SCHEMA_TEXT = "\n".join(
    f"- {table}({', '.join(columns)})" for table, columns in ALLOWED_TABLES.items()
)

EXAMPLES = """
Question: Top 5 customers by revenue
SQL: SELECT customer_name, lifetime_revenue FROM MARTS.DIM_CUSTOMERS ORDER BY lifetime_revenue DESC LIMIT 5

Question: Revenue by category last year
SQL: SELECT category, SUM(revenue) AS revenue FROM MARTS.FACT_ORDERS WHERE order_date >= DATEADD(year, -1, CURRENT_DATE()) GROUP BY category ORDER BY revenue DESC
"""
