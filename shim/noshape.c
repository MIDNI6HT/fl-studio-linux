/* LD_PRELOAD shim for FL Studio under Wine/XWayland (see bin/fl).
 * Wine 11 cuts an X shape mask out of the fully transparent pixels of every per-pixel-alpha layered window
 * (FL's carrot splash, drag labels). Those windows already use a 32-bit ARGB visual whose alpha is correct,
 * but XWayland/Hyprland draw the cut-out area of a shaped window black. So drop bounding shape masks on
 * depth-32 windows only; regular window regions (XShapeCombineRectangles) and input shapes are untouched. */
#define _GNU_SOURCE
#include <dlfcn.h>

/* The few Xlib types and constants used here, declared directly (they are part of the stable X11 ABI) so the shim
 * builds with only a C compiler: no libX11/libXext development packages, which most distros don't install. */
typedef struct _XDisplay Display;
typedef unsigned long XID;
typedef XID Window, Pixmap, Drawable;
typedef int Bool, Status;
typedef struct XShmSegmentInfo XShmSegmentInfo;
#define False 0
#define None 0L
#define ShapeSet 0
#define ShapeBounding 0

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
    /* Looked up when called, never linked: this library is preloaded into every process in the sandbox (sh, wine's
     * tools), most without libX11, and distro builds link with -z now (Arch), which would make an undefined
     * XGetGeometry fail at load time ("symbol lookup error") in every one of them. */
    static void (*real)(Display *, Window, int, int, int, Pixmap, int);
    static Status (*get_geometry)(Display *, Drawable, Window *, int *, int *, unsigned *, unsigned *, unsigned *,
                                  unsigned *);
    if (!real) real = dlsym(RTLD_NEXT, "XShapeCombineMask");
    if (!get_geometry) get_geometry = dlsym(RTLD_DEFAULT, "XGetGeometry");
    if (!get_geometry) {                    /* libX11 loaded privately (RTLD_LOCAL): the copy this process has */
        void *x11 = dlopen("libX11.so.6", RTLD_LAZY | RTLD_NOLOAD);
        if (x11) get_geometry = dlsym(x11, "XGetGeometry");
    }
    if (kind == ShapeBounding && src != None && get_geometry) {
        Window root; int gx, gy; unsigned gw, gh, bw, depth;
        if (get_geometry(dpy, w, &root, &gx, &gy, &gw, &gh, &bw, &depth) && depth == 32) {
            real(dpy, w, kind, 0, 0, None, ShapeSet);   /* clear any previous mask: the alpha does the job */
            return;
        }
    }
    real(dpy, w, kind, x, y, src, op);
}
