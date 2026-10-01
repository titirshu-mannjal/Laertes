#!/usr/bin/env python3
"""Validate obvious UDC structure; do not claim Dash semantic correctness."""

import argparse
import re
from pathlib import Path

from validator_utils import Validator, add_format_arg, line_number, read_text, scan_delimiters


SECTIONS = ("uds", "udf", "udl", "stages")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", type=Path)
    add_format_arg(parser)
    args = parser.parse_args()
    validator = Validator(args.path)
    text = read_text(args.path, validator)
    if text is None:
        validator.emit(args.format)

    ok, message, position = scan_delimiters(text)
    if not ok:
        validator.error("MALFORMED_DELIMITERS", message, line_number(text, position or 0))

    assignments = {}
    for name in SECTIONS:
        matches = list(re.finditer(rf"(?m)^\s*{name}\s*=", text))
        assignments[name] = matches
        if not matches:
            validator.error("MISSING_SECTION", f"missing top-level assignment: {name}")
        elif len(matches) > 1:
            lines = [line_number(text, match.start()) for match in matches]
            if name == "udf":
                validator.warning(
                    "UDF_REASSIGNMENT",
                    f"multiple udf assignments are present; verify the final accumulated map and section keys (lines {lines})",
                )
            else:
                validator.error(
                    "DUPLICATE_SECTION",
                    f"multiple top-level assignments for {name}: lines {lines}",
                )

    udf_match = assignments["udf"][0] if assignments["udf"] else None
    if udf_match:
        udf_region = text[udf_match.start():]
        if not re.search(r'(?:"name"|:name)\s*=>?', udf_region):
            validator.warning("UDF_DESCRIPTOR_NOT_VISIBLE", "udf has no visible name descriptor")
        if re.search(r'type["\']?\s*=>\s*["\']options["\']', udf_region) and not re.search(
            r'options["\']?\s*=>', udf_region
        ):
            validator.warning("OPTIONS_NOT_VISIBLE", "options UDF type has no visible options collection")
        if re.search(r'many["\']?\s*=>\s*(?:true|["\']true["\'])', udf_region) is None and "many" in udf_region:
            validator.warning("MANY_SETTING_UNVERIFIED", "many setting is present but not visibly true or string true")

    udl_match = assignments["udl"][0] if assignments["udl"] else None
    if udl_match:
        udl_region = text[udl_match.start():]
        if "default_layout" not in udl_region and not re.search(r"\[[^\]]+,[^\]]+,[^\]]+\]", udl_region):
            validator.warning("UDL_SHAPE_NOT_VISIBLE", "udl has no recognizable layout entry")

    stages_match = assignments["stages"][0] if assignments["stages"] else None
    if stages_match:
        stage_region = text[stages_match.start():]
        if '"todo"' in stage_region or '"done"' in stage_region:
            validator.warning(
                "LEGACY_STAGE_SHAPE",
                "legacy todo/done stage representation detected; confirm target ingestion path",
            )
        if "stage" not in stage_region.lower() and not re.search(r'\[\s*["\'][^"\']+["\']\s*,', stage_region):
            validator.warning("STAGES_NOT_VISIBLE", "no recognizable stage entries found")

    if "String.to_existing_atom" in text:
        validator.warning("DYNAMIC_ATOM", "UDL or field names depend on existing runtime atoms")
    if re.search(r"List\.first\(\s*nil\s*\)", text):
        validator.error("LIST_FIRST_NIL", "List.first is called with literal nil")
    if re.search(r"Map\.get\(\s*List\.first", text):
        validator.warning("MAP_AFTER_LIST_FIRST", "Map.get follows List.first; verify empty/cardinality behavior")

    validator.emit(args.format, sections=list(assignments))


if __name__ == "__main__":
    main()
