# Final design and behaviour

## Windows and desktop

Hyprland dwindle layout, 7px inner/15px outer gaps, 18px rounding, blue/lilac gradient active borders,
soft shadows, blur size 7 with 3 passes, spring window entrance and smooth workspace/layer transitions.
Ordinary windows use 0.96 active/0.92 inactive opacity. Kitty overrides compositor opacity so logo/text colours stay intact
and supplies its own 0.72 transparent background. Touchpad natural scroll is off. Three-finger horizontal swipes change workspace.

Hyprbars decorates ALL regular applications, including terminal, Slack, Claude and browser windows.
It is 30px high, translucent dark, Adwaita-style restrained text with JetBrainsMono font for titles, and left-aligned 12px buttons.
Red closes; yellow sends to the scratchpad; green maximizes; double-click toggles maximize. Super+minus restores the scratchpad.
Applications can retain their own internal toolbar below the shared decoration.

## Bar, launchers and controls

Waybar is TOP with 10px top margin, 42px height, rounded translucent sections and blur.
An Apps launcher is followed by a wlr/taskbar icon strip showing open apps across outputs/workspaces; click to activate.
Workspaces, clock, Wi-Fi, Bluetooth, sound, battery, notifications, lock and tray are captured in the final configuration.
Volume icon/number spacing is explicit to prevent overlap. Appearance menu offers Dynamic Island and Floating Bubbles arrangements.
Vicinae uses Catppuccin Mocha, 0.94 opacity, 20px rounding and blur, without the input-server device access feature.
Zunder provides live window previews across workspaces; Alt+Tab/Alt+Shift+Tab move selection and releasing either Alt activates it.
Vicinae remains the application launcher; the switcher is a separate role.

NetworkManager-dmenu uses themed Rofi and obscured password entry. Blueman provides device search/pairing,
with its agent enabled. Pavucontrol supplies device/per-app audio controls. SwayNC provides notifications and do-not-disturb;
Mako is masked to avoid competing notification daemons. Native media/volume/brightness keys remain available.

## Wallpaper, screenshots and file manager

The collection and currently selected wallpaper are included. Startup uses the selected native Hyprland background alone. The bar starts independently; the animated wallpaper service starts only when a wallpaper is selected. `rice-appearance` lists bundled options plus PNG/JPEG/WebP
from `~/Pictures/Wallpapers`, uses awww grow transitions, regenerates the blurred lock background,
and publishes readable copies for SDDM. The generated shared images contain no code. The wallpaper surface maps without compositor entrance/exit animation; intentional wallpaper-picker transitions remain available.
Print opens a slurp region selector, saves a timestamped PNG to `~/Pictures/Screenshots`, copies it to the clipboard,
and posts a notification. Nautilus is the default directory handler and opens via Super+M.
Spreadsheet/CSV, PDF and document MIME choices are saved alongside browser protocol associations.

## Terminal

Kitty: JetBrainsMonoNL Nerd Font, size 11, padding 16, Catppuccin colours, 0.72 background opacity,
beam cursor with cursor trails disabled. Fastfetch renders the transparent faceted Arch artwork via Kitty graphics at width 26,
with a 4-column gap, small software/hardware groups and colour dots. New interactive Bash shells display it automatically,
with TWO blank lines before the prompt. Ctrl+A selects/highlights the current command; immediate Backspace clears it.
Ordinary Backspace still works. Typing or cursor movement cancels the selection operation.
The helper binds both Backspace character codes and disables Readline's TTY-special-char rebinding for consistency.
Terminal applications keep their own key bindings; a source shell environment or secrets are never deployed.

## Matched startup and session lock

SDDM and GTKlock share the selected artwork, dark-to-blurred profile transition, Adwaita Sans typography,
112px clock, restrained date, bottom glass footer, 96px default user silhouette and subtle circular outline.
The desktop bar stays top; the lock footer stays bottom.

Clock first. Space, Return or keypad Enter reveals the profile. Mouse movement, clicks and letters do not reveal it.
Escape returns to the clock and clears the entry. Password input has no visible box, placeholder, button or cursor;
only small 14px-font bullets with 5px letter spacing appear while typing. Authentication uses each application's normal PAM path.
Optional auto-submit waits 200ms after the confirmed full character count; corrections and manual Enter cancel duplicate timers.
Length zero uses manual Enter. The original user confirmed 11 characters; never infer a new account's count or copy its password.
GTKlock returns to clock after 30 idle seconds. SDDM selects the packaged direct Hyprland session. The login greeter is an isolated Hyprland/Wayland compositor with XWayland disabled; the desktop retains XWayland for applications that need it.
Hypridle handles Super+Ctrl+L/loginctl requests and locks before sleep. Hyprlock remains the fallback.

The selected wallpaper is also the native Hyprland startup/shutdown fallback. System deployment backs up and replaces `/usr/share/hypr/wall2.png` with a link to the public selected image, and installs a pacman hook to restore this customization after Hyprland upgrades. Startup monitor background fading is disabled; Waybar starts after the wallpaper service. AWWW remains the standard desktop wallpaper service for interactive changes.

On the ASUS target, closing the lid with an active external monitor disables the internal screen and moves its workspaces/windows to the external display. Opening the lid restores the internal 1080p144 panel. Startup/config reload and monitor hotplug recheck the physical lid state. The only screen is never disabled by this policy. Logind already reports Docked=true and defaults to ignoring lid-close while docked; ordinary undocked suspend policy is retained.

Save/Open dialogs from the GTK desktop portal float centered at900×550 so controls fit and pointer selection remains aligned; main applications stay tiled. The target internal desktop uses100% scaling. WhatsApp uses Chrome’s registered web-app frame with a Downloads toolbar button, rather than a raw URL app window; its main window opens tiled, without forced fullscreen.

Mission Center is the graphical task manager, available from Apps or Ctrl+Shift+Esc. Its GTK4/libadwaita interface follows the existing dark preference and blue accent, with live process/resource views. Install the optional official `mission-center` package to use the shortcut. It is launched on demand rather than added to desktop startup.
