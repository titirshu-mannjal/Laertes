# Versions and hardware

The snapshot was captured on 2026-11-03. `manifests/packages-all.txt` is the exact installed package inventory.
The running compositor reported **Hyprland 0.56.2**, commit `efb50993780079460b0cbed1363e2166a2de1d9f`,
while the installed package/header had already advanced to **0.57.0-3**, commit `0aa6745f705f2c4b0a5004eb019ef76e5bbdb426`.
This is a real package/session transition, not a reason to copy an old shared object onto the new machine.

`vendor/native-versions.json` records two official source revisions:

- 0.56.2: plugin `7644cecdb947060682891a0db2a0cdc5c0b9e704`, matched by upstream's commit-pins manifest,
  previously compiled and loaded successfully in the running source session.
- 0.57.0 installed headers: plugin `d2427d4d15b36df40468f5a58bbd67cdba19835d` from the official main branch,
  compiled successfully against those headers. Its runtime remains to be checked on a matching session on the target.

Both small source archives are included with SHA256 values. The builder identifies the installed header commit
and rejects unknown versions. Upstream checks the loaded plugin ABI as well.

For another version: inspect the official Hyprland and hyprland-plugins revisions, obtain the matching source,
verify and record its digest in the version file, compile against the installed headers, and validate Lua API compatibility
and actual runtime decorations. Do not simply change an expected version number or disable an ABI guard.
Keep the full appearance, buttons and shortcuts when adapting a changed API.

GTKlock is **5.0.0**. The included module header is from gtklock-userinfo-module **v5.0.1**.
The extension advertises major 5; port/rebuild it after a major update. The original major-4 binary stopped working
when the installed locker upgraded; that binary is intentionally absent from the kit.
The Bash helper uses native Readline functions and must be rebuilt if Bash/Readline changes incompatibly.
Vicinae and Zunder release downloads are pinned for x86_64; other CPU architectures require their own official builds.

`reference/this-laptop-monitors.lua` preserves the source laptop's specific external monitor layout.
The portable default uses preferred modes with automatic placement. Configure `hardware.lua` after reading
`hyprctl monitors all`; check eDP/LVDS naming and lid behaviour. Check BAT0/BAT1 naming against Waybar configuration.
Choose target drivers/microcode independently. Preserve suspend/resume, scaling, fractional-DPI readability and keyboard layout.
Matching design can require font/scaling adjustment on a physically different screen; the layout and interactions are the reference.

The target SDDM greeter now uses its own minimal Hyprland/Wayland instance (`system/greeter-hyprland.lua`) through start-hyprland, with Qt Wayland/layer-shell and no greeter XWayland, desktop autostart or application bindings. The target rules match eDP-1 at 1080p144 and NVIDIA DP-3 at 1440p200; adapt both greeter and desktop hardware rules on another machine. SDDM 0.21 labels Wayland greeter mode experimental: a private nested preview does not prove a real seat/PAM login. Keep a recovery TTY and backup for attended verification. Arch packages still require xorg-server for SDDM and xorg-xwayland for Hyprland; these dependencies are not removed.

The desktop uses the packaged direct `start-hyprland` session through a root-owned session-entry symlink. Hyprland manages `hyprland-session.target` and the graphical session natively; its drop-in requests XDG desktop autostart. UWSM is retained for application scopes, but is no longer the desktop startup wrapper. This removes its measured startup polling delay; an actual login is still needed to assess the display handoff.
