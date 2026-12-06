// Read-only discovery of advertised output modes, including disabled heads.
// Configuration is applied separately through Shale IPC.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <wayland-client.h>
#include "output-management.h"

struct mode { int width, height, refresh, preferred; struct mode *next; };
struct head {
    char name[256], description[512], make[256], model[256], serial[256];
    int enabled, x, y, transform, finished;
    double scale;
    struct mode *modes, *current;
    struct head *next;
};
static struct head *heads;
static int done, found;
static void text(char *to, size_t size, const char *from) { snprintf(to, size, "%s", from); }
static void mode_size(void *data, struct zwlr_output_mode_v1 *p, int32_t w, int32_t h) {
    (void)p; struct mode *m = data; m->width = w; m->height = h;
}
static void mode_refresh(void *data, struct zwlr_output_mode_v1 *p, int32_t rate) {
    (void)p; ((struct mode *)data)->refresh = rate;
}
static void mode_preferred(void *data, struct zwlr_output_mode_v1 *p) {
    (void)p; ((struct mode *)data)->preferred = 1;
}
static void mode_finished(void *data, struct zwlr_output_mode_v1 *p) { (void)data; (void)p; }
static const struct zwlr_output_mode_v1_listener mode_listener = {
    .size = mode_size, .refresh = mode_refresh, .preferred = mode_preferred, .finished = mode_finished
};
#define HEAD_TEXT(fn, field) static void fn(void *d, struct zwlr_output_head_v1 *p, const char *s) { \
    (void)p; struct head *h = d; text(h->field, sizeof(h->field), s); }
HEAD_TEXT(head_name, name)
HEAD_TEXT(head_description, description)
HEAD_TEXT(head_make, make)
HEAD_TEXT(head_model, model)
HEAD_TEXT(head_serial, serial)
static void head_physical(void *d, struct zwlr_output_head_v1 *p, int32_t w, int32_t h) {
    (void)d; (void)p; (void)w; (void)h;
}
static void head_mode(void *data, struct zwlr_output_head_v1 *p, struct zwlr_output_mode_v1 *mode) {
    (void)p; struct head *h = data; struct mode *m = calloc(1, sizeof(*m));
    if (!m) exit(1);
    m->next = h->modes; h->modes = m;
    zwlr_output_mode_v1_add_listener(mode, &mode_listener, m);
}
static void head_enabled(void *d, struct zwlr_output_head_v1 *p, int32_t enabled) {
    (void)p; ((struct head *)d)->enabled = enabled;
}
static void head_current(void *d, struct zwlr_output_head_v1 *p, struct zwlr_output_mode_v1 *m) {
    (void)p; ((struct head *)d)->current = wl_proxy_get_user_data((struct wl_proxy *)m);
}
static void head_position(void *d, struct zwlr_output_head_v1 *p, int32_t x, int32_t y) {
    (void)p; struct head *h = d; h->x = x; h->y = y;
}
static void head_transform(void *d, struct zwlr_output_head_v1 *p, int32_t t) {
    (void)p; ((struct head *)d)->transform = t;
}
static void head_scale(void *d, struct zwlr_output_head_v1 *p, wl_fixed_t s) {
    (void)p; ((struct head *)d)->scale = wl_fixed_to_double(s);
}
static void head_finished(void *d, struct zwlr_output_head_v1 *p) { (void)p; ((struct head *)d)->finished = 1; }
static const struct zwlr_output_head_v1_listener head_listener = {
    .name = head_name, .description = head_description, .physical_size = head_physical,
    .mode = head_mode, .enabled = head_enabled, .current_mode = head_current,
    .position = head_position, .transform = head_transform, .scale = head_scale,
    .finished = head_finished, .make = head_make, .model = head_model, .serial_number = head_serial
};
static void manager_head(void *d, struct zwlr_output_manager_v1 *p, struct zwlr_output_head_v1 *head) {
    (void)d; (void)p; struct head *h = calloc(1, sizeof(*h));
    if (!h) exit(1);
    h->scale = 1; h->next = heads; heads = h;
    zwlr_output_head_v1_add_listener(head, &head_listener, h);
}
static void manager_done(void *d, struct zwlr_output_manager_v1 *p, uint32_t serial) {
    (void)d; (void)p; (void)serial; done = 1;
}
static void manager_finished(void *d, struct zwlr_output_manager_v1 *p) { (void)d; (void)p; done = 1; }
static const struct zwlr_output_manager_v1_listener manager_listener = {
    .head = manager_head, .done = manager_done, .finished = manager_finished
};
static void global(void *d, struct wl_registry *r, uint32_t id, const char *interface, uint32_t version) {
    (void)d;
    if (strcmp(interface, zwlr_output_manager_v1_interface.name) != 0) return;
    struct zwlr_output_manager_v1 *manager = wl_registry_bind(r, id,
        &zwlr_output_manager_v1_interface, version < 2 ? version : 2);
    found = 1; zwlr_output_manager_v1_add_listener(manager, &manager_listener, NULL);
}
static void global_remove(void *d, struct wl_registry *r, uint32_t id) { (void)d; (void)r; (void)id; }
static const struct wl_registry_listener registry_listener = { .global = global, .global_remove = global_remove };
static void json(const char *s) {
    putchar('"');
    for (const unsigned char *p = (const unsigned char *)s; *p; p++) {
        if (*p == '"' || *p == '\\') printf("\\%c", *p);
        else if (*p < 32) printf("\\u%04x", *p);
        else putchar(*p);
    }
    putchar('"');
}
int main(void) {
    alarm(4);
    struct wl_display *display = wl_display_connect(NULL);
    if (!display) { fputs("Cannot connect to the Wayland session\n", stderr); return 1; }
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_listener, NULL);
    if (wl_display_roundtrip(display) < 0 || !found) {
        fputs("Shale's output-management protocol is unavailable\n", stderr); return 1;
    }
    while (!done) if (wl_display_dispatch(display) < 0) return 1;
    putchar('['); int first = 1;
    for (struct head *h = heads; h; h = h->next) {
        if (h->finished) continue;
        if (!first) putchar(',');
        first = 0;
        printf("{\"connector\":"); json(h->name);
        printf(",\"description\":"); json(h->description);
        printf(",\"make\":"); json(h->make); printf(",\"model\":"); json(h->model);
        printf(",\"serial\":"); json(h->serial);
        printf(",\"enabled\":%s,\"x\":%d,\"y\":%d,\"transform\":%d,\"scale\":%.4f,\"width\":%d,\"height\":%d,\"refresh\":%d,\"modes\":[",
            h->enabled ? "true" : "false", h->x, h->y, h->transform, h->scale,
            h->current ? h->current->width : 0, h->current ? h->current->height : 0,
            h->current ? h->current->refresh : 0);
        int first_mode = 1;
        for (struct mode *m = h->modes; m; m = m->next) {
            if (!first_mode) putchar(',');
            first_mode = 0;
            printf("{\"width\":%d,\"height\":%d,\"refresh\":%d,\"preferred\":%s}",
                m->width, m->height, m->refresh, m->preferred ? "true" : "false");
        }
        printf("]}");
    }
    puts("]"); wl_display_disconnect(display); return 0;
}
