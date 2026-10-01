#!/usr/bin/env python3
"""Validate the mandatory requirement traceability CSV."""

import argparse
import csv
import re
from pathlib import Path

from validator_utils import Validator, add_format_arg, read_text


REQUIRED = {
    "requirement_id",
    "policy_source",
    "business_meaning",
    "dash_field_source",
    "udc_implementation",
    "stage",
    "task",
    "rbac_relevance",
    "template_destination",
    "cam_source_path",
    "bre_usage",
    "data_type",
    "transformation",
    "validation",
    "test_case",
    "status",
    "implementation_basis",
    "implementation_evidence",
}
ALLOWED_STATUS = {
    "PASS",
    "FAIL",
    "WARNING",
    "BLOCKED",
    "UNCERTAIN",
    "PROGRAM SPECIFIC",
    "PROVISIONAL",
}
ALLOWED_BASIS = {
    "BUSINESS REQUIREMENT",
    "VERIFIED TECHNICAL REQUIREMENT",
    "BOTH",
}
REQ_ID = re.compile(r"^REQ-[0-9]{3,}$")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", type=Path)
    add_format_arg(parser)
    args = parser.parse_args()
    validator = Validator(args.path)
    if not args.path.is_file():
        validator.error("INPUT_NOT_FOUND", f"file does not exist: {args.path}")
        validator.emit(args.format)

    try:
        with args.path.open(newline="", encoding="utf-8") as handle:
            reader = csv.DictReader(handle)
            fields = set(reader.fieldnames or [])
            rows = list(reader)
    except (OSError, UnicodeDecodeError, csv.Error) as exc:
        validator.error("CSV_READ", f"cannot read traceability CSV: {exc}")
        validator.emit(args.format)

    for name in sorted(REQUIRED - fields):
        validator.error("MISSING_COLUMN", f"missing required column: {name}")
    if None in fields:
        validator.error("EXTRA_CSV_FIELDS", "one or more rows contain more fields than the header")
    if not rows:
        validator.error("EMPTY_MATRIX", "traceability matrix has no rows")

    seen_ids = set()
    for index, row in enumerate(rows, 2):
        for name in REQUIRED:
            if name in fields and not (row.get(name) or "").strip():
                validator.error("BLANK_REQUIRED_FIELD", f"blank required field: {name}", index)
        requirement_id = (row.get("requirement_id") or "").strip()
        if requirement_id and not REQ_ID.fullmatch(requirement_id):
            validator.error("INVALID_REQUIREMENT_ID", f"invalid requirement_id: {requirement_id}", index)
        if requirement_id in seen_ids:
            validator.error("DUPLICATE_REQUIREMENT_ID", f"duplicate requirement_id: {requirement_id}", index)
        if requirement_id:
            seen_ids.add(requirement_id)

        status = (row.get("status") or "").strip()
        if status and status not in ALLOWED_STATUS:
            validator.error("INVALID_STATUS", f"unrecognized status: {status}", index)
        basis = (row.get("implementation_basis") or "").strip()
        if basis and basis not in ALLOWED_BASIS:
            validator.error("INVALID_IMPLEMENTATION_BASIS", f"unrecognized implementation_basis: {basis}", index)
        evidence = (row.get("implementation_evidence") or "").strip()
        if basis in ALLOWED_BASIS and evidence.upper() in {"", "N/A", "NA", "NONE"}:
            validator.error("MISSING_IMPLEMENTATION_EVIDENCE", "implementation basis has no evidence", index)
        if status == "PASS" and basis in {"", "NONE"}:
            validator.error("PASS_WITHOUT_BASIS", "PASS requirement has no implementation basis", index)

    validator.emit(args.format, rows=len(rows), requirement_ids=sorted(seen_ids))


if __name__ == "__main__":
    main()
