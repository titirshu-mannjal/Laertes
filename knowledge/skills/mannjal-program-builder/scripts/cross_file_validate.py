#!/usr/bin/env python3
"""Validate references between the generated program artifacts.

This script reports definite missing artifacts and failed structural
validators as errors. Heuristic name/path guesses are warnings only.
"""

import argparse
import re
import sys
from pathlib import Path

from validator_utils import (
    Validator,
    add_format_arg,
    read_text,
    run_json_command,
)


def stage_names(text: str) -> set[str]:
    region_match = re.search(r"(?m)^\s*stages\s*=", text)
    if not region_match:
        return set()
    region = text[region_match.start():]
    return set(re.findall(r'\[\s*["\']([^"\']+)["\']\s*,\s*(?:\[|\{)', region))


def rbac_stage_keys(text: str) -> set[str]:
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
    return set(keys)


def run_subvalidator(validator: Validator, script: Path, target: Path, extra: list[str] | None = None):
    command = [sys.executable, str(script), str(target), "--format", "json"]
    if extra:
        command.extend(extra)
    returncode, payload, stderr = run_json_command(command)
    if returncode:
        details = payload.get("errors", []) if payload else stderr or "no JSON result"
        validator.error("SUBVALIDATOR_FAILED", f"{script.name} failed: {details}")
    elif payload:
        for warning in payload.get("warnings", []):
            validator.warning(
                "SUBVALIDATOR_WARNING",
                f"{script.name}: {warning.get('code')}: {warning.get('message')}",
            )
    return payload


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--expected-rbac-count", type=int)
    add_format_arg(parser)
    args = parser.parse_args()
    validator = Validator(args.root)
    root = args.root
    config = root / "config"
    specification = root / "specification"
    templates = root / "templates"
    required = [
        config / "udc.exs",
        config / "cam_extraction.exs",
        config / "bre.exs",
        specification / "program_specification.md",
        specification / "requirement_traceability_matrix.csv",
    ]
    for path in required:
        if not path.is_file():
            validator.error("MISSING_ARTIFACT", f"missing artifact: {path}")
    if not templates.is_dir():
        validator.error("MISSING_TEMPLATES_DIR", f"missing templates directory: {templates}")

    rbacs = sorted(config.glob("rbac_*.exs")) if config.is_dir() else []
    if args.expected_rbac_count is not None:
        if args.expected_rbac_count < 1:
            validator.error("RBAC_COUNT_ARGUMENT", "expected role count must be at least 1")
        elif len(rbacs) != args.expected_rbac_count:
            validator.error(
                "RBAC_COUNT",
                f"expected exactly {args.expected_rbac_count} RBAC files, found {len(rbacs)}",
            )

    script_dir = Path(__file__).resolve().parent
    if (config / "udc.exs").is_file():
        run_subvalidator(validator, script_dir / "validate_udc.py", config / "udc.exs")
    if rbacs:
        rbac_extras = (
            ["--expected-count", str(args.expected_rbac_count)]
            if args.expected_rbac_count is not None
            else []
        )
        run_subvalidator(
            validator,
            script_dir / "validate_rbac.py",
            config,
            rbac_extras,
        )
    if (config / "cam_extraction.exs").is_file():
        mapping = specification / "cam_mapping_registry.csv"
        extras = ["--mapping", str(mapping)] if mapping.is_file() else []
        run_subvalidator(validator, script_dir / "validate_cam.py", config / "cam_extraction.exs", extras)
    if (config / "bre.exs").is_file():
        extras = ["--udc", str(config / "udc.exs")] if (config / "udc.exs").is_file() else []
        run_subvalidator(validator, script_dir / "validate_bre.py", config / "bre.exs", extras)
    if (specification / "requirement_traceability_matrix.csv").is_file():
        run_subvalidator(
            validator,
            script_dir / "validate_traceability.py",
            specification / "requirement_traceability_matrix.csv",
        )

    udc_text = read_text(config / "udc.exs", validator) if (config / "udc.exs").is_file() else ""
    udc_stages = stage_names(udc_text or "")
    rbac_stages = set()
    for path in rbacs:
        rbac_text = read_text(path, validator) or ""
        rbac_stages.update(rbac_stage_keys(rbac_text))
    if udc_stages and rbac_stages:
        missing = sorted(udc_stages - rbac_stages)
        extra = sorted(rbac_stages - udc_stages)
        if missing:
            validator.error("STAGE_NOT_IN_RBAC", f"UDC stages missing from RBAC: {missing}")
        if extra:
            validator.error("RBAC_STAGE_NOT_IN_UDC", f"RBAC stages missing from UDC: {extra}")
    elif (config / "udc.exs").is_file() and rbacs:
        validator.warning("STAGE_COMPARISON_UNAVAILABLE", "could not extract comparable literal stage keys")

    cam_text = read_text(config / "cam_extraction.exs", validator) if (config / "cam_extraction.exs").is_file() else ""
    if templates.is_dir() and cam_text:
        names = re.findall(r'(?:extract_file|gpt_extract_file)\s*[:=]\s*["\']([^"\']+)["\']', cam_text)
        for name in names:
            if not (templates / Path(name).name).is_file():
                validator.error("CAM_TEMPLATE_MISSING", f"CAM references missing template: {name}")

    bre_text = read_text(config / "bre.exs", validator) if (config / "bre.exs").is_file() else ""
    udf_labels = set(re.findall(r'(?:"name"|:name)\s*=>\s*["\']([^"\']+)["\']', udc_text or ""))
    bre_labels = set(re.findall(r'Map\.get\([^)]*,\s*["\']([^"\']+)["\']', bre_text or ""))
    for label in sorted(bre_labels - udf_labels):
        validator.warning("BRE_INPUT_SOURCE_UNCERTAIN", f"BRE input label is not visible in UDC: {label}")

    validator.emit(
        args.format,
        required_artifacts=[str(path) for path in required],
        rbacs=[str(path) for path in rbacs],
        udc_stages=sorted(udc_stages),
        rbac_stages=sorted(rbac_stages),
    )


if __name__ == "__main__":
    main()
