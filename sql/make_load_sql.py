"""Reads the headers of the Synthea CSVs and writes p2_load.sql.

Usage:  python make_load_sql.py "C:/p2/output/csv"
Then:   psql -U postgres -d health_plan -f p2_load.sql

Headers differ between Synthea versions, so tables are built from YOUR files.
No extra packages needed.
"""
import csv
import re
import sys
from pathlib import Path

FILES = ["patients", "payers", "payer_transitions",
         "encounters", "medications", "conditions"]
NUMERIC = {"healthcare_expenses", "healthcare_coverage", "income", "lat", "lon",
           "amount_covered", "amount_uncovered", "revenue", "qols_avg",
           "member_months", "unique_customers", "base_encounter_cost",
           "total_claim_cost", "payer_coverage", "base_cost", "dispenses",
           "totalcost"}


def clean(name):
    return re.sub(r"[^a-z0-9]+", "_", name.strip().lower()).strip("_")


def col_type(col, sample):
    if col in NUMERIC or col.startswith(("covered_", "uncovered_")):
        return "numeric"
    if col in {"birthdate", "deathdate"}:
        return "date"
    if col in {"start", "stop", "start_date", "end_date", "start_year", "end_year"}:
        # plain timestamp (not timestamptz): keeps the UTC date, no IST shift
        return "integer" if re.fullmatch(r"\d{4}", sample) else "timestamp"
    return "text"


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    folder = Path(sys.argv[1]).resolve()
    missing = [f for f in FILES if not (folder / f"{f}.csv").exists()]
    if missing:
        sys.exit(f"Not found in {folder}: {', '.join(missing)}")

    out = ["\\set ON_ERROR_STOP on", "SET client_encoding = 'UTF8';"]
    for f in FILES:
        path = folder / f"{f}.csv"
        with open(path, encoding="utf-8-sig", newline="") as fh:
            rows = csv.reader(fh)
            cols = [clean(c) for c in next(rows)]
            first = next(rows, [""] * len(cols))
        defs = ",\n".join(f'  "{c}" {col_type(c, s)}' for c, s in zip(cols, first))
        sql_path = path.as_posix().replace("'", "''")
        out += [f"\nDROP TABLE IF EXISTS {f} CASCADE;",
                f"CREATE TABLE {f} (\n{defs}\n);",
                f"\\copy {f} FROM '{sql_path}' WITH (FORMAT csv, HEADER true)"]
    out += ["",
            "ALTER TABLE patients ADD PRIMARY KEY (id);",
            "ALTER TABLE payers ADD PRIMARY KEY (id);",
            "ALTER TABLE encounters ADD PRIMARY KEY (id);",
            "CREATE INDEX ON payer_transitions (patient);",
            "CREATE INDEX ON encounters (patient, start);",
            "CREATE INDEX ON medications (patient, start);",
            "CREATE INDEX ON conditions (patient);",
            "ANALYZE;", "",
            "\\echo '--- Row counts ---'",
            "\nUNION ALL ".join(f"SELECT '{f}' AS table_name, COUNT(*) AS n FROM {f}"
                                for f in FILES) + ";"]
    Path("p2_load.sql").write_text("\n".join(out) + "\n", encoding="utf-8")
    print("Wrote p2_load.sql")


if __name__ == "__main__":
    main()
