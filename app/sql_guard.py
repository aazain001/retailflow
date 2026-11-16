"""Guardrails run BEFORE any SQL touches Snowflake.

The LLM is untrusted input, even when it looks correct. This module is the
interview answer to 'how do you stop hallucinated / unsafe SQL?'
"""

import re
from schema import ALLOWED_TABLES

FORBIDDEN = [
    "insert", "update", "delete", "drop", "create", "alter",
    "grant", "revoke", "truncate", "merge", "call", "execute",
]

def validate_sql(sql: str) -> str:
    """Return a cleaned, safe SELECT, or raise ValueError with a plain reason."""
    cleaned = sql.strip().strip("`").strip()

    # Strip markdown fences if the model added them anyway
    cleaned = re.sub(r"^```sql\s*|^```\s*|```$", "", cleaned, flags=re.IGNORECASE).strip()

    if not cleaned:
        raise ValueError("Empty SQL returned.")
    if cleaned.upper() == "CANNOT_ANSWER":
        raise ValueError("That question can't be answered from the marts in this project.")
    if ";" in cleaned.rstrip(";") or cleaned.count(";") > 1:
        raise ValueError("Only one statement is allowed.")
    if not re.match(r"(?i)^select\b", cleaned):
        raise ValueError("Only SELECT queries are allowed.")

    lowered = cleaned.lower()
    for word in FORBIDDEN:
        if re.search(rf"\b{word}\b", lowered):
            raise ValueError(f"Forbidden keyword blocked: {word.upper()}")

    # Every table referenced must be in the allow-list
    tables = re.findall(r"(?i)(?:from|join)\s+([a-z0-9_\.]+)", cleaned)
    for table in tables:
        if table.upper() not in ALLOWED_TABLES:
            raise ValueError(f"Table not allowed: {table}")

    # Enforce a row limit so a bad query can't scan / return everything
    if not re.search(r"(?i)\blimit\b", cleaned):
        cleaned = cleaned.rstrip(";") + " LIMIT 100"

    return cleaned
