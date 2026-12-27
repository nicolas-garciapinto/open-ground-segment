"""scripts/validate_history.sql runs without errors.

Only that: its expected results describe the real history of the fleet, and a person reads them.
"""

import os
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parents[1]
WAREHOUSE = Path(os.environ.get("OGS_DATA_DIR") or ROOT / "data") / "warehouse.duckdb"


def test_every_query_runs() -> None:
    script = (ROOT / "scripts" / "validate_history.sql").read_text(encoding="utf-8")
    with duckdb.connect(str(WAREHOUSE), read_only=True) as connection:
        statements = connection.extract_statements(script)
        assert statements
        for statement in statements:
            connection.execute(statement).fetchall()
