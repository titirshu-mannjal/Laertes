# Arch Linux — Mannjal's portable Hyprland desktop

This self-contained project includes the original **3 November 2026** desktop and the ASUS laptop updates captured on **6 December 2026**.
Read [the current laptop snapshot](docs/CURRENT-LAPTOP.md) and [hardware protection notes](docs/HARDWARE-SAFETY.md) before restoring.
It is tracked normally inside Laertes, so one clone includes the complete project; no nested Git repository or submodule setup is needed.

After installing Arch on the other laptop and cloning Laertes, tell the AI:

> Read `arch linux/AGENTS.md`, `arch linux/README.md`, and `arch linux/STATUS.md`.
> Apply this desktop setup to this laptop, including all the documented features.
> Inspect the target hardware and package versions first, adapt only the hardware/account/ABI details,
> preserve my files and authentication, and complete the verification checklist.
> Never ask for or copy my password; ask only for its character count if auto-submit is wanted.

Start with [the installation guide](docs/INSTALL.md). [Features](docs/FEATURES.md),
[shortcuts](docs/SHORTCUTS.md), [compatibility](docs/COMPATIBILITY.md),
[recovery](docs/RECOVERY.md), and [sources](docs/SOURCES.md) describe the complete setup.

## What comes with the project

- Final Hyprland Lua appearance, animations, window rules, all-app traffic-light titlebars and keyboard shortcuts.
- Top Waybar with open-app icons, two selectable bar arrangements, and corrected volume spacing.
- Matched SDDM startup login and GTKlock session lock: clock first, Space/Enter profile reveal,
  default minimalist avatar, tiny dots without a password box, Escape-to-clear, and optional automatic submission.
- Vicinae app search; Zunder Alt+Tab previews and Alt-release activation.
- Kitty translucency, fonts, faceted Arch logo, Fastfetch groups, 26-column logo, prompt spacing,
  and native Bash Ctrl+A selection followed by Backspace clearing.
- Wi-Fi, Bluetooth, audio, notifications, screenshot-and-copy, wallpaper selection and transitions.
- Nautilus default file manager; office/browser MIME choices; appearance settings and user services.
- Actual wallpapers, fonts with their license, SVG artwork, and complete local extension source code.
- Package/version inventories, explicit optional app lists, pinned upstream downloads and plugin source archives.
- Preview images and a record of source-laptop choices and the earlier customisation history.

User configuration templates live under `home/`. Paths and account names are replaced during rendering.
Native extensions are rebuilt for the target; the repository does not distribute this laptop's compiled `.so` files.
Account sign-ins, Wi-Fi credentials, browser profiles, SSH keys, AI/API tokens and work documents stay on their own machines.
The target CPU, GPU driver, display layout, battery name and password length must match the new laptop.

## Safe first look

```bash
cd ~/Laertes/'arch linux'
python3 scripts/restore.py plan
python3 scripts/fetch-tools.py
python3 scripts/restore.py render /tmp/arch-rice-preview --home "$HOME" --user "$USER"
```

These commands show the plan and render a preview without applying it to your desktop.
`--password-length 0` is the safe default: authenticate with Enter.
Use the **number only**, for example `--password-length 11`, to restore automatic submission.
Use the same count in both the user and system deployment commands.

## Visual reference

![Clock screen](previews/clock.png)

![Minimal avatar and password dots](previews/minimal-profile.png)

The GTKlock and SDDM screens use the same artwork and dimensions. Desktop screenshots and
actual private windows are deliberately absent. See STATUS.md for checks performed and remaining target-machine checks.
