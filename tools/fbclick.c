/* fbclick.exe: click a point of a Wine window without moving the pointer or taking focus (works on hidden and
 * unfocused windows). For FL's tools that have no command line, e.g. the Plugin Manager's "Find installed plugins".
 *
 *   fbclick.exe "TITLE PREFIX" X Y         click at client coordinates X,Y of the first top-level window whose
 *                                          title starts with TITLE PREFIX (case ignored)
 *   fbclick.exe "TITLE PREFIX" X Y post    post the messages instead of sending them (standard controls)
 *   fbclick.exe "TITLE PREFIX" --list      the window's child controls: class, text, position, size
 *   fbclick.exe "TITLE PREFIX" --wait S    wait up to S seconds for the window to exist
 *   fbclick.exe "TITLE PREFIX" --close     ask it to close (WM_CLOSE)
 *
 * The click goes to the deepest visible child under the point, in that child's coordinates. Image-Line's own
 * controls (TWPControl...) ignore posted mouse messages: they act on mouse-up only when it arrives in the same
 * synchronous sequence as mouse-down, so by default the messages are sent (SendMessage), not posted.
 * Must run in the same Wine session (wineserver) as the target: inside FL's sandbox (fl wine joins it).
 * Exit code: 0 done, 1 no such window, 2 usage. */
typedef void *HWND, *HANDLE; typedef int BOOL; typedef unsigned UINT; typedef unsigned long DWORD;
typedef __INT64_TYPE__ LPARAM; typedef __UINT64_TYPE__ WPARAM; typedef __INT64_TYPE__ LRESULT;
typedef struct { long x, y; } POINT;
typedef struct { long left, top, right, bottom; } RECT;
__declspec(dllimport) HANDLE __stdcall GetStdHandle(DWORD);
__declspec(dllimport) BOOL __stdcall WriteFile(HANDLE, const void *, DWORD, DWORD *, void *);
__declspec(dllimport) void __stdcall ExitProcess(UINT);
__declspec(dllimport) void __stdcall Sleep(DWORD);
__declspec(dllimport) char *__stdcall GetCommandLineA(void);
__declspec(dllimport) BOOL __stdcall EnumWindows(BOOL(__stdcall *)(HWND, LPARAM), LPARAM);
__declspec(dllimport) BOOL __stdcall EnumChildWindows(HWND, BOOL(__stdcall *)(HWND, LPARAM), LPARAM);
__declspec(dllimport) int __stdcall GetWindowTextA(HWND, char *, int);
__declspec(dllimport) int __stdcall GetClassNameA(HWND, char *, int);
__declspec(dllimport) BOOL __stdcall GetWindowRect(HWND, RECT *);
__declspec(dllimport) BOOL __stdcall IsWindowVisible(HWND);
__declspec(dllimport) BOOL __stdcall ScreenToClient(HWND, POINT *);
__declspec(dllimport) HWND __stdcall ChildWindowFromPointEx(HWND, POINT, UINT);
__declspec(dllimport) int __stdcall MapWindowPoints(HWND, HWND, POINT *, UINT);
__declspec(dllimport) BOOL __stdcall PostMessageA(HWND, UINT, WPARAM, LPARAM);
__declspec(dllimport) LRESULT __stdcall SendMessageA(HWND, UINT, WPARAM, LPARAM);
__declspec(dllimport) int __cdecl wsprintfA(char *, const char *, ...);

#define WM_CLOSE 0x10
#define WM_MOUSEMOVE 0x200
#define WM_LBUTTONDOWN 0x201
#define WM_LBUTTONUP 0x202
#define MK_LBUTTON 1
#define CWP_SKIPINVISIBLE 1
#define CWP_SKIPDISABLED 2

static void out(const char *s) { DWORD n = 0; const char *e = s; while (*e) e++; WriteFile(GetStdHandle((DWORD)-11), s, (DWORD)(e - s), &n, 0); }
static int lower(int c) { return c >= 'A' && c <= 'Z' ? c + 32 : c; }
static int starts(const char *s, const char *p) { while (*p) if (lower(*s++) != lower(*p++)) return 0; return 1; }
static int same(const char *a, const char *b) { while (*a && *a == *b) { a++; b++; } return *a == *b; }
static long num(const char *s) { long v = 0; int neg = *s == '-'; if (neg) s++; while (*s >= '0' && *s <= '9') v = v * 10 + (*s++ - '0'); return neg ? -v : v; }

