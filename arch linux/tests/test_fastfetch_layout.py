"""Check real Fastfetch output fits narrow and wide PTYs, without opening windows."""
import fcntl
import json
import os
from pathlib import Path
import pty
import re
import select
import shutil
import struct
import subprocess
import tempfile
import termios
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]

@unittest.skipUnless(shutil.which('fastfetch'), 'Fastfetch not installed')
class FastfetchLayoutTests(unittest.TestCase):
    def test_split_panes_keep_text_out_of_logo(self):
        config = json.loads((ROOT / 'home/.config/fastfetch/config.jsonc').read_text().replace('@HOME@', str(ROOT / 'home')))
        self.assertTrue(Path(config['logo']['source']).is_file())
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'config.json'
            path.write_text(json.dumps(config))
            for columns in [40, 62, 70, 120]:
                with self.subTest(columns=columns):
                    master, slave = pty.openpty()
                    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack('HHHH', 45, columns, columns * 8, 720))
                    process = subprocess.Popen(['fastfetch', '--config', str(path), '--pipe', 'false'],
                        stdin=slave, stdout=slave, stderr=slave, env={**os.environ, 'TERM': 'xterm-kitty'})
                    os.close(slave)
                    output = b''
                    deadline = time.monotonic() + 5
                    try:
                        while time.monotonic() < deadline:
                            if select.select([master], [], [], .1)[0]:
                                try:
                                    part = os.read(master, 65536)
                                except OSError:
                                    break
                                if not part:
                                    break
                                output += part
                            elif process.poll() is not None:
                                break
                        self.assertIsNotNone(process.poll(), 'Fastfetch blocked on terminal startup')
                        self.assertEqual(process.returncode, 0)
                    finally:
                        if process.poll() is None:
                            process.kill()
                        process.wait()
                        os.close(master)
                    self.assertIn(b'\x1b_G', output, 'Image logo missing')
                    self.assertIn(b'r=14', output)
                    output = re.sub(rb'\x1b_G.*?\x1b\\', b'', output, flags=re.S)
                    for line in output.splitlines():
                        offset = sum(int(n) for n in re.findall(rb'\x1b\[(\d+)C', line))
                        text = re.sub(rb'\x1b\[[0-9;?]*[A-Za-z]', b'', line).decode(errors='replace')
                        self.assertLessEqual(offset + len(text), columns, repr(text))
                    self.assertNotIn(b'(TM)', output)
                    self.assertNotIn(b'(R)', output)
