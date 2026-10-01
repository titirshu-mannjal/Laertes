#!/usr/bin/env python3
"""Create a program folder or open a model with shared knowledge access."""
import argparse
import os
from pathlib import Path
import subprocess

KNOWLEDGE = Path(__file__).resolve().parents[1]
PROGRAMS = Path.home() / "Mannjal-Programs"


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
    return [model, prompt, "--add-dir", str(KNOWLEDGE)]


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
        os.execvp(args.action, model_command(args.action))
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f"mannjal-work: {exc}\n")


if __name__ == "__main__":
    main()
