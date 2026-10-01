#!/usr/bin/env python3
"""Validate obvious RBAC structure; authorization still requires Dash tests."""

import argparse
import re
from pathlib import Path

from validator_utils import Validator, add_format_arg, line_number, read_text, scan_delimiters


def files_for(path: Path) -> list[Path]:
    if not path.is_dir():
        return [path]
    generated = sorted(path.glob("rbac_*.exs"))
    return generated or sorted(path.glob("*.exs"))


def stage_keys(text: str) -> list[str]:
    permissions = re.search(r"permissions\s*=", text)
    region = text[permissions.start():] if permissions else text
    keys = []
    indent_level = None
    for line in region.splitlines():
        match = re.match(r"^(\s*)[\"']([^\"']+)[\"']\s*=>", line)
        if not match:
            continue
        indent = len(match.group(1))
        if indent_level is None:
            indent_level = indent
        if indent == indent_level:
            keys.append(match.group(2))
    return keys


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", type=Path)
    count_group = parser.add_mutually_exclusive_group()
    count_group.add_argument("--exact-three", action="store_true")
    count_group.add_argument("--expected-count", type=int)
    add_format_arg(parser)
    args = parser.parse_args()
    files = files_for(args.path)
    validator = Validator(args.path)
    if not files or any(not path.is_file() for path in files):
        validator.error("RBAC_INPUT_NOT_FOUND", "no RBAC source files found")
        validator.emit(args.format, files=[])

    expected_count = 3 if args.exact_three else args.expected_count
    if expected_count is not None and expected_count < 1:
        validator.error("RBAC_COUNT_ARGUMENT", "expected role count must be at least 1")
    elif expected_count is not None and len(files) != expected_count:
        validator.error(
            "RBAC_COUNT",
            f"expected exactly {expected_count} RBAC files, found {len(files)}",
        )

    role_names = {}
    stage_key_counts = {}
    for path in files:
        text = read_text(path, validator)
        if text is None:
            continue
        ok, message, position = scan_delimiters(text)
        if not ok:
            validator.error("MALFORMED_DELIMITERS", f"{path}: {message}", line_number(text, position or 0))
        if "permissions" not in text:
            validator.error("MISSING_PERMISSIONS", f"{path}: no permissions map is visible")
        if '"actions"' not in text and "actions:" not in text:
            validator.warning("ACTIONS_NOT_VISIBLE", f"{path}: no action permissions are visible")
        if "application" not in text:
            validator.warning("APPLICATION_SCOPE_NOT_VISIBLE", f"{path}: no application scope is visible")
        if '"read"' not in text and '"write"' not in text and ":read" not in text and ":write" not in text:
            validator.warning("READ_WRITE_NOT_VISIBLE", f"{path}: no read/write permission entries are visible")

        for match in re.finditer(r'(?m)^\s*(?:role_name|name)\s*[:=]\s*["\']([^"\']+)["\']', text):
            role_names.setdefault(match.group(1), []).append(path.name)

        keys = stage_keys(text)
        if len(keys) != len(set(keys)):
            validator.error("DUPLICATE_STAGE_KEY", f"{path}: duplicate same-level stage key")
        for key in keys:
            stage_key_counts.setdefault(key, []).append(path.name)
        if "permissions" in text and not keys:
            validator.warning("STAGE_KEYS_NOT_VISIBLE", f"{path}: no literal stage keys are visible")

    for name, owners in role_names.items():
        if len(owners) > 1:
            validator.error("DUPLICATE_ROLE_NAME", f"role name {name!r} appears in {owners}")
    for stage, owners in stage_key_counts.items():
        if len(owners) > len(files):
            validator.error("DUPLICATE_STAGE_KEY", f"stage key {stage!r} appears too many times")

    validator.emit(args.format, files=[str(path) for path in files])


if __name__ == "__main__":
    main()
