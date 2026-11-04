#!/usr/bin/env python3
"""Exercise native UI/editing behaviour with mock authentication in temporary directories."""
import argparse
import importlib.util
import os
from pathlib import Path
import shlex
import select
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('restore', ROOT / 'scripts/restore.py')
restore = importlib.util.module_from_spec(spec)
spec.loader.exec_module(restore)


def run(args):
    with tempfile.TemporaryDirectory(prefix='arch-rice-tests-') as tmp:
        tmp = Path(tmp)
        staged = restore.render(tmp / 'render', str(tmp / 'render/home'), 'tester', 11)
        home = staged / 'home'
        for folder, file in [('readline', 'select-all.so'), ('autosubmit', 'autosubmit.so')]:
            shutil.copy2(Path(args.native_build) / folder / file, home / '.local/share/mannjal-rice' / folder / file)
        subprocess.run(['cc', '-Wall', '-Wextra', '-Werror', '-O2', '-I/usr/include/bash', '-I/usr/include/bash/include',
                        str(ROOT / 'native/readline/test-select-all.c'), '-lreadline', '-o', str(tmp / 'test-readline')], check=True)
        subprocess.run([str(tmp / 'test-readline')], check=True)
        subprocess.run(['python3', str(staged / 'native/readline/test-pty.py')], check=True)
        flags = shlex.split(subprocess.check_output(['pkg-config', '--cflags', '--libs', 'gtk+-3.0', 'gmodule-2.0'], text=True))
        subprocess.run(['cc', '-Wall', '-Wextra', '-Werror', '-O2', str(ROOT / 'native/gtklock/test-autosubmit.c'),
                        '-o', str(tmp / 'test-gtklock'), *flags], check=True)
        # Private local Broadway display: no actual session lock and no PAM authentication.
        display = 49
        broadway = subprocess.Popen(['broadwayd', '--address=127.0.0.1', '--port=8149', ':' + str(display)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        try:
            ready, _, _ = select.select([broadway.stdout], [], [], 5)
            if not ready or b'Listening on' not in broadway.stdout.readline():
                raise RuntimeError('Could not start private Broadway display; select an unused display/port.')
            subprocess.run([str(tmp / 'test-gtklock')], env={**os.environ, 'GDK_BACKEND': 'broadway', 'BROADWAY_DISPLAY': ':' + str(display)}, check=True)
        finally:
            broadway.terminate()
            diagnostic, _ = broadway.communicate(timeout=5)
            if diagnostic: print(diagnostic.decode(errors="replace").strip())
        theme = staged / 'system/sddm-theme'
        for name, file in [('wallpaper.png', 'current-wallpaper.png'), ('blurred.png', 'lock-blurred.png')]:
            (theme / 'Assets' / name).symlink_to(home / '.local/share/mannjal-rice' / file)
        test = tmp / 'tst_Login.qml'
        test.write_text((ROOT / 'tests/tst_Login.qml.in').read_text().replace('@THEME_URL@', theme.as_uri()))
        command = '/usr/lib/qt6/bin/qmltestrunner' if Path('/usr/lib/qt6/bin/qmltestrunner').is_file() else shutil.which('qmltestrunner')
        subprocess.run([command, '-input', str(test), '-o', '-,txt'], env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software', 'QT_FORCE_STDERR_LOGGING': '1'}, check=True)
        print('Native and mock UI checks passed; no real session was locked and no PAM call was made.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--native-build', required=True)
    run(parser.parse_args())
