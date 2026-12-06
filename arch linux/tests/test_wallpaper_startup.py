"""Check on-demand wallpaper startup without opening UI or changing a real wallpaper."""
import importlib.machinery
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
loader = importlib.machinery.SourceFileLoader('appearance', str(ROOT / 'home/.local/bin/rice-appearance'))
spec = importlib.util.spec_from_loader(loader.name, loader)
appearance = importlib.util.module_from_spec(spec)
loader.exec_module(appearance)


class WallpaperStartupTests(unittest.TestCase):
    def test_daemon_starts_before_replacing_current_image(self):
        with tempfile.TemporaryDirectory() as tmp:
            assets = Path(tmp)
            (assets / 'City-dusk.png').write_bytes(b'new image')
            current = assets / 'current-wallpaper.png'
            current.write_bytes(b'old image')
            calls = []

            def run(command, **kwargs):
                calls.append(command)
                if command[0] == 'systemctl':
                    self.assertEqual(current.read_bytes(), b'old image')
                elif command[:2] == ['gm', 'convert']:
                    Path(command[-1]).write_bytes(Path(command[2]).read_bytes())

            with patch.object(appearance, 'ASSETS', assets), patch.object(appearance, 'WALLPAPERS', assets), patch.object(appearance, 'choose', side_effect=['Wallpaper', 'City-dusk']), patch.object(appearance.subprocess, 'run', side_effect=run), patch.object(appearance, 'sync_login_wallpaper') as sync, patch.object(appearance.sys, 'argv', ['rice-appearance']):
                appearance.main()
            self.assertEqual(calls[0], ['systemctl', '--user', 'start', 'rice-wallpaper.service'])
            self.assertEqual(current.read_bytes(), b'new image')
            self.assertEqual(calls[-1][0:2], ['awww', 'img'])
            sync.assert_called_once()

    def test_cancel_does_not_start_service(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(appearance, 'ASSETS', Path(tmp)), patch.object(appearance, 'WALLPAPERS', Path(tmp)), patch.object(appearance, 'choose', side_effect=['Wallpaper', '']), patch.object(appearance.subprocess, 'run') as run, patch.object(appearance.sys, 'argv', ['rice-appearance']):
            appearance.main()
            run.assert_not_called()

    def test_start_failure_preserves_current_image(self):
        with tempfile.TemporaryDirectory() as tmp:
            assets = Path(tmp)
            (assets / 'City-dusk.png').write_bytes(b'new image')
            current = assets / 'current-wallpaper.png'
            current.write_bytes(b'old image')
            with patch.object(appearance, 'ASSETS', assets), patch.object(appearance, 'WALLPAPERS', assets), patch.object(appearance, 'choose', side_effect=['Wallpaper', 'City-dusk']), patch.object(appearance.subprocess, 'run', side_effect=subprocess.CalledProcessError(1, 'systemctl')), patch.object(appearance.sys, 'argv', ['rice-appearance']):
                with self.assertRaises(subprocess.CalledProcessError):
                    appearance.main()
            self.assertEqual(current.read_bytes(), b'old image')


if __name__ == '__main__':
    unittest.main()
