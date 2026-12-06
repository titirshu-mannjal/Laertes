/* Exercises submission timing without loading PAM or using a real password. */
#include "autosubmit.c"

void config_load(const char *path, const char *group, GOptionEntry entries[]) {
    (void)path; (void)group;
    *(gint *)entries[0].arg_data = 11;
}

void gtklock_idle_show(struct GtkLock *lock) { lock->hidden = FALSE; on_idle_show(lock); }
void gtklock_idle_hide(struct GtkLock *lock) { lock->hidden = TRUE; on_idle_hide(lock); }
static gboolean native_activity(GtkWidget *widget, gpointer event, gpointer data) {
    (void)widget; (void)event; (void)data;
    g_error("The native activity-to-reveal handler must be disconnected");
    return FALSE;
}
static guint attempts;
static void activated_test(GtkEntry *entry, gpointer data) {
    (void)entry; (void)data;
    attempts++;
}

static void settle(void) {
    gint64 deadline = g_get_monotonic_time() + 260000;
    while (g_get_monotonic_time() < deadline) {
        while (g_main_context_iteration(NULL, FALSE)) {}
        g_usleep(1000);
    }
}

int main(int argc, char **argv) {
    gtk_init(&argc, &argv);
    struct GtkLock lock = {0};
    struct Window window = {0};
    lock.app = gtk_application_new("local.rice.autosubmit.test", G_APPLICATION_NON_UNIQUE);
    g_assert_true(g_application_register(G_APPLICATION(lock.app), NULL, NULL));
    window.window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
    window.window_box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0);
    gtk_container_add(GTK_CONTAINER(window.window), window.window_box);
    lock.windows = g_array_new(FALSE, TRUE, sizeof(struct Window *));
    struct Window *window_ptr = &window;
    g_array_append_val(lock.windows, window_ptr);
    gulong native_key = g_signal_connect(window.window, "key-press-event", G_CALLBACK(native_activity), NULL);
    gulong native_motion = g_signal_connect(window.window, "motion-notify-event", G_CALLBACK(native_activity), NULL);
    window.input_field = gtk_entry_new();
    g_object_ref_sink(window.input_field);
    lock.focused_window = &window;
    on_activation(&lock, 0);
    g_signal_connect(window.input_field, "activate", G_CALLBACK(activated_test), NULL);
    on_window_create(&lock, &window);
    g_assert_false(g_signal_handler_is_connected(window.window, native_key));
    g_assert_false(g_signal_handler_is_connected(window.window, native_motion));
    GtkEntry *entry = GTK_ENTRY(window.input_field);
    lock.hidden = TRUE;
    GdkEventKey key = {0};
    key.keyval = GDK_KEY_a;
    g_assert_true(enter_gate(window.window, &key, &lock));
    g_assert_true(lock.hidden);
    key.keyval = GDK_KEY_space;
    g_assert_true(enter_gate(window.window, &key, &lock));
    g_assert_false(lock.hidden);
    g_assert_cmpstr(gtk_entry_get_text(entry), ==, "");
    gtklock_idle_hide(&lock);
    key.keyval = GDK_KEY_Return;
    g_assert_true(enter_gate(window.window, &key, &lock));
    g_assert_false(lock.hidden);
    g_assert_cmpstr(gtk_entry_get_text(entry), ==, "");
    gtk_entry_set_text(entry, "sample");
    key.keyval = GDK_KEY_Escape;
    g_assert_true(enter_gate(window.window, &key, &lock));
    g_assert_true(lock.hidden);
    g_assert_cmpstr(gtk_entry_get_text(entry), ==, "");
    key.keyval = GDK_KEY_KP_Enter;
    g_assert_true(enter_gate(window.window, &key, &lock));
    g_assert_false(lock.hidden);

    gtk_entry_set_text(entry, "1234567890"); settle();
    g_assert_cmpuint(attempts, ==, 0); /* Never check a partial entry. */
    gtk_entry_set_text(entry, "12345678901"); settle(); settle();
    g_assert_cmpuint(attempts, ==, 1); /* Exactly once without Enter. */
    gtk_entry_set_text(entry, "");
    gtk_entry_set_text(entry, "12345678901");
    gtk_entry_set_text(entry, "1234567890"); settle();
    g_assert_cmpuint(attempts, ==, 1); /* Backspace cancels pending submit. */
    gtk_entry_set_text(entry, "12345678901");
    gtk_entry_set_text(entry, "123456789012"); settle();
    g_assert_cmpuint(attempts, ==, 1); /* Longer input cancels it too. */
    gtk_entry_set_text(entry, "");
    gtk_entry_set_text(entry, "12345678901");
    g_signal_emit_by_name(entry, "activate"); settle();
    g_assert_cmpuint(attempts, ==, 2); /* Enter never causes a duplicate. */
    lock.hidden = TRUE;
    gtk_entry_set_text(entry, ""); gtk_entry_set_text(entry, "12345678901"); settle();
    g_assert_cmpuint(attempts, ==, 2);
    lock.hidden = FALSE;
    gtk_widget_set_sensitive(window.input_field, FALSE);
    gtk_entry_set_text(entry, ""); gtk_entry_set_text(entry, "12345678901"); settle();
    g_assert_cmpuint(attempts, ==, 2);
    gtk_widget_set_sensitive(window.input_field, TRUE);
    g_application_mark_busy(G_APPLICATION(lock.app));
    gtk_entry_set_text(entry, ""); gtk_entry_set_text(entry, "12345678901"); settle();
    g_assert_cmpuint(attempts, ==, 2);
    g_application_unmark_busy(G_APPLICATION(lock.app));
    gtk_entry_set_text(entry, ""); gtk_entry_set_text(entry, "ééééééééééé"); settle();
    g_assert_cmpuint(attempts, ==, 3); /* Count characters, not UTF-8 bytes. */
    gtk_entry_set_text(entry, ""); gtk_entry_set_text(entry, "12345678901");
    gtk_widget_destroy(window.input_field); g_object_unref(window.input_field); settle();
    g_assert_cmpuint(attempts, ==, 3); /* Destruction cancels the timer. */
    gtk_widget_destroy(window.window);
    g_array_unref(lock.windows);
    g_object_unref(lock.app);
    g_print("Space/Enter reveal, Escape clearing, activity-handler removal and auto-submit checks passed; no PAM calls were made.\n");
    return 0;
}
