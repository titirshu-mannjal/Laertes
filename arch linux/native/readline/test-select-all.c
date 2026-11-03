#include <assert.h>
#include <locale.h>
#include <string.h>
#include "select-all.c"

static void line(const char *text, int point) {
    rl_replace_line(text, 1);
    rl_point = point;
    rl_deactivate_mark();
}

int main(void) {
    setlocale(LC_ALL, "");
    rl_initialize();
    line("echo example", 4);
    select_all(1, 1);
    assert(rl_mark == 0 && rl_point == rl_end && rl_mark_active_p());
    rl_last_func = select_all;
    selected_backspace(1, 127);
    assert(rl_end == 0 && rl_point == 0 && !rl_mark_active_p());
    rl_do_undo();
    assert(strcmp(rl_line_buffer, "echo example") == 0);

    line("abc", 2);
    rl_last_func = rl_backward_char;
    selected_backspace(1, 127);
    assert(strcmp(rl_line_buffer, "ac") == 0);

    line("hello", 5);
    select_all(1, 1);
    rl_last_func = rl_backward_char;
    rl_point = 4;
    selected_backspace(1, 127);
    assert(strcmp(rl_line_buffer, "helo") == 0);

    line("café नमस्ते", 0);
    select_all(1, 1);
    rl_last_func = select_all;
    selected_backspace(1, 127);
    assert(rl_end == 0);

    line("", 0);
    select_all(1, 1);
    rl_last_func = select_all;
    selected_backspace(1, 8);
    assert(rl_end == 0);
    return 0;
}
