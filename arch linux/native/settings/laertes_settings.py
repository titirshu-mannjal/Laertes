#!/usr/bin/python3
"""Native desktop controls, using the laptop's existing services and applications."""
import copy
import datetime
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import threading

import gi
gi.require_version('Gtk', '4.0')
gi.require_version('Adw', '1')
from gi.repository import Adw, Gdk, Gio, GLib, Gtk

HOME = Path.home()
CONFIG = HOME / '.config/laertes-settings'
PREFS = CONFIG / 'preferences.json'
OVERRIDE = HOME / '.config/hypr/settings-overrides.lua'
DEFAULTS = dict(animations=True, blur=True, rounding=18, active_opacity=0.96,
                inactive_opacity=0.92, repeat_rate=25, repeat_delay=600)


def command(*args):
    result = subprocess.run(args, text=True, capture_output=True, timeout=20)
    if result.returncode:
        raise RuntimeError((result.stderr or result.stdout or 'The change could not be applied.').strip()[-500:])
    return result.stdout.strip()


def atomic(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + '.tmp')
    temporary.write_text(text)
    temporary.replace(path)


def preferences():
    return {**DEFAULTS, **(json.loads(PREFS.read_text()) if PREFS.exists() else {})}


def checked(prefs):
    result = dict(prefs)
    for name in ['animations', 'blur']:
        if type(result[name]) is not bool:
            raise ValueError('Invalid switch value')
    for name, low, high in [('rounding', 0, 30), ('active_opacity', .7, 1),
                            ('inactive_opacity', .7, 1), ('repeat_rate', 15, 60), ('repeat_delay', 150, 1000)]:
        if not isinstance(result[name], (int, float)) or not low <= result[name] <= high:
            raise ValueError('Setting outside supported range: ' + name)
    return result


def lua(prefs):
    p = checked(prefs)
    boolean = lambda x: str(x).lower()
    return ("-- Managed by Settings.\nhl.config({\n"
            f" animations = {{ enabled = {boolean(p['animations'])} }},\n"
            f" decoration = {{ rounding = {int(p['rounding'])}, active_opacity = {p['active_opacity']}, "
            f"inactive_opacity = {p['inactive_opacity']}, blur = {{ enabled = {boolean(p['blur'])} }} }},\n"
            f" input = {{ repeat_rate = {int(p['repeat_rate'])}, repeat_delay = {int(p['repeat_delay'])} }},\n}})\n")


def save_preference(name, value):
    previous = preferences()
    new = checked({**previous, name: value})
    old_override = OVERRIDE.read_text() if OVERRIDE.exists() else lua(previous)
    atomic(OVERRIDE, lua(new))
    try:
        command('hyprctl', 'reload')
        errors = command('hyprctl', 'configerrors')
        if errors:
            raise RuntimeError(errors)
    except Exception:
        atomic(OVERRIDE, old_override)
        command('hyprctl', 'reload')
        raise
    atomic(PREFS, json.dumps(new, indent=2) + '\n')


def monitors():
    return json.loads(command('hyprctl', 'monitors', '-j'))


def monitor_options(items):
    result = {}
    for m in items:
        result[m['name']] = dict(mode=f"{m['width']}x{m['height']}@{m['refreshRate']:.5f}",
                                 scale=m['scale'], depth=10 if '2101010' in m['currentFormat'] else 8)
    return result


def monitor_lua(options):
    internal = next((n for n in options if n.startswith(('eDP', 'LVDS'))), next(iter(options)))
    ordered = [internal] + sorted(n for n in options if n != internal)
    lines, position = [], 0
    for name in ordered:
        p = options[name]
        if not re.fullmatch(r'[A-Za-z0-9_.:-]+', name) or not re.fullmatch(r'\d+x\d+@[\d.]+', p['mode']):
            raise ValueError('Invalid display selection')
        if p['depth'] not in [8, 10] or p['depth'] == 10 and name.startswith(('eDP', 'LVDS')):
            raise ValueError('Unsupported colour depth')
        if not .75 <= p['scale'] <= 2:
            raise ValueError('Unsupported scaling')
        lines.append('hl.monitor({ output = ' + json.dumps(name) + ', mode = ' + json.dumps(p['mode']) +
                     ', position = ' + json.dumps(f'{position}x0') + f", scale = {p['scale']}, bitdepth = {p['depth']}, cm = \"srgb\", vrr = 0 }})")
        position += round(int(p['mode'].split('x')[0]) / p['scale'])
    return internal, lines


