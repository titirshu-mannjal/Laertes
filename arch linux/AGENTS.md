# Apply this desktop to a fresh Arch laptop

Read README.md, STATUS.md and docs/INSTALL.md, FEATURES.md, SHORTCUTS.md and COMPATIBILITY.md before changing the target.
The user wants the full final appearance and behaviour reproduced, including small details.

1. Treat this directory as the complete desktop setup project. The other Laertes folders are unrelated to desktop deployment.
   The organization checkout `/home/mannjal/odyssey-v2`, and any live organization source symlink, is protected;
   do not modify its files, permissions, Git state or remotes. A new laptop's local account/home can have a different name.
2. Inventory the new target: Arch status, UEFI boot, installed/running Hyprland versions,
   `/usr/include/hyprland/src/version.h`, GTKlock major, Bash/Readline, internal display, monitors,
   GPU drivers, battery and active display manager. Check official upstream instructions for current versions.
3. Review target files before overwrite; use the timestamped backup mechanism. Preserve user data and account authentication.
   Do not partition disks, remove Windows, change a password, weaken PAM, enable autologin or reboot as an implied part of applying dotfiles.
4. Install core packages and the two checksum-pinned tools, then build native extensions against target headers.
   Hyprbars must match the installed AND running compositor when activated. No copying `.so` files from another laptop.
   For an unknown version, select/review the official compatible plugin source and update vendor/native-versions.json.
   Port Lua/API syntax or the GTKlock module header if necessary while preserving FEATURES.md. Never bypass ABI guards.
5. Render templates using the real home and Unix username. Use hardware.lua for target monitors; the original topology is reference only.
   Adapt Waybar's battery adapter/output and internal display connector if needed. Keep its desktop position TOP.
6. Ask only for a character count if automatic password submission is requested. Never request, record, type or transmit the password.
   Keep Space-or-Enter profile reveal. Use native SDDM/GTKlock authentication. Length 0 disables only auto-submit.
   Apply the same selected length to SDDM and GTKlock. Keep the password box, placeholder and cursor invisible, with small masked dots.
7. Apply user settings as the normal target user and system SDDM files as root with the supplied installer.
   Use Hyprland/Wayland for the SDDM greeter; preserve the minimal pre-login config without user desktop commands. Enable SDDM for the next login without stopping the active display manager. Do not abruptly end the user's session.
   Respect official vendor/package licenses. Review AUR PKGBUILDs; use the optional app list after confirming the user's desired apps.
8. Use the clean shell snippet; do not copy the source laptop's `.bashrc`, environment files, service tokens,
   browser profiles, launcher history, accounts, NetworkManager connection secrets or AI/MCP credentials.
9. Complete docs/VERIFY.md. Show the user which checks actually passed; a preview is not a real PAM lock/unlock test.
   Arrange an attended real authentication check only when the user is ready. Keep a recovery TTY available.
10. Record target version/hardware adaptations and final checks in STATUS.md. Do not invent successful installation or runtime results.

Keep the existing implementation small. Use packaged services and provided scripts before adding more daemons.
Preserve all-app titlebar consistency, Alt+Tab previews, app icons in Waybar, Super+D remaining unbound,
Wi-Fi/Bluetooth menus, screenshot clipboard behaviour and the terminal's exact final layout.
