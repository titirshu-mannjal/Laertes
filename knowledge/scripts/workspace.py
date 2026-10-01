#!/usr/bin/env python3
"""Create a program folder or open a model with shared knowledge access."""
import argparse
import os
from pathlib import Path
import subprocess

KNOWLEDGE = Path(__file__).resolve().parents[1]
PROGRAMS = Path.home() / "Mannjal-Programs"
ORGANIZATION = Path.home() / "odyssey-v2"


def project_path(name):
    if not name.strip() or name in {".", ".."} or Path(name).name != name:
        raise ValueError("Use one program folder name, without slashes or '..'.")
    target = PROGRAMS / name
    if target.resolve().parent != PROGRAMS.resolve():
        raise ValueError("The program folder must stay inside Mannjal-Programs.")
    return target


def git_version():
    commit = subprocess.check_output(
        ["git", "-C", str(KNOWLEDGE), "rev-parse", "HEAD"], text=True
    ).strip()
    changes = subprocess.check_output(
        ["git", "-C", str(KNOWLEDGE), "status", "--porcelain"], text=True
    ).strip()
    return commit, "has uncommitted changes; review git status" if changes else "clean"


def create_project(name):
    target = project_path(name)
    commit, state = git_version()
    template = (KNOWLEDGE / "templates/STATUS.md").read_text()
    target.mkdir(mode=0o700, parents=True, exist_ok=False)
    for filename in ("AGENTS.md", "CLAUDE.md"):
        (target / filename).symlink_to(KNOWLEDGE / "WORKFLOW.md")
    (target / "STATUS.md").write_text(template.format(commit=commit, state=state))
    return target


def model_command(model):
    prompt = ("Read AGENTS.md and STATUS.md, then load the latest "
              "mannjal-program-builder skill from "
              f"{KNOWLEDGE / 'skills/mannjal-program-builder/SKILL.md'}. "
              "Continue the next authorized action; update the handoff after work.")
    # Claude's --add-dir consumes multiple arguments; put the prompt before it.
    flags = ["--no-daemon"] if model == "codex" else []
    return [model, *flags, prompt, "--add-dir", str(KNOWLEDGE)]


def protected_command(command):
    # Keep every local child process inside the same read-only organization mount.
    if not ORGANIZATION.is_dir():
        raise ValueError("Protected Odyssey directory is missing; refusing an unprotected launch.")
    guard = Path(__file__).resolve()
    prefix = ["bwrap", "--unshare-user", "--unshare-pid", "--die-with-parent",
              "--bind", "/", "/", "--ro-bind", str(ORGANIZATION), str(ORGANIZATION),
              "--proc", "/proc", "--dev-bind", "/dev", "/dev", "--cap-drop", "ALL",
              "--ro-bind", str(guard), str(guard)]
    for config in (Path.home() / ".codex/config.toml", Path.home() / ".claude/settings.json"):
        if config.is_file():
            prefix += ["--ro-bind", str(config), str(config)]
    return prefix + ["--"] + command


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("new", "claude", "codex"))
    parser.add_argument("program", help="Folder name under ~/Mannjal-Programs")
    args = parser.parse_args()
    try:
        if args.action == "new":
            print(create_project(args.program))
            return
        target = project_path(args.program)
        if not target.is_dir():
            parser.error("Program folder does not exist. Run 'mannjal-work new NAME' first.")
        os.chdir(target)
        command = protected_command(model_command(args.action))
        os.execvp(command[0], command)
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f"mannjal-work: {exc}\n")


if __name__ == "__main__":
    main()
