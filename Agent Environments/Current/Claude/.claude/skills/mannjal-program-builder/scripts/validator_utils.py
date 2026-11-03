"""Shared deterministic reporting and lightweight source checks.

These helpers deliberately do not parse or execute Elixir. They support
structural checks only; Dash/runtime tests are required for semantic claims.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path


class Validator:
    def __init__(self, target: Path):
        self.target = str(target)
        self.errors: list[dict] = []
        self.warnings: list[dict] = []

    def issue(self, bucket: list[dict], code: str, message: str, line: int | None = None):
        item = {"code": code, "message": message}
        if line is not None:
            item["line"] = line
        bucket.append(item)

    def error(self, code: str, message: str, line: int | None = None):
        self.issue(self.errors, code, message, line)

    def warning(self, code: str, message: str, line: int | None = None):
        self.issue(self.warnings, code, message, line)

    def result(self, **extra):
        status = "FAIL" if self.errors else "WARNING" if self.warnings else "PASS"
        result = {
            "target": self.target,
            "status": status,
            "errors": self.errors,
            "warnings": self.warnings,
        }
        result.update(extra)
        return result

    def emit(self, fmt: str = "both", **extra):
        payload = self.result(**extra)
        if fmt in {"text", "both"}:
            stream = sys.stderr if fmt == "both" else sys.stdout
            print(f"{payload['status']}: {payload['target']}", file=stream)
            for item in self.errors:
                suffix = f" (line {item['line']})" if "line" in item else ""
                print(f"ERROR {item['code']}{suffix}: {item['message']}", file=stream)
            for item in self.warnings:
                suffix = f" (line {item['line']})" if "line" in item else ""
                print(f"WARNING {item['code']}{suffix}: {item['message']}", file=stream)
        if fmt in {"json", "both"}:
            print(json.dumps(payload, indent=2, sort_keys=True))
        raise SystemExit(1 if self.errors else 0)


def add_format_arg(parser: argparse.ArgumentParser):
    parser.add_argument(
        "--format",
        choices=("both", "json", "text"),
        default="both",
        help="both emits human text on stderr and JSON on stdout",
    )


def read_text(path: Path, validator: Validator) -> str | None:
    if not path.is_file():
        validator.error("INPUT_NOT_FOUND", f"file does not exist: {path}")
        return None
    try:
        return path.read_text(encoding="utf-8")
    except UnicodeDecodeError as exc:
        validator.error("INPUT_ENCODING", f"input is not UTF-8: {exc}")
    except OSError as exc:
        validator.error("INPUT_READ", f"cannot read input: {exc}")
    return None


def line_number(text: str, position: int) -> int:
    return text.count("\n", 0, position) + 1


def scan_delimiters(text: str) -> tuple[bool, str, int | None]:
    """Check obvious (), [], {}, and quoted-string balance.

    This is intentionally not an Elixir parser. A failure here is definite
    only for an unclosed/mismatched delimiter visible to this scanner.
    """

    pairs = {")": "(", "]": "[", "}": "{"}
    stack: list[tuple[str, int]] = []
    quote: str | None = None
    triple = False
    escaped = False
    i = 0
    while i < len(text):
        ch = text[i]
        if quote:
            marker = quote * 3 if triple else quote
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif text.startswith(marker, i):
                i += len(marker)
                quote = None
                triple = False
                continue
            i += 1
            continue

        if ch == "#":
            newline = text.find("\n", i)
            i = len(text) if newline == -1 else newline + 1
            continue
        if text.startswith('"""', i) or text.startswith("'''", i):
            quote = text[i]
            triple = True
            i += 3
            continue
        if ch in {'"', "'"}:
            quote = ch
            triple = False
            i += 1
            continue
        if ch in "([{":
            stack.append((ch, i))
        elif ch in ")]}":
            if not stack or stack[-1][0] != pairs[ch]:
                return False, f"mismatched delimiter {ch}", i
            stack.pop()
        i += 1

    if quote:
        return False, "unclosed quoted string", len(text)
    if stack:
        return False, f"unclosed delimiter {stack[-1][0]}", stack[-1][1]
    return True, "", None


def quoted_strings(text: str) -> list[str]:
    return re.findall(r'"([^"\\]*(?:\\.[^"\\]*)*)"', text)


def referenced_cells(text: str) -> list[str]:
    refs = re.findall(
        r"@cell(?:_date)?\.\(\s*[\"']([^\"']+)[\"']\s*\)", text
    )
    refs += re.findall(r"\b[A-Za-z0-9 _-]+:[A-Z]{1,3}[0-9]+\b", text)
    return sorted(set(refs))


def nonempty(value: str | None) -> bool:
    return bool((value or "").strip())


def has_explicit_na(value: str | None) -> bool:
    return (value or "").strip().upper() in {"N/A", "NA", "NONE", "NOT APPLICABLE"}


def run_json_command(command: list[str]) -> tuple[int, dict | None, str]:
    import subprocess

    completed = subprocess.run(command, capture_output=True, text=True)
    output = completed.stdout.strip()
    try:
        payload = json.loads(output) if output else None
    except json.JSONDecodeError:
        payload = None
    return completed.returncode, payload, completed.stderr.strip()
