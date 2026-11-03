# Portable Arch desktop handoff

Captured: 2026-11-03. Scope: final appearance, shortcuts, local helpers, packages, assets and restoration instructions.

## Completed

- Portable home templates for Hyprland, GTKlock, Waybar, Kitty, Fastfetch, SwayNC, Vicinae, Zunder, Rofi,
  NetworkManager-dmenu, GTK appearance, MIME defaults and required user systemd services.
- Source-laptop monitor/workspace topology retained as reference; target defaults use automatic placement and hardware.lua.
- Matched custom SDDM theme with Enter-only profile reveal, default silhouette and small dots.
- Final current wallpaper, wallpaper collection with source links, fonts with OFL, faceted logo and previews.
- Sources/tests for GTKlock-5 Enter gating + auto-submit and native Bash/Readline selection.
- Two checksum-pinned official Hyprbars source archives for source-running 0.56.2 and source-installed 0.57.0 headers.
- Package inventories and deliberate core/optional lists; checksum-pinned external tool download/install script.
- User/system render/deploy scripts, timestamped backups, recovery instructions and AI application guide.

## Validation on source machine

- Six portable rendering/backup/checksum tests passed, including a different account/home, manual-submit mode,
  preservation of an occupied render destination, invalid identity/count rejection and binary wallpaper integrity.
- All three native extensions compiled against installed headers; build metadata records Hyprland commit
  `0aa6745f705f2c4b0a5004eb019ef76e5bbdb426` and GTKlock 5.0.0.
- Hyprland 0.57 config verification of the rendered portable Lua: `config ok`.
- Real Bash PTY selection/highlighting and both Backspace codes passed; ordinary Backspace and native undo/Unicode cases passed.
- GTK Enter-only reveal, Escape clearing, removal of native activity-to-reveal handlers and auto-submit conditions passed without PAM.
- Qt greeter mock: 3 test phases passed, covering key/mouse gating, reveal/clear, timed submission and failure recovery.
- Official Vicinae/Zunder downloads matched their pinned release SHA256 values; portable Vicinae version invocation succeeded.
- Secret scan of the pre-existing pending Laertes files and the desktop folder: zero findings at preparation time.
- Existing pending user files were compared with the reviewed snapshot; none were edited by the packaging work.
- No desktop deployment, login change, reboot, protected-organization write, or program execution occurred during this packaging task.

## On the other laptop

Read AGENTS.md and docs/INSTALL.md. Discover hardware and actual installed/running versions, rebuild native helpers,
apply the same user-selected password LENGTH on both screens, deploy using backups and complete docs/VERIFY.md.

A clean-machine installation and real authentication cycle have not been performed as part of this archive.
The 0.57 Hyprbars source compiled successfully; verify its runtime decoration on a matching target compositor.
Current source-session plugin runtime proof is for the older 0.56.2 process. Newer releases need an explicit compatibility review.
Do not infer target driver, monitor topology, username, sign-ins or password count from this source laptop.

## Re-run checks

```bash
python3 tests/test_restore.py
python3 scripts/build-native.py --output /tmp/arch-rice-native
python3 scripts/test-native.py --native-build /tmp/arch-rice-native
sha256sum --check --quiet manifests/SHA256SUMS
```

These checks use temporary output and mock authentication; do not run the real locker as a test without an attended recovery plan.
