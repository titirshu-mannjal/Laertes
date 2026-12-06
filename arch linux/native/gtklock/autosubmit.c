/* Auto-submit through GTKlock's native activation handler; never authenticate prefixes. */
#include "gtklock-module.h"

extern void config_load(const char *, const char *, GOptionEntry []);
const gchar module_name[] = "autosubmit";
const guint module_major_version = 5;
const guint module_minor_version = 0;
static gint characters = 0;
extern void gtklock_idle_show(struct GtkLock *);
extern void gtklock_idle_hide(struct GtkLock *);

static GtkWidget *find_named(GtkWidget *widget, const char *name) {
    if (g_strcmp0(gtk_widget_get_name(widget), name) == 0) return widget;
    if (!GTK_IS_CONTAINER(widget)) return NULL;
    GList *children = gtk_container_get_children(GTK_CONTAINER(widget));
    GtkWidget *found = NULL;
    for (GList *c = children; c && !found; c = c->next) found = find_named(c->data, name);
    g_list_free(children);
    return found;
}

static void update_hint(struct GtkLock *lock) {
    for (guint i = 0; i < lock->windows->len; i++) {
        struct Window *win = g_array_index(lock->windows, struct Window *, i);
        GtkWidget *hint = find_named(win->window_box, "hint-chip");
        if (hint) gtk_label_set_text(GTK_LABEL(hint), lock->hidden ? "Press Space or Enter to continue" : "Esc to return");
    }
}

void on_idle_show(struct GtkLock *lock) { update_hint(lock); }
void on_idle_hide(struct GtkLock *lock) {
    for (guint i = 0; i < lock->windows->len; i++) {
        struct Window *win = g_array_index(lock->windows, struct Window *, i);
        gtk_entry_set_text(GTK_ENTRY(win->input_field), "");
    }
    update_hint(lock);
}

static gboolean enter_gate(GtkWidget *widget, GdkEventKey *event, gpointer data) {
    (void)widget;
    struct GtkLock *lock = data;
    if (lock->hidden) {
        if (event->keyval == GDK_KEY_Return || event->keyval == GDK_KEY_KP_Enter || event->keyval == GDK_KEY_space)
            gtklock_idle_show(lock);
        return TRUE;
    }
    if (event->keyval == GDK_KEY_Escape) {
        gtklock_idle_hide(lock);
        return TRUE;
    }
    gtklock_idle_show(lock);
    return FALSE;
}

struct Pending {
    struct GtkLock *lock;
    struct Window *window;
    guint timer;
};

static void cancel(struct Pending *pending) {
    if (pending->timer) g_source_remove(pending->timer);
    pending->timer = 0;
}

static gboolean ready(struct Pending *pending) {
    return characters > 0 && !pending->lock->hidden &&
        pending->lock->focused_window == pending->window &&
        !g_application_get_is_busy(G_APPLICATION(pending->lock->app)) &&
        gtk_widget_get_sensitive(pending->window->input_field) &&
        gtk_entry_get_text_length(GTK_ENTRY(pending->window->input_field)) == characters;
}

static gboolean submit(gpointer data) {
    struct Pending *pending = data;
    pending->timer = 0;
    if (ready(pending)) g_signal_emit_by_name(pending->window->input_field, "activate");
    return G_SOURCE_REMOVE;
}

static void changed(GtkEntry *entry, gpointer data) {
    (void)entry;
    struct Pending *pending = data;
    cancel(pending);
    /* Let the final dot render and allow a quick correction before submitting. */
    if (ready(pending)) pending->timer = g_timeout_add(200, submit, pending);
}

static void activated(GtkEntry *entry, gpointer data) {
    (void)entry;
    cancel(data);
}

static void destroy(gpointer data) {
    cancel(data);
    g_free(data);
}

void on_activation(struct GtkLock *lock, int id) {
    (void)id;
    GOptionEntry entries[] = {
        { "characters", 0, 0, G_OPTION_ARG_INT, &characters, NULL, NULL },
        { NULL }
    };
    config_load(lock->config_path, "autosubmit", entries);
    if (characters < 1 || characters > 256) characters = 0;
}

void on_window_create(struct GtkLock *lock, struct Window *window) {
    /* Replace only the native activity-to-reveal handlers (their user data is NULL). */
    const char *signals[] = { "key-press-event", "motion-notify-event" };
    for (guint i = 0; i < G_N_ELEMENTS(signals); i++)
        g_signal_handlers_disconnect_matched(window->window,
            G_SIGNAL_MATCH_ID | G_SIGNAL_MATCH_DATA,
            g_signal_lookup(signals[i], GTK_TYPE_WIDGET), 0, NULL, NULL, NULL);
    g_signal_connect(window->window, "key-press-event", G_CALLBACK(enter_gate), lock);
    struct Pending *pending = g_new0(struct Pending, 1);
    pending->lock = lock;
    pending->window = window;
    g_object_set_data_full(G_OBJECT(window->input_field), "rice-autosubmit", pending, destroy);
    g_signal_connect(window->input_field, "changed", G_CALLBACK(changed), pending);
    g_signal_connect(window->input_field, "activate", G_CALLBACK(activated), pending);
}
