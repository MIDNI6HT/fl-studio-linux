/* LD_PRELOAD shim for FL Studio under Wine/XWayland (see ~/.local/bin/fl).
 * Wine 11 cuts an X shape mask out of the fully transparent pixels of every per-pixel-alpha layered window
 * (FL's carrot splash, drag labels). Those windows already use a 32-bit ARGB visual whose alpha is correct,
 * but XWayland/Hyprland draw the cut-out area of a shaped window black. So drop bounding shape masks on
 * depth-32 windows only; regular window regions (XShapeCombineRectangles) and input shapes are untouched. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <X11/Xlib.h>
#include <X11/extensions/shape.h>
#include <X11/extensions/XShm.h>

/* The fl sandbox has its own SysV IPC namespace (bwrap --unshare-ipc), so a shared-memory id Wine creates in it
 * means nothing to the X server. Normally the server can't find the id, XShmAttach fails and Wine falls back to
 * XPutImage. But ids restart at 0 inside the sandbox: when the host already has a segment 0 the server may attach
 * (CachyOS: ananicy-cpp's, 1 KB, mode 666), the attach "succeeds" on the wrong segment and the first
 * XShmPutImage dies with BadValue, which kills the Wine process (wineboot on the first run, leaving a prefix
 * where every later command says "could not load kernel32.dll"). Refuse the attach so Wine always falls back. */
Bool XShmAttach(Display *dpy, XShmSegmentInfo *shminfo)
{
    (void)dpy; (void)shminfo;
    return False;
}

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