/* argv from the command line: quoted or plain words */
static char *argv[8]; static int argc;
static void split(char *c) {
    while (*c && argc < 8) {
        while (*c == ' ' || *c == '\t') c++;
        if (!*c) break;
        if (*c == '"') { argv[argc++] = ++c; while (*c && *c != '"') c++; }
        else { argv[argc++] = c; while (*c && *c != ' ' && *c != '\t') c++; }
        if (*c) *c++ = 0;
    }
}

static const char *prefix; static HWND found;
static BOOL __stdcall find_top(HWND h, LPARAM p) {
    char t[512]; t[0] = 0; GetWindowTextA(h, t, 512);
    if (t[0] && starts(t, prefix)) { found = h; return 0; }
    return 1;
}
static BOOL __stdcall list_child(HWND h, LPARAM top) {
    char cls[128], text[256], line[600]; RECT r; POINT p;
    cls[0] = text[0] = 0; GetClassNameA(h, cls, 128); GetWindowTextA(h, text, 256); GetWindowRect(h, &r);
    p.x = r.left; p.y = r.top; ScreenToClient((HWND)top, &p);
    wsprintfA(line, "%s '%s' at %ld,%ld size %ldx%ld%s\n", cls, text, p.x, p.y, r.right - r.left, r.bottom - r.top,
              IsWindowVisible(h) ? "" : " (hidden)");
    out(line);
    return 1;
}

void mainCRTStartup(void) {
    split(GetCommandLineA());
    if (argc < 3) { out("usage: fbclick.exe \"TITLE PREFIX\" X Y [post] | --list | --wait S | --close\n"); ExitProcess(2); }
    prefix = argv[1];
    if (same(argv[2], "--wait") && argc > 3) {
        long ms = num(argv[3]) * 1000;
        for (long t = 0; t <= ms && !found; t += 250) { EnumWindows(find_top, 0); if (!found) Sleep(250); }
        ExitProcess(found ? 0 : 1);
    }
    EnumWindows(find_top, 0);
    if (!found) { out("no window titled "); out(prefix); out("\n"); ExitProcess(1); }
    if (same(argv[2], "--close")) { PostMessageA(found, WM_CLOSE, 0, 0); ExitProcess(0); }
    if (same(argv[2], "--list")) { EnumChildWindows(found, list_child, (LPARAM)found); ExitProcess(0); }
    if (argc < 4) ExitProcess(2);
    POINT p = {num(argv[2]), num(argv[3])};
    HWND target = found;
    for (;;) {  /* the deepest visible child under the point */
        HWND c = ChildWindowFromPointEx(target, p, CWP_SKIPINVISIBLE | CWP_SKIPDISABLED);
        if (!c || c == target) break;
        MapWindowPoints(target, c, &p, 1);
        target = c;
    }
    LPARAM lp = (LPARAM)((p.y & 0xFFFF) << 16 | (p.x & 0xFFFF));
    if (argc > 4 && same(argv[4], "post")) {
        PostMessageA(target, WM_MOUSEMOVE, 0, lp);
        PostMessageA(target, WM_LBUTTONDOWN, MK_LBUTTON, lp);
        Sleep(60);
        PostMessageA(target, WM_LBUTTONUP, 0, lp);
    } else {
        SendMessageA(target, WM_MOUSEMOVE, 0, lp);
        Sleep(50);
        SendMessageA(target, WM_MOUSEMOVE, 0, lp);
        SendMessageA(target, WM_LBUTTONDOWN, MK_LBUTTON, lp);
        Sleep(80);
        SendMessageA(target, WM_LBUTTONUP, 0, lp);
    }
    char cls[128], line[200]; cls[0] = 0; GetClassNameA(target, cls, 128);
    wsprintfA(line, "clicked %s at %ld,%ld\n", cls, p.x, p.y);
    out(line);
    ExitProcess(0);
}
