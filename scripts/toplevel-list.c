// Print every window's ext-foreign-toplevel identifier, app id and title,
// tab-separated, one per line. grim -T captures a window by that identifier.
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <wayland-client.h>
#include "ext-foreign-toplevel-list-v1.h"

struct entry {
	char *identifier, *app_id, *title;
	struct entry *next;
};
static struct ext_foreign_toplevel_list_v1 *list;
static struct entry *entries;

static void replace(char **field, const char *value) {
	free(*field);
	*field = strdup(value ? value : "");
}
static void handle_closed(void *data, struct ext_foreign_toplevel_handle_v1 *h) {
	(void)data; (void)h;
}
static void handle_done(void *data, struct ext_foreign_toplevel_handle_v1 *h) {
	(void)data; (void)h;
}
static void handle_title(void *data, struct ext_foreign_toplevel_handle_v1 *h, const char *title) {
	(void)h;
	replace(&((struct entry *)data)->title, title);
}
static void handle_app_id(void *data, struct ext_foreign_toplevel_handle_v1 *h, const char *app_id) {
	(void)h;
	replace(&((struct entry *)data)->app_id, app_id);
}
static void handle_identifier(void *data, struct ext_foreign_toplevel_handle_v1 *h, const char *identifier) {
	(void)h;
	replace(&((struct entry *)data)->identifier, identifier);
}
static const struct ext_foreign_toplevel_handle_v1_listener handle_listener = {
	.closed = handle_closed,
	.done = handle_done,
	.title = handle_title,
	.app_id = handle_app_id,
	.identifier = handle_identifier,
};
static void handle_toplevel(void *data, struct ext_foreign_toplevel_list_v1 *l,
			    struct ext_foreign_toplevel_handle_v1 *handle) {
	(void)data; (void)l;
	struct entry *e = calloc(1, sizeof(*e));
	e->next = entries;
	entries = e;
	ext_foreign_toplevel_handle_v1_add_listener(handle, &handle_listener, e);
}
static void handle_finished(void *data, struct ext_foreign_toplevel_list_v1 *l) {
	(void)data; (void)l;
}
static const struct ext_foreign_toplevel_list_v1_listener list_listener = {
	.toplevel = handle_toplevel,
	.finished = handle_finished,
};
static void global(void *data, struct wl_registry *registry, uint32_t name,
		   const char *interface, uint32_t version) {
	(void)data; (void)version;
	if (strcmp(interface, ext_foreign_toplevel_list_v1_interface.name) == 0) {
		list = wl_registry_bind(registry, name, &ext_foreign_toplevel_list_v1_interface, 1);
		ext_foreign_toplevel_list_v1_add_listener(list, &list_listener, NULL);
	}
}
static void global_remove(void *data, struct wl_registry *registry, uint32_t name) {
	(void)data; (void)registry; (void)name;
}
static const struct wl_registry_listener registry_listener = {global, global_remove};

int main(void) {
	struct wl_display *display = wl_display_connect(NULL);
	if (!display) {
		fprintf(stderr, "no Wayland display\n");
		return 1;
	}
	struct wl_registry *registry = wl_display_get_registry(display);
	wl_registry_add_listener(registry, &registry_listener, NULL);
	wl_display_roundtrip(display);
	if (!list) {
		fprintf(stderr, "compositor lacks ext-foreign-toplevel-list\n");
		return 1;
	}
	wl_display_roundtrip(display);
	wl_display_roundtrip(display);
	for (struct entry *e = entries; e; e = e->next)
		if (e->identifier)
			printf("%s\t%s\t%s\n", e->identifier, e->app_id ? e->app_id : "", e->title ? e->title : "");
	wl_display_disconnect(display);
	return 0;
}
