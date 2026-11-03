#!/usr/bin/env python3
"""Download checksum-pinned upstream launcher/switcher releases into the target user's home."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import urllib.request

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    tools = json.loads((ROOT / 'manifests/external-tools.json').read_text())
    if not args.apply:
        for name, pin in tools.items():
            print(name, pin['version'], pin['url'], 'SHA256', pin['sha256'])
        print('Pass --apply to download and install these two tools in your home.')
        return
    if os.geteuid() == 0:
        parser.error('Run as your normal target user, without sudo.')
    if os.uname().machine != 'x86_64':
        parser.error('These release pins are x86_64; select and verify the appropriate official architecture assets first.')
    bin_dir = Path.home() / '.local/bin'
    bin_dir.mkdir(parents=True, exist_ok=True)
    for name, pin in tools.items():
        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / 'download.tar.gz'
            with urllib.request.urlopen(pin['url'], timeout=90) as response:
                archive.write_bytes(response.read())
            if hashlib.sha256(archive.read_bytes()).hexdigest() != pin['sha256']:
                raise ValueError('Checksum mismatch for ' + name)
            unpacked = Path(tmp) / 'unpacked'
            unpacked.mkdir()
            with tarfile.open(archive) as source:
                source.extractall(unpacked, filter='data')
            destination = Path.home() / '.local/opt' / (name + '-' + pin['version'])
            if destination.exists():
                raise ValueError(str(destination) + ' already exists; preserve it and resolve manually before reinstalling.')
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copytree(unpacked, destination)
            executable = destination / ('bin/vicinae' if name == 'vicinae' else 'zunder-' + pin['version'] + '/zunder')
            if not executable.is_file():
                raise ValueError('Unexpected release layout: ' + str(executable))
            executable.chmod(0o755)
            link = bin_dir / name
            if link.exists() or link.is_symlink():
                raise ValueError('Existing tool ' + str(link) + '; retain or back it up before replacing it.')
            link.symlink_to(executable)
            version_command = [str(link), 'version'] if name == 'vicinae' else [str(link), '--version']
            subprocess.run(version_command, check=True)
    print('Tools installed. The user deployment installs their systemd services and configuration.')


if __name__ == '__main__':
    main()
