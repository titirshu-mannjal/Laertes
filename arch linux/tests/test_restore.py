"""Meaningful portable-render and backup checks; never writes the real user's configs."""
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('restore', ROOT / 'scripts/restore.py')
restore = importlib.util.module_from_spec(spec)
spec.loader.exec_module(restore)


class RestoreTests(unittest.TestCase):
    def test_other_account_render_and_binary_integrity(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = restore.render(Path(tmp), '/home/otherlaptop', 'otherlaptop', 11)
            gtk = (p / 'home/.config/gtklock/config.ini').read_text()
            qml = (p / 'system/sddm-theme/Main.qml').read_text()
            self.assertIn('characters = 11', gtk)
            self.assertIn('account: "otherlaptop"', qml)
            self.assertIn('passwordLength: 11', qml)
            login = (p / 'system/sddm.conf').read_text()
            self.assertIn('DisplayServer=wayland', login)
            self.assertIn('SessionDir=/usr/local/share/laertes-wayland-sessions', login)
            self.assertIn('/usr/bin/start-hyprland -- --config /etc/sddm/greeter-hyprland.lua', login)
            self.assertIn('QT_QPA_PLATFORM=wayland', login)
            greeter = (p / 'system/greeter-hyprland.lua').read_text()
            self.assertIn('xwayland = { enabled = false }', greeter)
            self.assertNotIn('hl.exec_cmd', greeter)
            self.assertNotIn('hl.bind(', greeter)
            self.assertIn('Press Space or Enter to continue', qml)
            self.assertIn('passwordCharacter: "•"', qml)
            self.assertIn('Target = hyprland', (p / 'system/native-wallpaper/95-laertes-native-wallpaper.hook').read_text())
            self.assertIn('/var/lib/mannjal-rice-wallpapers/current-wallpaper.png', (p / 'system/native-wallpaper/laertes-native-wallpaper').read_text())
            self.assertIn('/home/otherlaptop/', (p / 'home/.config/gtklock/style.css').read_text())
            for file in p.rglob('*'):
                if file.is_file():
                    raw = file.read_bytes()
                    for token in [b'@HOME@', b'@USER@', b'@PASSWORD_LENGTH@', b'/home/mannjal']:
                        self.assertNotIn(token, raw, str(file))
            original = ROOT / 'home/.local/share/mannjal-rice/current-wallpaper.png'
            copied = p / original.relative_to(ROOT)
            self.assertEqual(hashlib.sha256(original.read_bytes()).digest(), hashlib.sha256(copied.read_bytes()).digest())
            for file in ['fastfetch/config.jsonc', 'vicinae/settings.json', 'swaync/config.json', 'waybar/config.jsonc']:
                json.loads((p / 'home/.config' / file).read_text())
            hypr = (p / 'home/.config/hypr/hyprland.lua').read_text()
            self.assertNotIn('titlebars-default-off', hypr)
            self.assertNotIn('HDMI-A-1', hypr)
            self.assertIn('hardware', hypr)

    def test_manual_submit_default_and_no_private_shell_copy(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = restore.render(Path(tmp), '/home/tester', 'tester', 0)
            self.assertIn('characters = 0', (p / 'home/.config/gtklock/config.ini').read_text())
            self.assertIn('passwordLength: 0', (p / 'system/sddm-theme/Main.qml').read_text())
            self.assertFalse((p / 'home/.bashrc').exists())
            self.assertTrue((p / 'home/.config/bash/rice.bash').exists())
            self.assertFalse((p / 'home/.config/vicinae/metadata.json').exists())

    def test_existing_destination_is_preserved(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / 'keep.txt'
            p.write_text('existing data')
            with self.assertRaises(ValueError):
                restore.render(Path(tmp), '/home/tester', 'tester', 11)
            self.assertEqual(p.read_text(), 'existing data')

    def test_invalid_identity_and_length_rejected_before_write(self):
        with tempfile.TemporaryDirectory() as tmp:
            for home, user, length in [('/home/a";bad', 'tester', 11), ('/home/tester', 'bad user', 11), ('/home/tester', 'tester', -1)]:
                with self.assertRaises(ValueError):
                    restore.render(Path(tmp), home, user, length)
            self.assertEqual(list(Path(tmp).iterdir()), [])

    def test_backup_preserves_bytes_and_symlink(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp) / 'home'
            base.mkdir()
            original = base / 'example'
            original.write_bytes(b'old data')
            link = base / 'link'
            link.symlink_to(original)
            backup = Path(tmp) / 'backup'
            for file in [original, link]:
                restore.backup_file(file, backup, base)
            self.assertEqual((backup / 'example').read_bytes(), b'old data')
            self.assertTrue((backup / 'link').is_symlink())
            self.assertEqual(original.read_bytes(), b'old data')

    def test_vendored_archives_are_pinned(self):
        pins = json.loads((ROOT / 'vendor/native-versions.json').read_text())
        for pin in pins['hyprland'].values():
            digest = hashlib.sha256((ROOT / 'vendor' / pin['archive']).read_bytes()).hexdigest()
            self.assertEqual(digest, pin['sha256'])


if __name__ == '__main__':
    unittest.main()
