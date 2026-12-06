# Only source this snippet in interactive Bash.
case $- in *i*) ;; *) return ;; esac
source "@HOME@/.local/share/mannjal-rice/readline/keys.bash"
if [[ -t 1 ]] && command -v fastfetch >/dev/null 2>&1; then
    fastfetch --pipe false
    printf '\n\n'
fi
