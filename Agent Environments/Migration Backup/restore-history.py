#!/usr/bin/env python3
"""Verify and decrypt the migration history into a private staging directory."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dataset', choices=['history', 'projects'], default='history')
    parser.add_argument('--key-file', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    key = args.key_file.expanduser().resolve()
    output = args.output.expanduser().resolve()
    if not key.is_file():
        parser.error('Recovery key file does not exist.')
    if key.is_relative_to(REPO) or output.is_relative_to(REPO):
        parser.error('Keep the key and decrypted history OUTSIDE the Git repository.')
    if output.exists() and any(output.iterdir()):
        parser.error('Output must be a new or empty staging directory; existing history is never overwritten.')
    os.umask(0o077)
    output.mkdir(parents=True, exist_ok=True, mode=0o700)
    output.chmod(0o700)
    manifest_name = 'MANIFEST.json' if args.dataset == 'history' else 'PROJECTS-MANIFEST.json'
    manifest = json.loads((ROOT / manifest_name).read_text())
    with tempfile.TemporaryDirectory(prefix='agent-history-decrypt-', dir=output.parent) as tmp:
        tmp = Path(tmp)
        encrypted = tmp / 'archive.gpg'
        with encrypted.open('wb') as target:
            for chunk in manifest['chunks']:
                source = ROOT / chunk['name']
                if source.parent != ROOT:
                    raise ValueError('Invalid chunk path.')
                data = source.read_bytes()
                if len(data) != chunk['bytes'] or hashlib.sha256(data).hexdigest() != chunk['sha256']:
                    raise ValueError('Chunk verification failed: ' + source.name)
                target.write(data)
        if hashlib.sha256(encrypted.read_bytes()).hexdigest() != manifest['encrypted_sha256']:
            raise ValueError('Combined archive checksum failed.')
        gnupg = tmp / 'gnupg'
        gnupg.mkdir(mode=0o700)
        archive = tmp / 'history.tar.zst'
        subprocess.run(['gpg', '--homedir', str(gnupg), '--batch', '--pinentry-mode', 'loopback',
                        '--no-symkey-cache', '--passphrase-file', str(key), '--output', str(archive),
                        '--decrypt', str(encrypted)], check=True)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != manifest['plaintext_archive_sha256']:
            raise ValueError('Decrypted archive checksum failed.')
        subprocess.run(['tar', '--zstd', '--no-same-owner', '--no-same-permissions', '-xf', str(archive), '-C', str(output)], check=True)
    internal_name = 'HISTORY-MANIFEST.json' if args.dataset == 'history' else 'PROJECT-MANIFEST.json'
    internal = json.loads((output / internal_name).read_text())
    for item in internal['files']:
        raw_file = output / item['path']
        if 'symlink_target' in item:
            if not raw_file.is_symlink() or os.readlink(raw_file) != item['symlink_target']:
                raise ValueError('Symlink verification failed.')
            continue
        file = raw_file.resolve()
        if not file.is_relative_to(output) or hashlib.sha256(file.read_bytes()).hexdigest() != item['sha256']:
            raise ValueError('History file verification failed.')
    print(args.dataset, 'verified and decrypted into:', output)
    print('Close the target apps and follow README.md before restoring into active profiles.')


if __name__ == '__main__':
    main()
