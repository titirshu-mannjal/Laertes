#!/usr/bin/env python3
"""Render, back up, and deploy the portable desktop without copying account secrets."""
import argparse
import datetime
import json
import os
from pathlib import Path
import pwd
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def identity(home, user):
    home = str(Path(home).expanduser().absolute())
    if not re.fullmatch(r'/[A-Za-z0-9_./-]+', home) or not re.fullmatch(r'[a-z_][a-z0-9_-]*', user):
        raise ValueError('Use a standard absolute Linux home path and Unix username.')
    return home, user


def render(destination, home, user, password_length):
    if password_length < 0 or password_length > 256:
        raise ValueError('Password length must be 0 (manual Enter) or 1–256; never supply the password.')
    home, user = identity(home, user)
    destination = Path(destination)
    if destination.exists() and any(destination.iterdir()):
        raise ValueError('Render destination must be empty.')
    for section in ['home', 'native', 'system']:
        for source in (ROOT / section).rglob('*'):
            if not source.is_file():
                continue
            target = destination / source.relative_to(ROOT)
            target.parent.mkdir(parents=True, exist_ok=True)
            raw = source.read_bytes()
            if b'\0' not in raw:
                try:
                    text = raw.decode('utf-8')
                except UnicodeDecodeError:
                    pass
                else:
                    raw = (text.replace('@HOME@', home).replace('@USER@', user)
                           .replace('@PASSWORD_LENGTH@', str(password_length))).encode()
            target.write_bytes(raw)
            target.chmod(0o755 if section == 'home' and '.local/bin' in str(target) else 0o644)
    # The two native helpers are built locally, but their source and key bindings travel with the setup.
    for name, source in [('autosubmit', 'gtklock'), ('readline', 'readline'), ('settings', 'settings')]:
        shutil.copytree(destination / 'native' / source,
                        destination / 'home/.local/share/mannjal-rice' / name, dirs_exist_ok=True)
    return destination


def backup_file(path, backup, base):
    if path.exists() or path.is_symlink():
        target = backup / path.relative_to(base)
        target.parent.mkdir(parents=True, exist_ok=True)
        if path.is_symlink():
            target.symlink_to(os.readlink(path))
        else:
            shutil.copy2(path, target)


def installed_commit():
    header = Path('/usr/include/hyprland/src/version.h').read_text()
    return re.search(r'#define\s+GIT_COMMIT_HASH\s+"([a-f0-9]+)"', header).group(1)


