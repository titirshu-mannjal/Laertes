#!/usr/bin/env python3
"""Check shared links, preserved skill bytes, local references, and project helper."""
import errno
import os
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
HOME = Path.home()


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    migration = json.loads((ROOT.parent / "archive/REORGANIZATION.json").read_text())
    for entry in migration["files"]:
        assert digest(ROOT.parent / entry["after"]) == entry["sha256"], entry["before"]
    manifest = json.loads((ROOT / "SETUP-MANIFEST.json").read_text())
    skill = ROOT / "skills/mannjal-program-builder"
    for relative, expected in manifest["skill_sha256"].items():
        assert digest(ROOT.parent / "archive/original-shared-skill" / relative) == expected, relative
    for link in (HOME / ".codex/skills/mannjal-program-builder",
                 HOME / ".claude/skills/mannjal-program-builder"):
        assert link.is_symlink() and link.resolve() == skill, f"Broken skill link: {link}"
    capabilities = ROOT / "sources/system-capabilities"
    original = HOME / "Mannjal Zenden/System Capability"
    assert original.is_symlink() and original.resolve() == capabilities
    for relative, expected in manifest["capability_sha256"].items():
        assert digest(capabilities / relative) == expected, f"Capability changed: {relative}"
    assert (ROOT / "sources/odyssey-live").is_symlink()
    assert (ROOT / "sources/odyssey-live").resolve() == HOME / "odyssey-v2"
    provenance = json.loads((ROOT / "sources/odyssey/PROVENANCE.json").read_text())
    for name, expected in provenance["sha256"].items():
        path = ROOT / "sources/odyssey" / name
        assert not path.is_symlink() and digest(path) == expected, name
    capture = json.loads((ROOT / "sources/dash-mcp/CAPTURE.json").read_text())
    assert len(capture["documents"]) == 198
    for doc in capture["documents"]:
        assert digest(ROOT / "sources/dash-mcp" / doc["file"]) == doc["sha256"], doc["file"]
    import re
    from urllib.parse import unquote
    for path in (ROOT / "skills/mannjal-program-builder").rglob("*.md"):
        for target in re.findall(r"\]\(([^)]+)\)", path.read_text()):
            if not target.startswith(('https:', 'http:', '#')):
                assert (path.parent / unquote(target.split('#')[0])).exists(), (path, target)
    assert (skill / "references/mapping fields.ex").resolve() == ROOT / "sources/odyssey/mapping fields.ex"
    assert all(not p.is_symlink() or p.resolve().is_relative_to(ROOT)
               for p in ROOT.rglob("*") if "skill-library" not in p.parts and p != ROOT / "sources/odyssey-live")
    json.loads((ROOT / "sources/snapshots/odyssey/master_schema.json").read_text())
    assert digest(ROOT / "sources/snapshots/odyssey/master_schema.json") == manifest["schema_sha256"]
    for filename in ("AGENTS.md", "CLAUDE.md"):
        assert (HOME / "Mannjal-Programs" / filename).resolve() == ROOT / "WORKFLOW.md"
    assert (HOME / ".local/bin/mannjal-work").resolve() == ROOT / "scripts/workspace.py"
    for path in (HOME / ".codex/AGENTS.md", HOME / ".claude/CLAUDE.md"):
        assert path.is_symlink() and path.resolve() == ROOT / "AGENT-GUIDANCE.md"
    for script in skill.joinpath("scripts").glob("*.py"):
        compile(script.read_text(), str(script), "exec")
        if script.name != "validator_utils.py":
            subprocess.run(["python3", "-B", str(script), "--help"], check=True,
                           stdout=subprocess.DEVNULL)
    spec = importlib.util.spec_from_file_location("workspace", ROOT / "scripts/workspace.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    with tempfile.TemporaryDirectory() as temporary, patch.object(module, "PROGRAMS", Path(temporary)):
        target = module.create_project("Generic program smoke test")
        assert (target / "AGENTS.md").resolve() == ROOT / "WORKFLOW.md"
        assert (target / "CLAUDE.md").resolve() == ROOT / "WORKFLOW.md"
        assert "Created from commit:" in (target / "STATUS.md").read_text()
        assert target.stat().st_mode & 0o777 == 0o700
        try:
            module.create_project("Generic program smoke test")
        except FileExistsError:
            pass
        else:
            raise AssertionError("Existing program was overwritten")
        for name in ("", "..", ".", "../escape", "/absolute", "a/b"):
            try:
                module.project_path(name)
            except ValueError:
                pass
            else:
                raise AssertionError(f"Unsafe program name accepted: {name!r}")
        outside = Path(temporary).parent
        (Path(temporary) / "escape-link").symlink_to(outside, target_is_directory=True)
        try:
            module.project_path("escape-link")
        except ValueError:
            pass
        else:
            raise AssertionError("Program symlink escaped its parent")
        for model in ("claude", "codex"):
            command = module.model_command(model)
            assert command[0] == model and command[-2:] == ["--add-dir", str(ROOT)]
            assert ("--no-daemon" in command) == (model == "codex")
    probe_code = """import os, errno, tempfile
from pathlib import Path
for name in ('master_schema.json', '.git/config'):
  for base in (Path.home() / 'odyssey-v2', Path.home() / 'Mannjal-Knowledge/sources/odyssey-live'):
    path = base / name
    assert path.read_bytes()
    try:
        fd = os.open(path, os.O_WRONLY)
    except OSError as exc:
        assert exc.errno in (errno.EROFS, errno.EACCES), exc
    else:
        os.close(fd)
        raise AssertionError('Odyssey file permits write-open: ' + str(path))
with tempfile.TemporaryDirectory() as folder:
    p = Path(folder) / 'allowed'
    p.write_text('normal work still permitted')
    assert p.read_text() == 'normal work still permitted'
"""
    subprocess.run(module.protected_command(["python3", "-B", "-c", probe_code]), check=True)
    # Confirm writes through either app path affect the same file, then remove the probe.
    probe = skill / ".sharing-check"
    assert not probe.exists()
    try:
        (HOME / ".claude/skills/mannjal-program-builder/.sharing-check").write_text("claude")
        assert (HOME / ".codex/skills/mannjal-program-builder/.sharing-check").read_text() == "claude"
        (HOME / ".codex/skills/mannjal-program-builder/.sharing-check").write_text("codex")
        assert (HOME / ".claude/skills/mannjal-program-builder/.sharing-check").read_text() == "codex"
    finally:
        probe.unlink(missing_ok=True)
    print("PASS: archive preservation, shared links, copied sources, validators, project creation, bidirectional writes, and OS protection")
    print("Original skill is preserved in archive/original-shared-skill; working source hashes follow recorded provenance.")
    print("Live model inference and Dash MCP operations are not tested by this check.")


if __name__ == "__main__":
    main()
