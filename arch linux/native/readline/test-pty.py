import os
import pty
import select
import signal
import time

pid, fd = pty.fork()
if pid == 0:
    os.execve('/usr/bin/bash', ['bash', '--noprofile', '--norc', '-i'],
              {'PATH': '/usr/bin:/bin', 'TERM': 'xterm-256color', 'PS1': 'TEST> ', 'HISTFILE': '/dev/null', 'LANG': 'C.UTF-8'})

def until(token):
    data = b''
    deadline = time.monotonic() + 5
    while token not in data:
        assert time.monotonic() < deadline, repr(data)
        ready, _, _ = select.select([fd], [], [], 0.1)
        if ready:
            data += os.read(fd, 65536)
    return data

try:
    until(b'TEST> ')
    os.write(fd, b'source @HOME@/.local/share/mannjal-rice/readline/keys.bash\n')
    until(b'TEST> ')
    os.write(fd, b'printf FAIL\x01')
    highlighted = until(b'\x1b[7m')
    assert b'printf FAIL' in highlighted
    os.write(fd, b"\x7fprintf 'RESULT=<replacement>\\n'\n")
    until(b'\rRESULT=<replacement>')
    os.write(fd, b"printf 'RESULT=<abc>\\n'X\x7f\n")
    until(b'\rRESULT=<abc>')
    os.write(fd, b'printf FAIL\x01')
    until(b'\x1b[7m')
    os.write(fd, b"\x08printf 'RESULT=<new>\\n'\n")
    until(b'\rRESULT=<new>')
    print('Real Bash PTY: visible select-all, both Backspace codes, replacement after clearing, and ordinary Backspace passed.')
finally:
    os.kill(pid, signal.SIGTERM)
    os.close(fd)
    os.waitpid(pid, 0)
