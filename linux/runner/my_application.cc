#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// GtkStatusIcon supports XEmbed trays. Keep the header button for other desktops.
G_GNUC_BEGIN_IGNORE_DEPRECATIONS
struct Panel {
  GtkWidget *menu, *heading, *goal, *apps, *bars[24];
  GtkStatusIcon* tray;
  FlMethodChannel* channel;
};

static void update_panel(FlMethodChannel*, FlMethodCall* call, gpointer data) {
  Panel* p = static_cast<Panel*>(data);
  FlValue* args = fl_method_call_get_args(call);
  auto str = [args](const char* name) {
    FlValue* v = fl_value_lookup_string(args, name);
    return v ? fl_value_get_string(v) : "—";
  };
  g_autofree gchar* heading = g_strdup_printf("Today    %s     ·     Focus    %s", str("time"), str("focus"));
  gtk_label_set_text(GTK_LABEL(p->heading), heading);
  g_autofree gchar* limit = g_strdup_printf("All devices    %s  /  %s", str("all"), str("goal"));
  gtk_label_set_text(GTK_LABEL(p->goal), limit);
  FlValue* hours = fl_value_lookup_string(args, "hours");
  for (int i = 0; i < 24; ++i) {
    double fraction = hours ? fl_value_get_int(fl_value_get_list_value(hours, i))/3600.0 : 0;
    gtk_progress_bar_set_fraction(GTK_PROGRESS_BAR(p->bars[i]), MIN(1.0, fraction));
  }
  FlValue* apps = fl_value_lookup_string(args, "apps");
  GString* text = g_string_new(apps ? "" : "Open Driftboard to sign in");
  if (apps) {
    for (size_t i = 0; i < fl_value_get_length(apps); ++i) {
      if (i) g_string_append(text, "\n");
      g_string_append(text, fl_value_get_string(fl_value_get_list_value(apps, i)));
    }
  }
  gtk_label_set_text(GTK_LABEL(p->apps), text->str);
  g_string_free(text, TRUE);
  fl_method_call_respond_success(call, nullptr, nullptr);
}

