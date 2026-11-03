# Backups and recovery

User deployment backs up overwritten files below `~/.local/state/arch-rice-backups/<timestamp>/`, preserving their relative home paths.
System deployment records previous config/theme/image files under `/var/lib/arch-rice-backups/<timestamp>/`, preserving absolute-path layout.
Restore chosen files from those backups from a TTY or the current session; inspect them before overwriting later work.

Keep the previous display-manager service installed until the new startup flow is verified.
To select a previous display manager for the next login, use its actual installed unit, for example
`sudo systemctl enable --force gdm.service`. This does not stop the current graphical session.
The source machine's old theme was `mannjal-rice` (Astronaut); the new theme is `mannjal-quiet-glass`.
Original source rollback configuration is retained locally in `/var/lib/mannjal-lock-backup-20261103/`, not distributed as a universal target backup.

If a native extension rejects a new major/ABI, rebuild/port it from the included source before activation.
GTKlock's wrapper falls back to packaged Hyprlock on startup failure; keep the package and its working PAM configuration.
Do not kill a real active lock or clear compositor lock state as a substitute for authenticating.
For a target-only rescue, follow the compositor/locker's official recovery procedures from a local TTY.

If the terminal helper fails to load, the guarded Bash snippet retains ordinary shell editing.
Remove/comment the clean rice snippet source line to disable the terminal customisation without deleting shell history or credentials.
For duplicate launchers, inspect every desktop entry's Name and Exec rather than deleting by filename alone;
the source duplicate Claude entry was a Chrome web app named Claude, separate from native Claude.
