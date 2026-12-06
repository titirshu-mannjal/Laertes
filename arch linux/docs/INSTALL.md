# Installation from a fresh Arch system

## 1. Install and boot Arch

Install Arch using the current official [installation guide](https://wiki.archlinux.org/title/Installation_guide)
or the official `archinstall` installer. Decide whether to replace Windows or dual boot before any disk operation;
retain backups and any disk-encryption recovery information separately.
Complete a bootable base system, correct timezone/locale, networking, firmware, a normal account with sudo,
and the appropriate CPU microcode/GPU drivers for the new laptop. The source laptop uses integrated AMD graphics;
that choice is not a requirement for an Intel or NVIDIA laptop. Disk names, boot entries, encryption and Windows partitions
must be determined on the target rather than copied from this project.

This project begins after Arch can boot and the target account can log in. The package inventories document the
source's final installed state; install the desktop core first and use optional inventories to restore work tools deliberately.

## 2. Clone Laertes and install the desktop core

Authenticate with GitHub on the new machine using the user's own interactive login:

```bash
gh repo clone titirshu-mannjal/Laertes
cd ~/Laertes/'arch linux'
mapfile -t rice_packages < packages/core.txt
sudo pacman -Syu --needed "${rice_packages[@]}"
sudo systemctl enable --now NetworkManager.service bluetooth.service
```

If `gh` is unavailable, install it (`sudo pacman -S --needed github-cli git`) first,
or use `git clone` with the user's chosen Git authentication method.
Package names evolve on Arch; the applying AI must check renamed or unavailable packages against official sources.
Avoid partial upgrades. Never blindly reinstall packages-official-explicit.txt or all versions from packages-all.txt:
those include this machine's kernel, driver, development and unrelated application choices.

## 3. Establish a Hyprland session

Use the packaged direct Hyprland session (`/usr/bin/start-hyprland`). System deployment selects that vendor entry through a root-owned session symlink; Hyprland manages its native graphical-session target. UWSM is retained for application scopes, not as a desktop startup wrapper. Check the target's packaged entries in `/usr/share/wayland-sessions/`. Use a basic terminal in the target session for the following user commands.

## 4. Download and build

```bash
python3 scripts/fetch-tools.py           # review pinned versions/URLs/checksums
python3 scripts/fetch-tools.py --apply
python3 scripts/build-native.py --output "$HOME/.cache/arch-rice-native"
```

Vicinae 0.29.2 and Zunder 0.3.6 are installed under `~/.local/opt/` and linked from `~/.local/bin/`.
Put `~/.local/bin` on the account's PATH if it is absent. Binds and services use absolute rendered paths.
Do not run Zunder's full `setup` wizard: the supplied configuration intentionally keeps Vicinae as the Apps launcher.

The native builder checks GTKlock major 5 and the installed Hyprland header commit, then compiles the lock extension,
Bash selection extension and appropriate pinned Hyprbars source. Unknown versions stop with instructions;
resolve them using COMPATIBILITY.md before applying the configuration.

## 5. Render and deploy user settings

Use the actual total password character count only if automatic submission is desired. This is a numeric count,
not the password. For example, replace `11` below with the target's confirmed count; omit the argument for manual Enter.

```bash
python3 scripts/restore.py render /tmp/my-arch-preview --home "$HOME" --user "$USER" --password-length 11
python3 scripts/restore.py user --native-build "$HOME/.cache/arch-rice-native" --password-length 11
```

Review the render and configure `~/.config/hypr/hardware.lua` for the target connector/layout.
The installer saves replaced files under `~/.local/state/arch-rice-backups/`, appends the clean Bash feature snippet,
loads the captured appearance preferences and registers services. It does not sign in to applications.
On a machine that already has custom shell startup, review/merge existing Fastfetch and key-binding calls to prevent double startup.

The default user installer enables services for the next graphical session. `--activate` can restart them and reload Hyprland,
but requires that the running compositor match the compiled plugin. First log into the installed compositor after package upgrades.

## 6. Install matched startup login

```bash
sudo python3 scripts/restore.py system --home "$HOME" --user "$USER" --password-length 11  # show plan
sudo python3 scripts/restore.py system --apply --home "$HOME" --user "$USER" --password-length 11
```

The root installer copies the theme into `/usr/share/sddm/themes/mannjal-quiet-glass`, creates public artwork under
`/var/lib/mannjal-rice-wallpapers`, installs `/etc/sddm.conf.d/90-mannjal-rice.conf` and the isolated `/etc/sddm/greeter-hyprland.lua`, and enables SDDM with a Hyprland/Wayland login screen for the next login.
Existing system files are backed up under `/var/lib/arch-rice-backups/`. It does not stop the active display manager.
Leave packaged `/etc/pam.d/gtklock` and `hyprlock` in place; no passwords or authentication bypasses are deployed.
The user's wallpaper picker updates the public images, while QML theme code stays root-owned.

## 7. Optional apps and account setup

- `packages/optional-official-apps.txt`: office/browser/Flatpak tools.
- `packages/optional-aur-apps.txt`: source-machine vendor apps. Review their official/AUR installation instructions.
- `manifests/packages-*.txt`: complete final source package inventories and versions.
- `manifests/flatpak-apps.txt`: source Flatpak apps. Choose one Slack installation to avoid duplicate launchers.
- Native Claude desktop is the retained launcher. Do not also install a Chrome Claude web-app shortcut under the same name.
- Current source still has Dolphin installed, although Nautilus is the default. Reproducing that leftover is unnecessary.
- Codex, Claude Code, OpenClaw, MCP connections, browser sign-ins, mail and cloud accounts need fresh user authentication.
  Restore those deliberately from their vendors; do not copy runtime databases or historical agent backups into active settings.

Follow VERIFY.md before calling the migration complete.

Target messaging client: **WhatsApp** is an installed Chrome web app in a separate local browser profile. On a fresh target, open `google-chrome-stable --user-data-dir="$HOME/.local/share/laertes-webapps/whatsapp" --no-first-run https://web.whatsapp.com/`, then use Chrome → Cast, save, and share → Install WhatsApp Web. The supplied launcher uses app ID `hnpfjngllnobngcgfapefoaidbinmjnm`; registration must exist before it can launch. Native Wayland, a normal tiled main window and Chrome’s real app toolbar give the download bubble a valid anchor. Do not restore the old raw `--app=URL` shortcut. Phone linking remains local to the target account. Official ChatGPT uses OpenAI’s signed Arch installer documented at https://learn.chatgpt.com/docs/linux/linux-app; never replace it with an unrelated wrapper under the same launcher name.

## Ongoing updates

Install the reviewed `paru-bin` optional AUR helper, then run `update-all` as the normal user (without sudo). The supplied small command runs `paru -Syu` for configured repositories and installed AUR packages, followed by user and system Flatpak updates. Review AUR recipe changes when prompted. It stops at the first failure. `sudo pacman -Syu` continues to update configured repositories only; it is not overridden or wrapped in a transaction hook.

Claude Desktop follows the `claude-desktop` AUR package, retaining its Wayland launcher and Cowork compatibility links. Codex CLI follows Arch extra; ChatGPT desktop follows the configured signed OpenAI repository. Spotify follows Flatpak. Availability depends on each repository or maintainer; locally newer versions are not downgraded. Bundled pinned tools such as Vicinae, Zunder and locally compiled Hyprbars are outside these package managers and still need the documented version/ABI review.

## Hardware thermal protection

Read [HARDWARE-SAFETY.md](HARDWARE-SAFETY.md) before enabling thermald on a supported Intel target. Preserve the selected performance profile and factory limits; do not apply this ASUS hardware policy to other models. Current package inventories are in `manifests/current-asus/`; the original inventories are historical.