def apply_user(args):
    home, user = identity(args.home, args.user)
    if os.geteuid() == 0 or pwd.getpwuid(os.getuid()).pw_name != user or Path(home) != Path.home():
        raise ValueError('Run user deployment as the target account, for its own home; do not use sudo.')
    build = Path(args.native_build).resolve()
    metadata = json.loads((build / 'built-for.json').read_text())
    if metadata['hyprland_commit'] != installed_commit() or not metadata['hyprbars']:
        raise ValueError('Native build must include Hyprbars built for the installed Hyprland headers.')
    for command in ['kitty', 'fastfetch', 'gtklock', 'hyprlock', 'nautilus', 'waybar', 'awww', 'rofi', 'gm', 'networkmanager_dmenu', 'blueman-manager', 'swaync', 'grim', 'slurp', 'wl-copy']:
        if not shutil.which(command):
            raise ValueError('Missing dependency: ' + command + '; install packages/core.txt first.')
    for command in ['vicinae', 'zunder']:
        if not (Path(home) / '.local/bin' / command).exists() and not shutil.which(command):
            raise ValueError('Missing external tool: ' + command + '; run fetch-tools.py first.')
    if args.activate:
        live = json.loads(subprocess.check_output(['hyprctl', 'version', '-j'], text=True))
        if live['commit'] != metadata['hyprland_commit']:
            raise ValueError('Running compositor differs from installed headers. Log into the matching version before activation.')
    backup = Path(home) / '.local/state/arch-rice-backups' / datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')
    with tempfile.TemporaryDirectory() as tmp:
        rendered = render(Path(tmp), home, user, args.password_length)
        for source in (rendered / 'home').rglob('*'):
            if not source.is_file():
                continue
            target = Path(home) / source.relative_to(rendered / 'home')
            backup_file(target, backup, Path(home))
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        for directory, name in [('autosubmit', 'autosubmit.so'), ('readline', 'select-all.so'), ('hyprbars', 'hyprbars.so')]:
            target = Path(home) / '.local/share/mannjal-rice' / directory / name
            backup_file(target, backup, Path(home))
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(build / directory / name, target)
        bashrc = Path(home) / '.bashrc'
        backup_file(bashrc, backup, Path(home))
        line = 'source "$HOME/.config/bash/rice.bash"'
        old = bashrc.read_text() if bashrc.exists() else ''
        if line not in old:
            with bashrc.open('a') as output:
                output.write('\n# Portable Arch desktop terminal features.\n' + line + '\n')
    for directory in ['Pictures/Wallpapers', 'Pictures/Screenshots']:
        (Path(home) / directory).mkdir(parents=True, exist_ok=True)
    subprocess.run(['fc-cache', '-f'], check=True)
    obsolete_app = Path(home) / '.local/share/applications/whatsapp.desktop'
    backup_file(obsolete_app, backup, Path(home))
    obsolete_app.unlink(missing_ok=True)
    subprocess.run(['update-desktop-database', str(Path(home) / '.local/share/applications')], check=True)
    subprocess.run(['xdg-mime', 'default', 'org.gnome.Nautilus.desktop', 'inode/directory'], check=True)
    for schema, values in json.loads((ROOT / 'manifests/desktop-settings.json').read_text()).items():
        for key, value in values.items():
            subprocess.run(['gsettings', 'set', schema, key, value], check=True)
    obsolete = Path(home) / '.config/systemd/user/waybar.service.d/10-wallpaper.conf'
    backup_file(obsolete, backup, Path(home))
    obsolete.unlink(missing_ok=True)
    subprocess.run(['systemctl', '--user', 'daemon-reload'], check=True)
    subprocess.run(['systemctl', '--user', 'disable', 'rice-wallpaper.service'], check=True)
    subprocess.run(['systemctl', '--user', 'mask', 'mako.service'], check=True)
    services = ['hypridle.service', 'hyprpolkitagent.service', 'blueman-applet.service', 'swaync.service', 'waybar.service', 'vicinae.service', 'zunder.service']
    subprocess.run(['systemctl', '--user', 'enable', *services], check=True)
    if args.activate:
        subprocess.run(['systemctl', '--user', 'restart', *services], check=True)
        subprocess.run(['hyprctl', 'reload'], check=True)
    print('User deployment complete. Backup:', backup)
    print('Install the SDDM theme separately with the system subcommand. Log in again to activate a new session.')


