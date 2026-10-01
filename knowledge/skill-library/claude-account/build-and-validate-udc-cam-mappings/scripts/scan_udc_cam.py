#!/usr/bin/env python3
"""Read-only diagnostic scanner for a UDC .exs file and CAM .xlsx template.

The report identifies evidence and review leads. It never declares production
correctness and never executes the UDC or embedded EEx code.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

NS = {"m": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}
REL_NS = {"r": "http://schemas.openxmlformats.org/package/2006/relationships"}
DOC_REL = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"


def text_content(node: ET.Element | None) -> str:
    if node is None:
        return ""
    return "".join(part.text or "" for part in node.iter() if part.tag.endswith("}t"))


def load_xlsx_cells(path: Path) -> tuple[list[dict[str, str]], list[str]]:
    cells: list[dict[str, str]] = []
    sheet_names: list[str] = []
    with zipfile.ZipFile(path) as archive:
        names = set(archive.namelist())
        shared: list[str] = []
        if "xl/sharedStrings.xml" in names:
            root = ET.fromstring(archive.read("xl/sharedStrings.xml"))
            shared = [text_content(item) for item in root.findall("m:si", NS)]

        workbook = ET.fromstring(archive.read("xl/workbook.xml"))
        rels = ET.fromstring(archive.read("xl/_rels/workbook.xml.rels"))
        targets = {
            rel.attrib["Id"]: rel.attrib["Target"]
            for rel in rels.findall("r:Relationship", REL_NS)
        }

        for sheet in workbook.findall("m:sheets/m:sheet", NS):
            sheet_name = sheet.attrib["name"]
            sheet_names.append(sheet_name)
            target = targets[sheet.attrib[DOC_REL]].lstrip("/")
            sheet_path = target if target.startswith("xl/") else f"xl/{target}"
            root = ET.fromstring(archive.read(sheet_path))
            for cell in root.findall(".//m:c", NS):
                address = cell.attrib.get("r", "")
                kind = cell.attrib.get("t", "")
                formula_node = cell.find("m:f", NS)
                value_node = cell.find("m:v", NS)
                value = value_node.text if value_node is not None and value_node.text else ""
                if kind == "s" and value.isdigit():
                    index = int(value)
                    value = shared[index] if index < len(shared) else ""
                elif kind == "inlineStr":
                    value = text_content(cell.find("m:is", NS))
                cells.append(
                    {
                        "sheet": sheet_name,
                        "cell": address,
                        "value": value,
                        "formula": formula_node.text if formula_node is not None and formula_node.text else "",
                        "type": kind,
                    }
                )
    return cells, sheet_names


def safe_elixir_parse(path: Path) -> dict[str, object]:
    executable = shutil.which("elixir")
    if not executable:
        return {"status": "not_tested", "reason": "Elixir executable is unavailable"}
    expression = (
        'case Code.string_to_quoted(File.read!(hd(System.argv()))) do '
        '{:ok, _} -> IO.puts("ok"); '
        '{:error, {line, error, token}} -> '
        'IO.puts("error|#{line}|#{inspect(error)}|#{inspect(token)}") end'
    )
    result = subprocess.run(
        [executable, "-e", expression, str(path)],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    output = result.stdout.strip()
    if result.returncode == 0 and output == "ok":
        return {"status": "parsed", "note": "Parsed without executing the UDC"}
    return {
        "status": "parse_error",
        "exit_code": result.returncode,
        "stdout": output,
        "stderr": result.stderr.strip(),
    }


def scan(udc_path: Path, cam_path: Path) -> dict[str, object]:
    udc_text = udc_path.read_text(encoding="utf-8")
    cells, sheets = load_xlsx_cells(cam_path)
    mappings = [cell for cell in cells if "<%" in cell["value"]]
    formulas = [cell for cell in cells if cell["formula"]]
    cached_errors = [cell for cell in cells if cell["type"] == "e"]
    flags: list[dict[str, str]] = []
    udf_labels: set[str] = set()

    for item in mappings:
        value = item["value"]
        location = f'{item["sheet"]}!{item["cell"]}'
        if value.count("<%") != value.count("%>"):
            flags.append({"location": location, "flag": "unbalanced_eex_delimiters"})
        for label in re.findall(r'\|>\s*get\("([^"\\]*(?:\\.[^"\\]*)*)"\)', value):
            udf_labels.add(label)

    missing_labels = sorted(label for label in udf_labels if f'"{label}"' not in udc_text)
    return {
        "report_status": "diagnostic_only",
        "warning": "Flags are review leads, not proof of a defect or production correctness.",
        "udc": {
            "path": str(udc_path),
            "lines": len(udc_text.splitlines()),
            "safe_parse": safe_elixir_parse(udc_path),
        },
        "cam": {
            "path": str(cam_path),
            "sheets": sheets,
            "mapping_cells": len(mappings),
            "formula_cells": len(formulas),
            "cached_error_cells": len(cached_errors),
        },
        "cross_file": {
            "quoted_get_labels_in_cam": sorted(udf_labels),
            "labels_not_found_verbatim_in_udc": missing_labels,
        },
        "review_flags": flags,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--udc", required=True, type=Path)
    parser.add_argument("--cam", required=True, type=Path)
    parser.add_argument("--json", type=Path, help="Optional report output path")
    args = parser.parse_args()

    for path in (args.udc, args.cam):
        if not path.is_file():
            parser.error(f"File not found: {path}")
    if args.cam.suffix.lower() != ".xlsx":
        parser.error("--cam must be an .xlsx file")

    report = scan(args.udc, args.cam)
    rendered = json.dumps(report, indent=2, ensure_ascii=False)
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(rendered + "\n", encoding="utf-8")
    print(rendered)
    return 0


if __name__ == "__main__":
    sys.exit(main())
