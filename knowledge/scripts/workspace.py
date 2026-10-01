#!/usr/bin/env python3
"""Install shared knowledge, refresh its source backup, or work on any Mannjal program."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from datetime import datetime, timezone

KNOWLEDGE = Path(__file__).resolve().parents[1]
PROGRAMS = Path.home() / 'Mannjal-Programs'
ORGANIZATION = Path.home() / 'odyssey-v2'


def git(directory, *args):
    return subprocess.check_output(['git', '--no-optional-locks', '-C', str(directory), *args], text=True).rstrip("\n")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def refresh_odyssey():
    """Copy tracked working-tree source and supplied schema/mapping; never write to Odyssey."""
    if not ORGANIZATION.is_dir():
        if (KNOWLEDGE / 'sources/odyssey/PROVENANCE.json').is_file():
            return False
        raise ValueError('No live Odyssey checkout or saved source backup is available.')
    commit = git(ORGANIZATION, 'rev-parse', 'HEAD')
    paths = git(ORGANIZATION, 'ls-files', '-z').split('\0')
    paths = sorted(set(filter(None, paths)) | {'master_schema.json', 'mapping fields.ex'})
    files, excluded = {}, []
    for relative in paths:
        path = ORGANIZATION / relative
        name = path.name.lower()
        if name.startswith('.env') or name in {'auth.json', '.credentials.json'} or path.suffix.lower() in {'.pem', '.key', '.p12'}:
            excluded.append(relative)
            continue
        if not path.resolve().is_relative_to(ORGANIZATION.resolve()):
            raise ValueError('Source link escapes the organization repository: ' + relative)
        if path.is_file():
            files[relative] = digest(path)
    if 'PROVENANCE.json' in files:
        raise ValueError('Source contains the reserved backup filename PROVENANCE.json.')
    for required in ('master_schema.json', 'mapping fields.ex'):
        if required not in files:
            raise ValueError('Required source evidence is missing: ' + required)
    json.loads((ORGANIZATION / 'master_schema.json').read_text())
    status = git(ORGANIZATION, 'status', '--porcelain=v1')
    destination = KNOWLEDGE / 'sources/odyssey'
    previous = destination / 'PROVENANCE.json'
    if previous.exists():
        recorded = json.loads(previous.read_text())
        if recorded.get('source_commit') == commit and recorded.get('sha256') == files and recorded.get('source_worktree_status') == status:
            if all((destination / name).is_file() and digest(destination / name) == value for name, value in files.items()):
                return False
    metadata = {'copied_at': datetime.now(timezone.utc).isoformat(), 'source_repository': str(ORGANIZATION),
                'source_commit': commit, 'source_worktree_status': status,
                'scope': 'Tracked working-tree source plus local schema/mapping; excludes Git metadata and credential files',
                'excluded_files': excluded, 'sha256': files}
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.odyssey-refresh-', dir=destination.parent) as folder:
        temporary = Path(folder)
        replacement = temporary / 'replacement'
        replacement.mkdir()
        for relative, expected in files.items():
            target = replacement / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ORGANIZATION / relative, target)
            if digest(target) != expected:
                raise ValueError('Source changed during refresh; retry: ' + relative)
        if git(ORGANIZATION, 'rev-parse', 'HEAD') != commit or git(ORGANIZATION, 'status', '--porcelain=v1') != status or any(digest(ORGANIZATION / name) != value for name, value in files.items()):
            raise ValueError('Odyssey changed during refresh; retry after the human pull finishes.')
        (replacement / 'PROVENANCE.json').write_text(json.dumps(metadata, indent=2) + '\n')
        old = temporary / 'previous'
        if destination.exists():
            destination.rename(old)
        try:
            replacement.rename(destination)
        except Exception:
            if old.exists():
                old.rename(destination)
            raise
    return True


def install_links():
    if not shutil.which('bwrap'):
        raise ValueError('Install bubblewrap before using protected model launches.')
    for required in ('INDEX.md', 'AGENT-GUIDANCE.md', 'WORKFLOW.md', 'scripts/workspace.py', 'skills/mannjal-program-builder/SKILL.md'):
        if not (KNOWLEDGE / required).is_file():
            raise ValueError('Incomplete knowledge folder: ' + required)
    home = Path.home()
    links = {home / 'Mannjal-Knowledge': KNOWLEDGE,
             home / '.codex/skills/mannjal-program-builder': KNOWLEDGE / 'skills/mannjal-program-builder',
             home / '.claude/skills/mannjal-program-builder': KNOWLEDGE / 'skills/mannjal-program-builder',
             home / '.codex/AGENTS.md': KNOWLEDGE / 'AGENT-GUIDANCE.md',
             home / '.claude/CLAUDE.md': KNOWLEDGE / 'AGENT-GUIDANCE.md',
             home / '.local/bin/mannjal-work': Path(__file__).resolve(),
             PROGRAMS / 'AGENTS.md': KNOWLEDGE / 'WORKFLOW.md',
             PROGRAMS / 'CLAUDE.md': KNOWLEDGE / 'WORKFLOW.md'}
    if ORGANIZATION.is_dir():
        links[KNOWLEDGE / 'sources/odyssey-live'] = ORGANIZATION
    for path, target in links.items():
        if path.exists() or path.is_symlink():
            if not path.is_symlink() or path.resolve() != target.resolve():
                raise ValueError('Existing file conflicts with installation; preserve it first: ' + str(path))
    PROGRAMS.mkdir(mode=0o700, parents=True, exist_ok=True)
    for path, target in links.items():
        if not path.is_symlink():
            path.parent.mkdir(parents=True, exist_ok=True)
            path.symlink_to(target)


def project_path(name):
    if not name.strip() or name in {'.', '..'} or Path(name).name != name:
        raise ValueError("Use one program folder name, without slashes or '..'.")
    target = PROGRAMS / name
    if target.resolve().parent != PROGRAMS.resolve():
        raise ValueError('The program folder must stay inside Mannjal-Programs.')
    return target


def git_version():
    commit = git(KNOWLEDGE, 'rev-parse', 'HEAD')
    changes = git(KNOWLEDGE, 'status', '--porcelain')
    return commit, 'has uncommitted changes; review git status' if changes else 'clean'


def create_project(name):
    target = project_path(name)
    commit, state = git_version()
    template = (KNOWLEDGE / 'templates/STATUS.md').read_text()
    target.mkdir(mode=0o700, parents=True, exist_ok=False)
    for filename in ('AGENTS.md', 'CLAUDE.md'):
        (target / filename).symlink_to(KNOWLEDGE / 'WORKFLOW.md')
    (target / 'STATUS.md').write_text(template.format(commit=commit, state=state))
    return target


def model_command(model):
    prompt = ('Read AGENTS.md and STATUS.md. Automatically use the shared Mannjal Program Builder '
              'for any program design, workflow, implementation, review or testing. '
              f"Start with {KNOWLEDGE / 'INDEX.md'} and {KNOWLEDGE / 'skills/mannjal-program-builder/SKILL.md'}. "
              'Read relevant Dash documentation and Odyssey source through its read-only link. '
              'Continue authorized work and update the handoff.')
    flags = ['--no-daemon'] if model == 'codex' else []
    return [model, *flags, prompt, '--add-dir', str(KNOWLEDGE)]


def protected_command(command):
    guard = Path(__file__).resolve()
    prefix = ['bwrap', '--unshare-user', '--unshare-pid', '--die-with-parent', '--bind', '/', '/']
    if ORGANIZATION.is_dir():
        prefix += ['--ro-bind', str(ORGANIZATION), str(ORGANIZATION)]
    prefix += ['--proc', '/proc', '--dev-bind', '/dev', '/dev', '--cap-drop', 'ALL', '--ro-bind', str(guard), str(guard)]
    for config in (Path.home() / '.codex/config.toml', Path.home() / '.claude/settings.json'):
        if config.is_file():
            prefix += ['--ro-bind', str(config), str(config)]
    return prefix + ['--'] + command


def backup():
    repo = KNOWLEDGE.parent
    staged = git(repo, 'diff', '--cached', '--name-only', '-z').split('\0')
    if any(name and not name.startswith('knowledge/') for name in staged):
        raise ValueError('Unrelated files are staged; review them before backing up knowledge.')
    refresh_odyssey()
    subprocess.run(['git', '-C', str(repo), 'add', '--all', '--', 'knowledge'], check=True)
    # Imported source .gitignore rules must not hide the supplied schema/mapping backup.
    subprocess.run(['git', '-C', str(repo), 'add', '--force', '--all', '--', 'knowledge/sources/odyssey'], check=True)
    changed = subprocess.run(['git', '-C', str(repo), 'diff', '--cached', '--quiet']).returncode
    if changed == 1:
        subprocess.run(['git', '-C', str(repo), 'commit', '-m', 'Update shared Mannjal knowledge and Odyssey backup'], check=True)
    elif changed != 0:
        raise ValueError('Unable to inspect staged knowledge changes.')
    subprocess.run(['git', '-C', str(repo), 'push', 'origin', 'HEAD'], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('install', 'refresh', 'backup', 'new', 'claude', 'codex'))
    parser.add_argument('program', nargs='?', help='Any program folder name under ~/Mannjal-Programs')
    args = parser.parse_args()
    try:
        if args.action == 'install':
            install_links()
            print('Both models now discover the same skill, guidance, and knowledge index.')
            return
        if args.action == 'refresh':
            print('Odyssey backup refreshed.' if refresh_odyssey() else 'Odyssey backup is current.')
            return
        if args.action == 'backup':
            backup()
            return
        if not args.program:
            parser.error('A program folder name is required for this action.')
        if args.action == 'new':
            print(create_project(args.program))
            return
        target = project_path(args.program)
        if not target.is_dir():
            parser.error("Program folder does not exist. Run 'mannjal-work new NAME' first.")
        refresh_odyssey()
        os.chdir(target)
        command = protected_command(model_command(args.action))
        os.execvp(command[0], command)
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f'mannjal-work: {exc}\n')


if __name__ == '__main__':
    main()