def apply_system(args):
    if not args.apply:
        print('Plan: install the root-owned SDDM theme, public artwork, native startup wallpaper and update hook; enable SDDM for next boot.')
        print('No PAM changes, autologin, disk operations, user creation, or current-session restart.')
        return
    if os.geteuid() != 0:
        raise ValueError('Use sudo for system --apply, and explicitly supply --user and --home.')
    home, user = identity(args.home, args.user)
    account = pwd.getpwnam(user)
    if account.pw_dir != home:
        raise ValueError('Target home does not match the account database.')
    for path in ['/etc/pam.d/gtklock', '/etc/pam.d/hyprlock', '/usr/bin/sddm', '/usr/bin/start-hyprland', '/usr/share/wayland-sessions/hyprland.desktop']:
        if not Path(path).exists():
            raise ValueError('Install the packages first: missing ' + path)
    backup = Path('/var/lib/arch-rice-backups') / datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')
    config = Path('/etc/sddm.conf.d/90-mannjal-rice.conf')
    backup_file(config, backup, Path('/'))
    theme = Path('/usr/share/sddm/themes/mannjal-quiet-glass')
    public = Path('/var/lib/mannjal-rice-wallpapers')
    public.mkdir(exist_ok=True, mode=0o755)
    os.chown(public, account.pw_uid, account.pw_gid)
    public.chmod(0o755)
    with tempfile.TemporaryDirectory() as tmp:
        staged = render(Path(tmp), home, user, args.password_length)
        for source in (staged / 'system/sddm-theme').rglob('*'):
            if source.is_file():
                target = theme / source.relative_to(staged / 'system/sddm-theme')
                backup_file(target, backup, Path('/'))
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(source, target)
                target.chmod(0o644)
        greeter = Path('/etc/sddm/greeter-hyprland.lua')
        backup_file(greeter, backup, Path('/'))
        greeter.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(staged / 'system/greeter-hyprland.lua', greeter)
        greeter.chmod(0o644)
        entry = Path('/usr/local/share/laertes-wayland-sessions/hyprland.desktop')
        backup_file(entry, backup, Path('/'))
        entry.parent.mkdir(parents=True, exist_ok=True)
        entry.unlink(missing_ok=True)
        entry.symlink_to('/usr/share/wayland-sessions/hyprland.desktop')
        config.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(staged / 'system/sddm.conf', config)
        config.chmod(0o644)
    for name in ['current-wallpaper.png', 'lock-blurred.png']:
        target = public / name
        backup_file(target, backup, Path('/'))
        shutil.copy2(Path(home) / '.local/share/mannjal-rice' / name, target)
        os.chown(target, account.pw_uid, account.pw_gid)
        target.chmod(0o644)
    for name, target in [('wallpaper.png', 'current-wallpaper.png'), ('blurred.png', 'lock-blurred.png')]:
        link = theme / 'Assets' / name
        if link.exists() or link.is_symlink():
            backup_file(link, backup, Path('/'))
            link.unlink()
        link.symlink_to(public / target)
    native = ROOT / 'system/native-wallpaper'
    for name, target, mode in [
        ('laertes-native-wallpaper', Path('/usr/local/libexec/laertes-native-wallpaper'), 0o755),
        ('95-laertes-native-wallpaper.hook', Path('/etc/pacman.d/hooks/95-laertes-native-wallpaper.hook'), 0o644),
    ]:
        backup_file(target, backup, Path('/'))
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(native / name, target)
        target.chmod(mode)
    backup_file(Path('/usr/share/hypr/wall2.png'), backup, Path('/'))
    subprocess.run(['/usr/local/libexec/laertes-native-wallpaper'], check=True)
    subprocess.run(['systemctl', 'enable', '--force', 'sddm.service'], check=True)
    print('Startup theme installed for next login. Backup:', backup)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='action', required=True)
    sub.add_parser('plan')
    for action in ['render', 'user', 'system']:
        p = sub.add_parser(action)
        p.add_argument('--home', default=str(Path.home()))
        p.add_argument('--user', default=pwd.getpwuid(os.getuid()).pw_name)
        p.add_argument('--password-length', type=int, default=0)
        if action == 'render':
            p.add_argument('destination')
        elif action == 'user':
            p.add_argument('--native-build', required=True)
            p.add_argument('--activate', action='store_true')
        else:
            p.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    try:
        if args.action == 'render':
            print('Rendered:', render(Path(args.destination), args.home, args.user, args.password_length))
        elif args.action == 'user':
            apply_user(args)
        elif args.action == 'system':
            apply_system(args)
        else:
            print('Read README.md and AGENTS.md first. Install packages, fetch tools, build native helpers, then deploy user configs and the SDDM theme.')
            print('Default password length 0 requires Enter to submit; use only the length number to enable automatic submission.')
            print('All user/system replacements are backed up. Monitor topology is configured in ~/.config/hypr/hardware.lua.')
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, str(error) + '\n')


if __name__ == '__main__':
    main()
