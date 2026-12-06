/* LD_PRELOAD shim for FL Studio under Wine/XWayland (see ~/.local/bin/fl).
 * Wine 11 cuts an X shape mask out of the fully transparent pixels of every per-pixel-alpha layered window
 * (FL's carrot splash, drag labels). Those windows already use a 32-bit ARGB visual whose alpha is correct,
 * but XWayland/Hyprland draw the cut-out area of a shaped window black. So drop bounding shape masks on
 * depth-32 windows only; regular window regions (XShapeCombineRectangles) and input shapes are untouched. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <X11/Xlib.h>
#include <X11/extensions/shape.h>

void XShapeCombineMask(Display *dpy, Window w, int kind, int x, int y, Pixmap src, int op)
{
    static void (*real)(Display *, Window, int, int, int, Pixmap, int);
    if (!real) real = dlsym(RTLD_NEXT, "XShapeCombineMask");
    if (kind == ShapeBounding && src != None) {
        Window root; int gx, gy; unsigned gw, gh, bw, depth;
        if (XGetGeometry(dpy, w, &root, &gx, &gy, &gw, &gh, &bw, &depth) && depth == 32) {
            real(dpy, w, kind, 0, 0, None, ShapeSet);   /* clear any previous mask: the alpha does the job */
            return;
        }
    }
    real(dpy, w, kind, x, y, src, op);
}
