# Sources, attribution and provenance

Captured from the working source laptop on 2026-11-03. Manifests give installed versions; customisation-history.txt records earlier iterations.
Final configuration and tests in this folder take precedence over historical notes.

- Arch installation and package/service reference: https://wiki.archlinux.org/title/Installation_guide and https://wiki.archlinux.org/title/Hyprland
- Hyprland API: https://wiki.hypr.land/ ; Lua settings were captured from the running 0.56.2 setup. Review against target version.
- Official Hyprbars source and license are inside the pinned archives: https://github.com/hyprwm/hyprland-plugins
- GTKlock 5.0.0 source: https://github.com/jovanlanik/gtklock/tree/v5.0.0 ; module header from https://github.com/jovanlanik/gtklock-userinfo-module/tree/v5.0.1 (MIT notice retained).
- Bash helper uses the installed Bash loadable-builtin ABI and Readline public API; source included.
- SDDM theme is custom QML using native SDDM login/session models: https://github.com/sddm/sddm
- Vicinae official v0.29.2 Linux release: https://github.com/vicinaehq/vicinae/releases/tag/v0.29.2
- Zunder official v0.3.6: https://github.com/elyesghazel/zunder/releases/tag/v0.3.6
- External asset SHA256 values were checked against official GitHub release asset digests at capture time.
- Initial design inspiration: https://github.com/SubhamJM/HyprSubh-Dotfiles and https://github.com/mahaveergurjar/Hyprlock-Dots
- Earlier startup theme, now superseded by the matched custom QML: https://github.com/keyitdev/sddm-astronaut-theme
- JetBrainsMono font: https://github.com/JetBrains/JetBrainsMono ; Nerd Font patch distribution: https://github.com/ryanoasis/nerd-fonts . OFL.txt is included with the font files.
- Added wallpaper sources and actual resolutions: `home/Pictures/Wallpapers/wallpaper-sources.json` (includes the respective original links).
- Three bundled starting wallpapers came from the HyprSubh reference collection. Retain upstream artists' rights and attribution;
  possession of a wallpaper does not grant unrestricted commercial redistribution rights.
- Faceted Arch logo is a custom vector recreation from the user's reference. The default silhouette SVG is locally authored.

The original user/account avatar, login secrets, environment credentials, browser state, app histories and work material are excluded.
The project documents final desktop behaviour, not a historical record of every installation or discarded experiment.
