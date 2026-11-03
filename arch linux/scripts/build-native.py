#!/usr/bin/env python3
"""Rebuild GTKlock, Bash and Hyprbars extensions for this machine's installed headers."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import tempfile
import tarfile

ROOT = Path(__file__).resolve().parents[1]


def build(output, helpers_only=False):
    output = Path(output).resolve()
    output.mkdir(parents=True, exist_ok=True)
    versions = json.loads((ROOT / 'vendor/native-versions.json').read_text())
    gtklock = subprocess.check_output(['gtklock', '--config', '/dev/null', '--version'], text=True).strip()
    if not re.search(r'\bv5\.', gtklock):
        raise ValueError('GTKlock major 5 is required. Port the included extension header before using another major.')
    flags = shlex.split(subprocess.check_output(['pkg-config', '--cflags', '--libs', 'gtk+-3.0', 'gmodule-2.0'], text=True))
    for name, src, extra in [('autosubmit', 'gtklock/autosubmit.c', flags),
                             ('readline', 'readline/select-all.c', ['-I/usr/include/bash', '-I/usr/include/bash/include', '-lreadline'])]:
        directory = output / name
        directory.mkdir(exist_ok=True)
        filename = 'autosubmit.so' if name == 'autosubmit' else 'select-all.so'
        subprocess.run(['cc', '-shared', '-fPIC', '-Wall', '-Wextra', '-Werror', '-O2',
                        str(ROOT / 'native' / src), '-o', str(directory / filename), *extra], check=True)
    metadata = {'gtklock': gtklock, 'hyprbars': not helpers_only, 'hyprland_commit': None}
    if not helpers_only:
        header = Path('/usr/include/hyprland/src/version.h').read_text()
        commit = re.search(r'#define\s+GIT_COMMIT_HASH\s+"([a-f0-9]+)"', header).group(1)
        if commit not in versions['hyprland']:
            raise ValueError('Unknown Hyprland headers ' + commit + '. Read docs/COMPATIBILITY.md; add a verified upstream revision rather than loading an old binary.')
        pin = versions['hyprland'][commit]
        archive = ROOT / 'vendor' / pin['archive']
        if hashlib.sha256(archive.read_bytes()).hexdigest() != pin['sha256']:
            raise ValueError('Plugin archive checksum mismatch.')
        with tempfile.TemporaryDirectory() as tmp:
            with tarfile.open(archive) as source:
                source.extractall(tmp, filter='data')
            directory = next(Path(tmp).iterdir()) / 'hyprbars'
            subprocess.run(['make', '-C', str(directory), 'all', '-j2'], check=True)
            (output / 'hyprbars').mkdir(exist_ok=True)
            shutil.copy2(directory / 'hyprbars.so', output / 'hyprbars/hyprbars.so')
        metadata.update(hyprland_commit=commit, plugin_revision=pin['plugin_revision'])
    (output / 'built-for.json').write_text(json.dumps(metadata, indent=2) + '\n')
    print('Built native extensions:', output)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', required=True)
    parser.add_argument('--helpers-only', action='store_true')
    args = parser.parse_args()
    try:
        build(args.output, args.helpers_only)
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, str(error) + '\n')
