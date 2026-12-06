# Current ASUS snapshot — 6 December 2026

This folder includes the previously uncommitted November desktop work plus the
live wallpaper, MIME associations and Settings preferences captured today.
It is a portable configuration archive, not a disk image or account backup.

Current DMI: ASUS TUF Gaming F15 **FX507ZE**, Intel i5-12450H, NVIDIA RTX 3050
Laptop GPU; BIOS FX507ZE.315 dated 2022-06-17. The earlier STATUS entries naming
FX517ZC are historical and do not describe today's DMI. Do not select firmware
or hardware limits from that older model name.

The running compositor is Hyprland 0.57.2, commit
`11cbc6c577b84ffb1edf4df3fc5b6128c3ae6947`; its live config reports no errors.
The existing Hyprbars pin list has not been expanded here: rebuild only against
a verified matching revision on the target, following COMPATIBILITY.md. The
helpers-only GTK/Readline build and mocks do not validate a new Hyprbars ABI.

## What changed since the original archive

- ASUS monitor/lid handling, display settings, centered portal file pickers,
  NVIDIA/display workarounds and native startup wallpaper integration.
- Refined opacity/animations, terminal layout, GTKlock and Wayland SDDM greeter.
- Native Laertes Settings source/launcher, saved preferences and Lua overrides.
- Chrome flags/launcher and registered WhatsApp web-app launcher/icon; Spotify
  Flatpak launcher. Browser accounts and WhatsApp registration must be recreated
  locally, following INSTALL.md.
- Held-modifier resize shortcuts, updated package lists and the update-all helper.
- Current selected wallpaper and blurred lock image, current file associations,
  and Intel thermal service installation documented in HARDWARE-SAFETY.md.

`manifests/current-asus/` records today's packages and Flatpak applications.
The original top-level package inventories remain historical AMD source data.
Neither inventory is a list to install blindly. The current files include
machine-specific packages and foreign packages requiring target/vendor review.

Only known desktop configuration paths were compared/copied. No browser profile,
Wi-Fi secret, API credential, application account database, SSH key, live AI
history or runtime cache was added. The existing Agent Environments STATUS
change is retained as a handoff note; no new agent account export was made.

## Checks performed

All 11 Python desktop restoration/layout/lid/wallpaper tests passed. GTKlock and
Readline helpers compiled, real Bash PTY checks passed, GTK mock checks passed,
and all three Qt mock greeter phases passed. These did not invoke PAM or lock
the live desktop. thermald is enabled/running without startup errors and its
package files verify. Performance profile/turbo/power ceilings were checked
before and after installation. Live Hyprland configuration reports no errors.

A fresh-laptop restore, actual login/lock cycle, reboot persistence, physical
electrical inspection and sustained thermal/performance tests remain unverified.
