#!/usr/bin/env python3
"""Validate obvious BRE/action structure; policy and runtime semantics need tests."""

import argparse
import re
from pathlib import Path

from validator_utils import Validator, add_format_arg, line_number, read_text, scan_delimiters


def udf_labels(text: str) -> set[str]:
    return set(re.findall(r'(?:"name"|:name)\s*=>\s*["\']([^"\']+)["\']', text))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", type=Path)
    parser.add_argument("--udc", type=Path, help="optional UDC source for input-reference warnings")
    add_format_arg(parser)
    args = parser.parse_args()
    validator = Validator(args.path)
    text = read_text(args.path, validator)
    if text is None:
        validator.emit(args.format)

    ok, message, position = scan_delimiters(text)
    if not ok:
        validator.error("MALFORMED_DELIMITERS", message, line_number(text, position or 0))
    if "info.application" not in text and not re.search(r"\binfo\b", text):
        validator.error("ACTION_CONTEXT_MISSING", "no action context reference is visible")
    if not re.search(r"summary|check\s*\(|Enum\.", text):
        validator.warning("BRE_OUTPUT_NOT_VISIBLE", "no summary, check, or iteration structure is visible")
    if "Enum." in text and "|| []" not in text:
        validator.warning("LIST_FALLBACK_NOT_VISIBLE", "enumeration exists without a visible empty-list fallback")
    if "List.first(" in text and "|| []" not in text:
        validator.warning("LIST_FIRST_GUARD_NOT_VISIBLE", "List.first exists without a visible list fallback")
    if "Date." in text and "nil" not in text:
        validator.warning("DATE_NIL_GUARD_NOT_VISIBLE", "date logic exists without a visible nil branch")
    if "Money" in text and "amount" not in text:
        validator.warning("MONEY_AMOUNT_NOT_VISIBLE", "Money reference lacks visible amount handling")
    if re.search(r"\band\b|\bor\b", text) and "&&" in text:
        validator.warning("BOOLEAN_OPERATOR_MIX", "strict and/or operators are mixed with short-circuit operators; type-test inputs")
    if re.search(r"Map\.get\(\s*List\.first", text):
        validator.warning("MAP_LIST_SHAPE", "Map.get follows List.first; verify empty/cardinality behavior")

    if args.udc:
        udc_validator = Validator(args.udc)
        udc_text = read_text(args.udc, udc_validator)
        if udc_text is None:
            validator.error("UDC_INPUT_NOT_FOUND", f"cannot read UDC input source: {args.udc}")
        else:
            labels = udf_labels(udc_text)
            bre_labels = set(re.findall(r'Map\.get\([^)]*,\s*["\']([^"\']+)["\']', text))
            for label in sorted(bre_labels - labels):
                validator.warning("BRE_INPUT_NOT_IN_UDC", f"BRE string key is not visible as a UDF name in UDC: {label}")

    validator.emit(args.format)


if __name__ == "__main__":
    main()
