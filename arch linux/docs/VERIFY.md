# Target verification checklist

1. Confirm every render token was replaced and target username/home and password LENGTH are correct.
2. Compare installed and running Hyprland commit with built-for.json. Confirm `hyprctl configerrors` is empty and `hyprctl plugin list` includes Hyprbars.
3. Confirm titlebar decorations on terminal, Slack/Claude if installed, and a browser. Test close/maximize using disposable windows;
   yellow sends a window to scratchpad and Super+minus restores it.
4. Check all display modes/scales, internal/external layout, lid close/open, battery indicator and touchpad gestures.
5. Open a new Kitty: transparent coloured logo, compact details, two-line prompt gap, correct font/glyphs.
   Type a harmless unfinished command, press Ctrl+A then Backspace; check normal deletion and cursor movement too.
6. Hold Alt while pressing Tab repeatedly, check actual previews, Alt+Shift+Tab and both Alt releases.
7. Check top Waybar taskbar activation, launcher, volume spacing, palette, Wi-Fi scan and Bluetooth search/agent.
   Use an available actual device for a real pairing test; do not claim pairing from menu opening alone.
8. Select a wallpaper and verify current-wallpaper and lock-blurred images match public SDDM copies. Check persistence after a fresh login.
9. Exercise Print with a harmless region, verify the saved file and clipboard.
10. Check systemd user services: Waybar, Hypridle, Hyprpolkitagent, Blueman, SwayNC, wallpaper, Vicinae and Zunder.
11. Load the SDDM theme in `sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/mannjal-quiet-glass` or an offscreen preview.
    Test clock/profile stages, tiny dots, Escape, error feedback, auto-submit timing with fake credentials in a mock—not repeated PAM attempts.
12. Arrange an attended real lock/unlock and a later logout/startup login. Have a TTY/recovery path ready.
    Verify letters/clicks/mouse motion never reveal the profile; Space and Enter do; neither reveal key is inserted into the password.
    Verify wrong-password recovery and native authentication without weakening PAM or logging typed credentials.
13. Confirm suspend/resume and auto-lock, browser/file/office associations, and required user app sign-ins.

Source tests cover GTK Enter gating, clearing, activity-handler removal, auto-submit cancellation/busy/focus/Unicode cases;
Bash real-PTY selection/deletion; and Qt keyboard/mouse/profile/login-failure interaction via a mock greeter.
The applying AI should port/run them as versions require. Preview success is distinct from real login authentication.

Portable local checks: `python3 tests/test_restore.py`, build-native.py to a temporary output directory, then `python3 scripts/test-native.py --native-build /path/to/output`. These include an actual Bash PTY and isolated GTK/Qt mocks; they never invoke real PAM authentication.

For this ASUS target, verify the greeter uses the Lenovo EDID description rather than a DP connector number, external 1440p200/10-bit and internal 1080p144. A nested preview proves syntax and a Wayland surface, not physical refresh rates. Read live output modes during an attended session lock, and verify the real startup screen after a normal restart. Matching modes and direct native session startup reduce known handoff work; they do not prove zero black frames.

Startup now uses native selected wall2 only: rice-wallpaper.service should be disabled/inactive until a wallpaper is picked; Waybar must have no Wants/After dependency on it. Verify native artwork before stopping the extra daemon. An intentional wallpaper selection starts it before image replacement; test cancel and startup failure preserve the current image. Physical first-login blanking remains an attended test.

Verify centered GTK portal file pickers select the row under the pointer. WhatsApp must have one visible installed-app launcher, appIDhnpfjngllnobngcgfapefoaidbinmjnm, nativeWayland tiled main window, and a fullyvisible Downloads popup anchored to its app toolbar. Check desktop scale1 on each output; do not infer root greeter scaling from user settings. No remote-debugging flags should remain on normal launches.

If thermald is installed on a supported target, verify service status/logs, package integrity, exposed sensors and unchanged performance profile/turbo/factory limits. Do not trigger critical temperatures or power faults as a test. See HARDWARE-SAFETY.md for limits and external electrical protection.
