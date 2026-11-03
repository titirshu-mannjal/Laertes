# Keep Bash editing behaviour unless the native selection helper loads successfully.
if enable -f @HOME@/.local/share/mannjal-rice/readline/select-all.so rice_readline 2>/dev/null; then
    rice_readline
    bind 'set enable-active-region on'
    # Prevent the terminal's erase character from replacing the Backspace binding.
    bind 'set bind-tty-special-chars off'
    bind '"\C-a": rice-select-all'
    bind '"\C-?": rice-selected-backspace'
    bind '"\C-h": rice-selected-backspace'
fi