def preview_monitors(options):
    _, lines = monitor_lua(options)
    command('hyprctl', 'eval', '\n'.join(lines))


def keep_monitors(options):
    internal, lines = monitor_lua(options)
    path = HOME / '.config/hypr/hardware.lua'
    backup = HOME / '.local/state/arch-rice-backups' / ('display-' + datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f'))
    backup.mkdir(parents=True)
    shutil.copy2(path, backup / 'hardware.lua')
    p = options[internal]
    text = ('-- Display preferences saved by Settings.\nreturn { internal_display = ' + json.dumps(internal) +
            ', internal_mode = ' + json.dumps(p['mode']) + f", internal_scale = {p['scale']},\n setup = function(hl)\n " +
            '\n '.join(lines) + '\n end,\n}\n')
    atomic(path, text)


def wallpaper(path):
    if path.suffix.lower() not in ['.png', '.jpg', '.jpeg', '.webp']:
        raise ValueError('Choose a PNG, JPEG or WebP image.')
    from importlib.machinery import SourceFileLoader
    library = HOME / 'Pictures/Wallpapers'
    library.mkdir(parents=True, exist_ok=True)
    dest = library / path.name
    if dest.exists() and dest.read_bytes() != path.read_bytes():
        dest = library / (path.stem + '-' + datetime.datetime.now().strftime('%Y%m%d-%H%M%S') + path.suffix)
    if dest.resolve() != path.resolve():
        shutil.copy2(path, dest)
    assets = HOME / '.local/share/mannjal-rice'
    backup = HOME / '.local/state/arch-rice-backups' / ('wallpaper-' + datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f'))
    backup.mkdir(parents=True)
    for name in ['current-wallpaper.png', 'lock-blurred.png']:
        shutil.copy2(assets / name, backup / name)
    helper = SourceFileLoader('desktop_appearance', str(HOME / '.local/bin/rice-appearance')).load_module()
    selection = iter(['Wallpaper', dest.name])
    helper.choose = lambda prompt, options: next(selection)
    helper.main()


class Settings(Adw.Application):
    def __init__(self):
        super().__init__(application_id='io.laertes.Settings', flags=Gio.ApplicationFlags.DEFAULT_FLAGS)
        self.connect('activate', self.activate)
        self.window = None
        self.preview = None

    def activate(self, app):
        if self.window:
            self.window.present()
            return
        Adw.StyleManager.get_default().set_color_scheme(Adw.ColorScheme.FORCE_DARK)
        self.window = Adw.ApplicationWindow(application=self, title='Settings', default_width=1020, default_height=740)
        self.window.add_css_class('settings-window')
        self.window.connect('close-request', self.closing)
        css = Gtk.CssProvider()
        css.load_from_string('''
            @define-color accent_bg_color #89b4fa;
            @define-color accent_fg_color #11111b;
            .settings-window { background: #11111b; }
            .settings-sidebar { background: #181825; border-right: 1px solid alpha(#cdd6f4,.08); padding: 12px 8px; }
            .settings-sidebar row { border-radius: 10px; padding: 12px; margin: 3px 0; }
            .settings-sidebar row:selected { background: alpha(#89b4fa,.16); color: #cdd6f4; }
            .hero { border-radius: 18px; padding: 22px; background: linear-gradient(120deg, alpha(#89b4fa,.14), alpha(#cba6f7,.10)); border: 1px solid alpha(#b4befe,.15); }
            .stat-value { font-size: 26px; font-weight: 700; }
            .settings-content { padding: 28px 32px; }
        ''')
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        self.toasts = Adw.ToastOverlay()
        self.window.set_content(self.toasts)
        outer = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        header = Adw.HeaderBar()
        header.set_title_widget(Adw.WindowTitle(title='Settings', subtitle='Your desktop, in one place'))
        refresh = Gtk.Button(icon_name='view-refresh-symbolic', tooltip_text='Refresh status')
        refresh.connect('clicked', lambda _: self.build_pages())
        header.pack_end(refresh)
        outer.append(header)
        body = Gtk.Box(vexpand=True)
        self.sidebar = Gtk.ListBox(selection_mode=Gtk.SelectionMode.SINGLE, width_request=204)
        self.sidebar.add_css_class('settings-sidebar')
        self.sidebar.connect('row-selected', self.navigate)
        body.append(self.sidebar)
        self.stack = Gtk.Stack(hexpand=True, vexpand=True, transition_type=Gtk.StackTransitionType.CROSSFADE, transition_duration=140)
        body.append(self.stack)
        outer.append(body)
        self.toasts.set_child(outer)
        sections = [('overview', 'Overview', 'preferences-system-symbolic'), ('appearance', 'Appearance', 'applications-graphics-symbolic'),
                    ('displays', 'Displays', 'video-display-symbolic'), ('sound', 'Sound', 'audio-volume-high-symbolic'),
                    ('connections', 'Connections', 'network-wireless-symbolic'), ('power', 'Power and ASUS', 'battery-good-symbolic'),
                    ('keyboard', 'Keyboard', 'input-keyboard-symbolic'), ('storage', 'Storage', 'drive-harddisk-symbolic'),
                    ('apps', 'Apps and updates', 'application-x-executable-symbolic')]
        for name, title, icon in sections:
            row = Gtk.ListBoxRow()
            row.page = name
            box = Gtk.Box(spacing=12)
            box.append(Gtk.Image(icon_name=icon))
            box.append(Gtk.Label(label=title, xalign=0))
            row.set_child(box)
            self.sidebar.append(row)
        self.build_pages()
        index = getattr(self, 'start_page', 0)
        self.sidebar.select_row(self.sidebar.get_row_at_index(index))
        self.window.present()

    def closing(self, window):
        if self.preview:
            previous, timer = self.preview
            GLib.source_remove(timer)
            try:
                preview_monitors(previous)
            except Exception as exc:
                print(exc, file=sys.stderr)
            self.preview = None
        self.window = None
        return False

    def navigate(self, sidebar, row):
        if row:
            self.stack.set_visible_child_name(row.page)

    def toast(self, text):
        self.toasts.add_toast(Adw.Toast(title=str(text)[:240], timeout=4))

    def job(self, action, success='Saved'):
        def work():
            try:
                action()
                message = success
            except Exception as exc:
                message = str(exc)
            GLib.idle_add(lambda: (self.toast(message), False)[1])
        threading.Thread(target=work, daemon=True).start()

    def launch(self, *args):
        try:
            subprocess.Popen(args, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError as exc:
            self.toast(exc)

    def page(self, name, title, description):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=24)
        box.add_css_class('settings-content')
        heading = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        label = Gtk.Label(label=title, xalign=0)
        label.add_css_class('title-1')
        heading.append(label)
        subtitle = Gtk.Label(label=description, xalign=0, wrap=True)
        subtitle.add_css_class('dim-label')
        heading.append(subtitle)
        box.append(heading)
        scroll = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER)
        scroll.set_child(box)
        self.stack.add_named(scroll, name)
        return box

    def group(self, page, title):
        group = Adw.PreferencesGroup(title=title)
        page.append(group)
        return group

    def row(self, group, title, subtitle='', action=None, button='Open', icon=None):
        row = Adw.ActionRow(title=title, subtitle=subtitle)
        if icon:
            row.add_prefix(Gtk.Image(icon_name=icon))
        if action:
            control = Gtk.Button(label=button, valign=Gtk.Align.CENTER)
            control.connect('clicked', lambda _: action())
            row.add_suffix(control)
            row.set_activatable_widget(control)
        group.add(row)
        return row

    def switch(self, group, title, value, callback, subtitle=''):
        row = Adw.SwitchRow(title=title, subtitle=subtitle, active=value)
        row.connect('notify::active', lambda r, _: callback(r.get_active()))
        group.add(row)
        return row

    def spin(self, group, title, value, low, high, step, callback, digits=0):
        row = Adw.SpinRow.new_with_range(low, high, step)
        row.set_title(title)
        row.set_digits(digits)
        row.set_value(value)
        row.connect('notify::value', lambda r, _: callback(r.get_value()))
        group.add(row)
        return row

    def combo(self, group, title, labels, selected, callback=None):
        row = Adw.ComboRow(title=title, model=Gtk.StringList.new(labels), selected=selected)
        if callback:
            row.connect('notify::selected', lambda r, _: callback(r.get_selected()))
        group.add(row)
        return row

    def setting(self, name, value):
        try:
            save_preference(name, value)
        except Exception as exc:
            self.toast(exc)

    def build_pages(self):
        if self.preview:
            self.toast('Keep or revert the current display preview first.')
            return
        selected = self.stack.get_visible_child_name() or 'overview'
        child = self.stack.get_first_child()
        while child:
            next_child = child.get_next_sibling()
            self.stack.remove(child)
            child = next_child
        for name in ['overview', 'appearance', 'displays', 'sound', 'connections', 'power', 'keyboard', 'storage', 'apps']:
            try:
                getattr(self, 'build_' + name)()
            except Exception as exc:
                page = self.stack.get_child_by_name(name)
                if page:
                    content = page.get_child()
                else:
                    content = self.page(name, name.title(), 'Status unavailable')
                content.append(Gtk.Label(label=str(exc), wrap=True))
                print(name + ': ' + str(exc), file=sys.stderr)
        self.stack.set_visible_child_name(selected)

    def build_overview(self):
        page = self.page('overview', 'Your desktop', 'Appearance, hardware and everyday controls.')
        hero = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        hero.add_css_class('hero')
        label = Gtk.Label(label='ASUS TUF Dash F15', xalign=0)
        label.add_css_class('title-2')
        hero.append(label)
        hero.append(Gtk.Label(label='Desktop settings and hardware status.', xalign=0))
        page.append(hero)
        group = self.group(page, 'At a glance')
        ms = monitors()
        self.row(group, 'Displays', ' · '.join(f"{m['name']}  {m['refreshRate']:.0f} Hz" for m in ms),
                 lambda: self.stack.set_visible_child_name('displays'), 'Manage', 'video-display-symbolic')
        self.row(group, 'Performance', command('powerprofilesctl', 'get').replace('-', ' ').title(),
                 lambda: self.stack.set_visible_child_name('power'), 'Manage', 'battery-good-symbolic')
        usage = shutil.disk_usage('/')
        self.row(group, 'Internal disk', f'{usage.used / 2**30:.1f} GB used · {usage.free / 2**30:.1f} GB free',
                 lambda: self.stack.set_visible_child_name('storage'), 'View', 'drive-harddisk-symbolic')
        self.row(group, 'Files', 'Your folders and internal disk', lambda: self.launch('nautilus', str(HOME)), 'Open', 'folder-symbolic')

    def build_appearance(self):
        page = self.page('appearance', 'Appearance', 'Soft glass, clear text, and subtle movement.')
        picture = Gtk.Picture.new_for_filename(str(HOME / '.local/share/mannjal-rice/current-wallpaper.png'))
        picture.set_content_fit(Gtk.ContentFit.COVER)
        picture.set_size_request(-1, 160)
        picture.set_can_shrink(True)
        page.append(picture)
        group = self.group(page, 'Make it yours')
        self.row(group, 'Wallpaper', 'Applied to the desktop, lock screen and login screen', self.choose_wallpaper, 'Choose image')
        self.row(group, 'Bar layout and quick controls', 'Floating Bubbles or Dynamic Island', lambda: self.launch(str(HOME / '.local/bin/rice-appearance')))
        p = preferences()
        group = self.group(page, 'Motion and glass')
        self.switch(group, 'Smooth window animations', p['animations'], lambda v: self.setting('animations', v), 'Short, gentle opening, closing and workspace transitions')
        self.switch(group, 'Background blur', p['blur'], lambda v: self.setting('blur', v))
        self.spin(group, 'Window corner rounding', p['rounding'], 0, 30, 2, lambda v: self.setting('rounding', int(v)))
        self.spin(group, 'Focused window opacity', p['active_opacity'] * 100, 70, 100, 2, lambda v: self.setting('active_opacity', round(v / 100, 2)))
        self.spin(group, 'Background window opacity', p['inactive_opacity'] * 100, 70, 100, 2, lambda v: self.setting('inactive_opacity', round(v / 100, 2)))

    def choose_wallpaper(self):
        dialog = Gtk.FileDialog(title='Choose a wallpaper')
        def chosen(dialog, result):
            try:
                file = dialog.open_finish(result)
                if file and file.get_path():
                    self.job(lambda: wallpaper(Path(file.get_path())), 'Wallpaper updated on desktop and lock screen')
            except GLib.Error:
                pass
        dialog.open(self.window, None, chosen)

    def build_displays(self):
        page = self.page('displays', 'Displays', 'Keep your picture sharp. Changes are previewed before saving.')
        current = monitors()
        options = monitor_options(current)
        for m in current:
            name = m['name']
            group = self.group(page, m.get('description', name))
            self.row(group, name, f"{m['width']} × {m['height']} · {m['refreshRate']:.0f} Hz · {options[name]['depth']}-bit colour")
            modes = m['availableModes']
            selected = next((i for i, mode in enumerate(modes) if mode.startswith(f"{m['width']}x{m['height']}@") and abs(float(mode.split('@')[1].replace('Hz', '')) - m['refreshRate']) < .2), 0)
            mode_row = self.combo(group, 'Resolution and refresh rate', [v.replace('x', ' × ').replace('@', ' · ') for v in modes], selected)
            scale_row = self.combo(group, 'Scale', ['100%', '125%', '150%', '175%', '200%'], min(range(5), key=lambda i: abs(1 + i * .25 - m['scale'])))
            depths = [8] if name.startswith(('eDP', 'LVDS')) else [8, 10]
            depth_row = self.combo(group, 'Colour depth', [f'{v}-bit' for v in depths], depths.index(options[name]['depth']))
            def apply(n=name, modes=modes, mode=mode_row, scale=scale_row, depth=depth_row, depths=depths):
                new = monitor_options(monitors())
                new[n] = dict(mode=modes[mode.get_selected()].replace('Hz', ''), scale=1 + scale.get_selected() * .25, depth=depths[depth.get_selected()])
                self.confirm_displays(new)
            self.row(group, 'Preview changes', 'Automatically reverts after 15 seconds unless you keep them', apply, 'Apply')

    def confirm_displays(self, options):
        previous = monitor_options(monitors())
        try:
            preview_monitors(options)
        except Exception as exc:
            preview_monitors(previous)
            self.toast(exc)
            return
        dialog = Adw.MessageDialog(transient_for=self.window, modal=True, heading='Keep these display settings?', body='Your previous settings will return in 15 seconds.')
        dialog.add_response('revert', 'Revert')
        dialog.add_response('keep', 'Keep changes')
        dialog.set_response_appearance('keep', Adw.ResponseAppearance.SUGGESTED)
        dialog.set_close_response('revert')
        remaining = [15]
        def tick():
            remaining[0] -= 1
            dialog.set_body(f'Your previous settings will return in {remaining[0]} seconds.')
            if remaining[0] <= 0:
                self.preview = None
                preview_monitors(previous)
                dialog.close()
                self.build_pages()
                return False
            return True
        timer = GLib.timeout_add_seconds(1, tick)
        self.preview = (previous, timer)
        def response(dialog, answer):
            if not self.preview:
                return
            self.preview = None
            GLib.source_remove(timer)
            try:
                if answer == 'keep':
                    keep_monitors(options)
                    self.toast('Display settings saved')
                else:
                    preview_monitors(previous)
                self.build_pages()
            except Exception as exc:
                preview_monitors(previous)
                self.toast(exc)
        dialog.connect('response', response)
        dialog.present()

    def build_sound(self):
        page = self.page('sound', 'Sound', 'Choose where your audio plays.')
        group = self.group(page, 'Output')
        sinks = json.loads(command('pactl', '--format=json', 'list', 'sinks'))
        default = command('pactl', 'get-default-sink')
        chosen = next((i for i, s in enumerate(sinks) if s['name'] == default), 0)
        def select(index):
            sink = sinks[index]['name']
            command('pactl', 'set-default-sink', sink)
            for stream in json.loads(command('pactl', '--format=json', 'list', 'sink-inputs')):
                command('pactl', 'move-sink-input', str(stream['index']), sink)
        self.combo(group, 'Output device', [s['description'] for s in sinks], chosen, lambda i: self.job(lambda: select(i), 'Audio output updated'))
        selected = sinks[chosen]
        volume = int(next(iter(selected['volume'].values()))['value_percent'].strip('%'))
        self.spin(group, 'Volume', min(volume, 100), 0, 100, 5, lambda v: self.job(lambda: command('pactl', 'set-sink-volume', '@DEFAULT_SINK@', f'{int(v)}%'), 'Volume changed'))
        self.switch(group, 'Mute output', selected['mute'], lambda v: self.job(lambda: command('pactl', 'set-sink-mute', '@DEFAULT_SINK@', str(int(v)))))
        self.row(group, 'Per-app volume and microphone', 'Manage playback, recording and audio profiles', lambda: self.launch('pavucontrol'))

    def build_connections(self):
        page = self.page('connections', 'Connections', 'Your network and nearby devices.')
        group = self.group(page, 'Wi-Fi')
        self.switch(group, 'Wi-Fi', command('nmcli', 'radio', 'wifi') == 'enabled', lambda v: self.job(lambda: command('nmcli', 'radio', 'wifi', 'on' if v else 'off')))
        self.row(group, 'Join a network', 'Find nearby Wi-Fi networks', lambda: self.launch('networkmanager_dmenu'), 'Connect')
        self.row(group, 'Saved networks and Ethernet', 'Connection details, profiles and VPN', lambda: self.launch('nm-connection-editor'))
        group = self.group(page, 'Bluetooth')
        powered = 'Powered: yes' in command('bluetoothctl', 'show')
        self.switch(group, 'Bluetooth', powered, lambda v: self.job(lambda: command('bluetoothctl', 'power', 'on' if v else 'off')))
        self.row(group, 'Devices', 'Pair speakers, headphones and accessories', lambda: self.launch('blueman-manager'), 'Manage')

    def build_power(self):
        page = self.page('power', 'Power and ASUS controls', 'Choose your balance of speed, temperature and battery life.')
        group = self.group(page, 'Power profile')
        profiles = ['power-saver', 'balanced', 'performance']
        current = command('powerprofilesctl', 'get')
        def change(index):
            names = ['Quiet', 'Balanced', 'Performance']
            command('asusctl', 'profile', 'set', '-a', names[index])
            command('asusctl', 'profile', 'set', '-b', names[index])
            command('powerprofilesctl', 'set', profiles[index])
        self.combo(group, 'Performance mode', ['Power saver', 'Balanced', 'Performance'], profiles.index(current), lambda i: self.job(lambda: change(i), 'Power profile saved for AC and battery'))
        self.row(group, 'ASUS TUF controls', 'Keyboard lighting, fan profiles and supported GPU controls', lambda: self.launch('rog-control-center'))
        self.row(group, 'Battery', next((p.read_text().strip() + '%' for p in Path('/sys/class/power_supply').glob('BAT*/capacity')), 'Not available'))

    def build_keyboard(self):
        page = self.page('keyboard', 'Keyboard and shortcuts', 'A quieter terminal. Familiar controls.')
        group = self.group(page, 'Typing')
        p = preferences()
        self.spin(group, 'Key repeat speed', p['repeat_rate'], 15, 60, 1, lambda v: self.setting('repeat_rate', int(v)))
        self.spin(group, 'Key repeat delay · milliseconds', p['repeat_delay'], 150, 1000, 50, lambda v: self.setting('repeat_delay', int(v)))
        self.row(group, 'Terminal cursor effects', 'White cursor trails and visual-bell flashes are disabled')
        group = self.group(page, 'Everyday shortcuts')
        for name, keys in [('Settings', 'Super + ,'), ('Terminal', 'Super + Enter'), ('Files', 'Super + M'), ('Close window', 'Super + Shift + Q'), ('Fullscreen', 'Super + F'), ('Window switcher', 'Alt + Tab'), ('Lock screen', 'Super + Ctrl + L'), ('Appearance menu', 'Super + Ctrl + A')]:
            self.row(group, name, keys)

    def build_storage(self):
        page = self.page('storage', 'Internal disk', 'Space used and available on your internal SSD.')
        usage = shutil.disk_usage('/')
        hero = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        hero.add_css_class('hero')
        label = Gtk.Label(label=f'{usage.free / 2**30:.1f} GB available', xalign=0)
        label.add_css_class('stat-value')
        hero.append(label)
        hero.append(Gtk.Label(label=f'{usage.used / 2**30:.1f} GB used of {usage.total / 2**30:.1f} GB', xalign=0))
        hero.append(Gtk.ProgressBar(fraction=usage.used / usage.total))
        page.append(hero)
        group = self.group(page, 'Browse your files')
        self.row(group, 'Internal Disk', 'The main disk, mounted at /', lambda: self.launch('nautilus', '/'), 'Open', 'drive-harddisk-symbolic')
        self.row(group, 'Home', 'Your personal documents, downloads and projects', lambda: self.launch('nautilus', str(HOME)), 'Open', 'user-home-symbolic')
        self.row(group, 'Downloads', 'Installers and downloaded files', lambda: self.launch('nautilus', str(HOME / 'Downloads')), 'Open', 'folder-download-symbolic')

    def build_apps(self):
        page = self.page('apps', 'Apps and updates', 'Your everyday tools, ready to open.')
        group = self.group(page, 'Applications')
        apps = [('Google Chrome', 'google-chrome', ['google-chrome-stable']), ('Firefox', 'firefox', ['firefox']),
                ('Claude', 'claude-desktop', ['claude-desktop']), ('ChatGPT', 'chatgpt', ['chatgpt']),
                ('Notion', 'notion', ['notion-app']), ('Granola', 'granola-wine', ['granola']),
                ('Visual Studio Code', 'vscode', ['code']), ('Slack', 'slack', ['slack'])]
        for name, icon, args in apps:
            exists = shutil.which(args[0]) or (HOME / '.local/bin' / args[0]).exists()
            if exists:
                self.row(group, name, '', lambda a=args: self.launch(*a), 'Open', icon)
        group = self.group(page, 'Keep things fresh')
        self.row(group, 'System updates', 'Check Arch packages and configured update repositories', self.updates, 'Check')

    def updates(self):
        self.launch('kitty', '--title', 'System updates', '/bin/bash', '-c',
                    'sudo pacman -Syu; read -r -p "Press Enter to close. "')


if __name__ == '__main__':
    if sys.argv[1:] == ['--check-backend']:
        for name, value in [('animations', 'yes'), ('active_opacity', 2), ('rounding', -1)]:
            try:
                checked({**DEFAULTS, name: value})
            except ValueError:
                pass
            else:
                raise AssertionError('Invalid preference accepted')
        assert 'enabled = true' in lua(DEFAULTS)
        monitor_lua({'eDP-1': dict(mode='1920x1080@144', scale=1.5, depth=8),
                     'DP-1': dict(mode='2560x1440@200', scale=1, depth=10)})
        print('Preference validation and display configuration checks passed.')
    else:
        import argparse
        parser = argparse.ArgumentParser(description=__doc__)
        pages = ['overview', 'appearance', 'displays', 'sound', 'connections', 'power', 'keyboard', 'storage', 'apps']
        parser.add_argument('--page', choices=pages, default='overview')
        args = parser.parse_args()
        app = Settings()
        app.start_page = pages.index(args.page)
        app.run([sys.argv[0]])
