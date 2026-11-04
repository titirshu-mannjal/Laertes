#!/usr/bin/env python3
"""Small deterministic check: source refresh, safety, and idempotent installation."""
import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('workspace', Path(__file__).with_name('workspace.py'))
w = importlib.util.module_from_spec(spec)
spec.loader.exec_module(w)


def main():
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        source, knowledge, home = root/'source', root/'knowledge', root/'home'
        source.mkdir(); knowledge.mkdir(); home.mkdir()
        subprocess.run(['git', 'init', '-q', str(source)], check=True)
        def git(*args):
            return subprocess.check_output(['git', '-C', str(source), *args], text=True)
        git('config', 'user.name', 'Test'); git('config', 'user.email', 'test@example.invalid')
        (source/'master_schema.json').write_text('{}')
        (source/'mapping fields.ex').write_text('mapping')
        (source/'README.md').write_text('version one')
        (source/'.env').write_text('synthetic secret')
        git('add', '.'); git('commit', '-qm', 'initial')
        with patch.object(w, 'ORGANIZATION', source), patch.object(w, 'KNOWLEDGE', knowledge):
            before = git('status', '--porcelain'), git('rev-parse', 'HEAD')
            assert w.refresh_odyssey()
            assert not w.refresh_odyssey()
            copied = knowledge/'sources/odyssey'
            assert not (copied/'.env').exists()
            assert before == (git('status', '--porcelain'), git('rev-parse', 'HEAD'))
            (source/'README.md').write_text('human update')
            git('add', '.'); git('commit', '-qm', 'human update')
            assert w.refresh_odyssey()
            assert (copied/'README.md').read_text() == 'human update'
            metadata = json.loads((copied/'PROVENANCE.json').read_text())
            assert metadata['source_commit'] == git('rev-parse', 'HEAD').strip()
            (source/'escape').symlink_to(root/'outside')
            (root/'outside').write_text('outside')
            git('add', 'escape')
            try:
                w.refresh_odyssey()
            except ValueError:
                pass
            else:
                raise AssertionError('External source symlink accepted')
            assert json.loads((copied/'PROVENANCE.json').read_text()) == metadata
            for relative in ('INDEX.md','AGENT-GUIDANCE.md','WORKFLOW.md','scripts/workspace.py','skills/mannjal-program-builder/SKILL.md'):
                p=knowledge/relative; p.parent.mkdir(parents=True,exist_ok=True); p.write_text('test')
            with patch.object(Path, 'home', return_value=home), patch.object(w, 'PROGRAMS', home/'programs'):
                conflict=home/'.codex/AGENTS.md'
                conflict.parent.mkdir(parents=True); conflict.write_text('preserve')
                try:
                    w.install_links()
                except ValueError:
                    pass
                else:
                    raise AssertionError('Installation overwrote a conflict')
                assert conflict.read_text()=='preserve' and not (home/'Mannjal-Knowledge').exists()
                conflict.unlink()
                w.install_links(); w.install_links()
                assert (home/'.claude/skills/mannjal-program-builder').resolve()==knowledge/'skills/mannjal-program-builder'
                assert (knowledge/'sources/odyssey-live').resolve()==source
    print('PASS: repeatable refresh, human updates, source preservation, exclusions, unsafe links, installation conflict and idempotence')


if __name__ == '__main__':
    main()
