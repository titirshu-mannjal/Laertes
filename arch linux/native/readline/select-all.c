#include <bash/builtins.h>
#include <readline/readline.h>

static int select_all(int count, int key) {
    (void)count;
    (void)key;
    rl_mark = 0;
    rl_point = rl_end;
    rl_activate_mark();
    rl_keep_mark_active();
    return 0;
}

static int selected_backspace(int count, int key) {
    if (rl_last_func == select_all) {
        rl_kill_text(0, rl_end);
        rl_point = rl_mark = 0;
        rl_deactivate_mark();
        return 0;
    }
    return rl_rubout(count, key);
}

static int rice_readline_builtin(WORD_LIST *list) {
    (void)list;
    rl_add_defun("rice-select-all", select_all, -1);
    rl_add_defun("rice-selected-backspace", selected_backspace, -1);
    return 0;
}

static char *docs[] = {"Register command-line selection for Ctrl+A and Backspace.", NULL};
struct builtin rice_readline_struct = {
    "rice_readline", rice_readline_builtin, BUILTIN_ENABLED,
    docs, "rice_readline", NULL
};
