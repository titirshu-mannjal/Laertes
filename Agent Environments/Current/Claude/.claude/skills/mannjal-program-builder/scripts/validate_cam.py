#!/usr/bin/env python3
"""Validate obvious CAM source/mapping structure; semantic extraction needs fixtures."""

import argparse
import csv
import re
from pathlib import Path

from validator_utils import (
    Validator,
    add_format_arg,
    line_number,
    read_text,
    referenced_cells,
    scan_delimiters,
)


MAPPING_COLUMNS = {"target_path", "source_sheet", "source_cell"}


def validate_mapping(path: Path, action_text: str | None, validator: Validator):
    if not path.is_file():
        validator.error("MAPPING_NOT_FOUND", f"mapping file does not exist: {path}")
        return
    try:
        with path.open(newline="", encoding="utf-8") as handle:
            rows = list(csv.DictReader(handle))
    except (OSError, UnicodeDecodeError, csv.Error) as exc:
        validator.error("MAPPING_READ", f"cannot read mapping CSV: {exc}")
        return
    if not rows:
        validator.error("MAPPING_EMPTY", "CAM mapping registry has no rows")
        return
    fields = set(rows[0])
    missing = sorted(MAPPING_COLUMNS - fields)
    for name in missing:
        validator.error("MAPPING_COLUMN", f"mapping is missing column: {name}")
    seen_targets = set()
    seen_sources = set()
    for index, row in enumerate(rows, 2):
        target = (row.get("target_path") or "").strip()
        sheet = (row.get("source_sheet") or "").strip()
        cell = (row.get("source_cell") or "").strip()
        if not target or not sheet or not cell:
            validator.error("MAPPING_BLANK", f"mapping row {index} has blank target/source")
        source = f"{sheet}:{cell}"
        if target in seen_targets:
            validator.warning("MAPPING_DUPLICATE_TARGET", f"mapping target repeats: {target}", index)
        if source in seen_sources:
            validator.warning("MAPPING_DUPLICATE_SOURCE", f"mapping source repeats: {source}", index)
        seen_targets.add(target)
        seen_sources.add(source)
        if action_text and source not in action_text:
            validator.error("MAPPING_SOURCE_MISSING", f"mapping source is absent from CAM action: {source}", index)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", type=Path, help="CAM action source")
    parser.add_argument("--mapping", type=Path, help="optional CAM mapping registry CSV")
    parser.add_argument("--template-root", type=Path, help="optional directory containing extraction templates")
    add_format_arg(parser)
    args = parser.parse_args()
    validator = Validator(args.path)
    text = read_text(args.path, validator)
    if text is None:
        validator.emit(args.format)

    ok, message, position = scan_delimiters(text)
    if not ok:
        validator.error("MALFORMED_DELIMITERS", message, line_number(text, position or 0))
    if text.count("<%") != text.count("%>"):
        validator.error("MALFORMED_EEX", "EEx opening and closing delimiter counts differ")

    if not re.search(r"extract_file|gpt_extract_file|template\s*=", text):
        validator.error("EXTRACTION_SOURCE_MISSING", "no extraction file or template assignment is visible")

    cells = referenced_cells(text)
    if not cells:
        validator.warning("CELL_SOURCE_NOT_VISIBLE", "no recognizable workbook cell reference is visible")
    if "@cell" in text and "<%=" not in text:
        validator.warning("CELL_OUTSIDE_EEX", "cell helper appears outside visible EEx interpolation")
    if "Enum.filter" not in text and "empty" not in text.lower():
        validator.warning("EMPTY_POLICY_NOT_VISIBLE", "empty-row/value handling is not visible")
    if "@cell" in text and re.search(r'"<%=\s*@cell', text) and "json" not in text.lower():
        validator.warning("RAW_CELL_JSON_ESCAPE", "raw cell interpolation may require JSON escaping; runtime test required")

    if args.mapping:
        validate_mapping(args.mapping, text, validator)

    if args.template_root:
        if not args.template_root.is_dir():
            validator.error("TEMPLATE_ROOT_NOT_FOUND", f"template root does not exist: {args.template_root}")
        else:
            names = re.findall(r'(?:extract_file|gpt_extract_file)\s*[:=]\s*["\']([^"\']+)["\']', text)
            for name in names:
                if not (args.template_root / Path(name).name).is_file():
                    validator.error("TEMPLATE_MISSING", f"referenced template is absent: {name}")

    validator.emit(args.format, cell_sources=cells)


if __name__ == "__main__":
    main()
