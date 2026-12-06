typedef void* HANDLE; typedef HANDLE HWND; typedef int BOOL; typedef unsigned long DWORD; typedef long LONG; typedef __INT64_TYPE__ LPARAM;
typedef struct { LONG l,t,r,b; } RECT;
__declspec(dllimport) HANDLE __stdcall GetStdHandle(DWORD);
__declspec(dllimport) BOOL __stdcall WriteFile(HANDLE,const void*,DWORD,DWORD*,void*);
__declspec(dllimport) void __stdcall ExitProcess(unsigned);
__declspec(dllimport) BOOL __stdcall EnumWindows(BOOL(__stdcall*)(HWND,LPARAM),LPARAM);
__declspec(dllimport) BOOL __stdcall EnumChildWindows(HWND,BOOL(__stdcall*)(HWND,LPARAM),LPARAM);
__declspec(dllimport) int __stdcall GetClassNameA(HWND,char*,int);
__declspec(dllimport) int __stdcall GetWindowTextA(HWND,char*,int);
__declspec(dllimport) BOOL __stdcall IsWindowVisible(HWND);
__declspec(dllimport) BOOL __stdcall IsWindowEnabled(HWND);
__declspec(dllimport) HWND __stdcall GetWindow(HWND,unsigned);
__declspec(dllimport) LONG __stdcall GetWindowLongA(HWND,int);
__declspec(dllimport) BOOL __stdcall GetWindowRect(HWND,RECT*);
__declspec(dllimport) DWORD __stdcall GetWindowThreadProcessId(HWND,DWORD*);
__declspec(dllimport) int __cdecl wsprintfA(char*,const char*,...);
static HANDLE out;
static void put(const char*s){DWORD n=0;int l=0;while(s[l])l++;WriteFile(out,s,l,&n,0);}
static void desc(HWND h,const char*pre){char c[128],t[256],b[600];RECT r;DWORD pid=0;
 c[0]=t[0]=0;GetClassNameA(h,c,128);GetWindowTextA(h,t,256);GetWindowRect(h,&r);GetWindowThreadProcessId(h,&pid);
 wsprintfA(b,"%s%p pid=%lu vis=%d en=%d owner=%p style=%08lx ex=%08lx rect=%ld,%ld %ldx%ld class='%s' text='%s'\r\n",pre,h,pid,IsWindowVisible(h),IsWindowEnabled(h),GetWindow(h,4),(unsigned long)GetWindowLongA(h,-16),(unsigned long)GetWindowLongA(h,-20),r.l,r.t,r.r-r.l,r.b-r.t,c,t);put(b);}
static BOOL __stdcall child(HWND h,LPARAM p){desc(h,"    child ");return 1;}
static BOOL __stdcall top(HWND h,LPARAM p){if(!IsWindowVisible(h))return 1;desc(h,"TOP ");EnumChildWindows(h,child,0);return 1;}
void mainCRTStartup(void){out=GetStdHandle((DWORD)-11);EnumWindows(top,0);ExitProcess(0);}