static void attach_panel(GtkWindow* window, FlView* view) {
  Panel* p = g_new0(Panel, 1);
  p->menu = gtk_menu_new();
  GtkWidget* item = gtk_menu_item_new();
  GtkWidget* box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 10);
  gtk_container_set_border_width(GTK_CONTAINER(box), 12);
  gtk_container_add(GTK_CONTAINER(item), box);
  gtk_menu_shell_append(GTK_MENU_SHELL(p->menu), item);
  p->heading = gtk_label_new("Driftboard");
  p->goal = gtk_label_new("Today");
  p->apps = gtk_label_new("Open Driftboard to sign in");
  gtk_label_set_max_width_chars(GTK_LABEL(p->apps), 34);
  gtk_label_set_ellipsize(GTK_LABEL(p->apps), PANGO_ELLIPSIZE_END);
  gtk_box_pack_start(GTK_BOX(box), p->heading, FALSE, FALSE, 0);
  gtk_box_pack_start(GTK_BOX(box), p->goal, FALSE, FALSE, 0);
  GtkWidget* bars = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 3);
  for (int i = 0; i < 24; ++i) {
    GtkWidget* bar = gtk_progress_bar_new();
    gtk_orientable_set_orientation(GTK_ORIENTABLE(bar), GTK_ORIENTATION_VERTICAL);
    gtk_progress_bar_set_inverted(GTK_PROGRESS_BAR(bar), TRUE);
    gtk_box_pack_start(GTK_BOX(bars), bar, TRUE, TRUE, 0);
    p->bars[i] = bar;
  }
  gtk_box_pack_start(GTK_BOX(box), bars, FALSE, FALSE, 0);
  gtk_box_pack_start(GTK_BOX(box), gtk_label_new("00       06       12       18       24"), FALSE, FALSE, 0);
  gtk_box_pack_start(GTK_BOX(box), p->apps, FALSE, FALSE, 0);
  GtkWidget* show = gtk_menu_item_new_with_label("Open Driftboard");
  g_signal_connect_swapped(show, "activate", G_CALLBACK(gtk_window_present), window);
  gtk_menu_shell_append(GTK_MENU_SHELL(p->menu), show);
  GtkWidget* exit_item = gtk_menu_item_new_with_label("Exit Driftboard Completely");
  g_signal_connect_swapped(exit_item, "activate", G_CALLBACK(gtk_widget_destroy), window);
  gtk_menu_shell_append(GTK_MENU_SHELL(p->menu), exit_item);
  gtk_widget_show_all(p->menu);
  p->tray = gtk_status_icon_new_from_icon_name("appointment-soon");
  gtk_status_icon_set_tooltip_text(p->tray, "Driftboard • Quick stats");
  g_signal_connect(p->tray, "activate", G_CALLBACK(+[](GtkStatusIcon* tray, gpointer user) {
    gtk_menu_popup(GTK_MENU(user), nullptr, nullptr, gtk_status_icon_position_menu, tray, 0, gtk_get_current_event_time());
  }), p->menu);
  GtkWidget* header = gtk_window_get_titlebar(window);
  if (GTK_IS_HEADER_BAR(header)) {
    GtkWidget* button = gtk_menu_button_new();
    gtk_button_set_image(GTK_BUTTON(button), gtk_image_new_from_icon_name("appointment-soon", GTK_ICON_SIZE_BUTTON));
    gtk_widget_set_tooltip_text(button, "Quick stats");
    gtk_menu_button_set_popup(GTK_MENU_BUTTON(button), p->menu);
    gtk_header_bar_pack_end(GTK_HEADER_BAR(header), button);
    gtk_widget_show_all(button);
  }
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  p->channel = fl_method_channel_new(fl_engine_get_binary_messenger(fl_view_get_engine(view)), "drift/panel", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(p->channel, update_panel, p, nullptr);
  g_signal_connect(window, "destroy", G_CALLBACK(+[](GtkWidget*, gpointer data) {
    Panel* panel = static_cast<Panel*>(data);
    fl_method_channel_set_method_call_handler(panel->channel, nullptr, nullptr, nullptr);
    g_object_unref(panel->channel);
    g_object_unref(panel->tray);
    g_free(panel);
  }), p);
}
G_GNUC_END_IGNORE_DEPRECATIONS

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  GtkWidget* top = gtk_widget_get_toplevel(GTK_WIDGET(view));
  if (self->dart_entrypoint_arguments && g_strv_contains(self->dart_entrypoint_arguments, "--background"))
    gtk_window_iconify(GTK_WINDOW(top));
  gtk_widget_show(top);
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  if (GtkWindow* existing = gtk_application_get_active_window(GTK_APPLICATION(application))) {
    gtk_window_present(existing);
    return;
  }
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  GtkWidget* header = gtk_header_bar_new();
  gtk_widget_show(header);
  gtk_header_bar_set_title(GTK_HEADER_BAR(header), "Driftboard");
  gtk_header_bar_set_show_close_button(GTK_HEADER_BAR(header), TRUE);
  gtk_window_set_titlebar(window, header);

  gtk_window_set_default_size(window, 1280, 720);
  g_signal_connect(window, "delete-event", G_CALLBACK(+[](GtkWidget* widget, GdkEvent*, gpointer) -> gboolean {
    gtk_window_iconify(GTK_WINDOW(widget));
    return TRUE;
  }), nullptr);
  g_signal_connect(window, "key-press-event", G_CALLBACK(+[](GtkWidget* widget, GdkEventKey* event, gpointer) -> gboolean {
    if ((event->state & GDK_CONTROL_MASK) && event->keyval == GDK_KEY_q) {
      gtk_window_iconify(GTK_WINDOW(widget));
      return TRUE;
    }
    return FALSE;
  }), nullptr);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  attach_panel(window, view);
  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     static_cast<GApplicationFlags>(0), nullptr));
}
