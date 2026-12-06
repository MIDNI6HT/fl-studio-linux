typedef void* HWND; typedef int BOOL; typedef __INT64_TYPE__ LPARAM; typedef __UINT64_TYPE__ WPARAM;
__declspec(dllimport) void __stdcall ExitProcess(unsigned);
__declspec(dllimport) BOOL __stdcall EnumWindows(BOOL(__stdcall*)(HWND,LPARAM),LPARAM);
__declspec(dllimport) int __stdcall GetClassNameA(HWND,char*,int);
__declspec(dllimport) BOOL __stdcall IsWindowVisible(HWND);
__declspec(dllimport) BOOL __stdcall PostMessageA(HWND,unsigned,WPARAM,LPARAM);
static int eq(const char*a,const char*b){while(*a&&*a==*b){a++;b++;}return *a==*b;}
static BOOL __stdcall cb(HWND h,LPARAM p){char c[64];c[0]=0;GetClassNameA(h,c,64);if(IsWindowVisible(h)&&eq(c,"TMsgForm"))PostMessageA(h,0x10,0,0);return 1;}
void mainCRTStartup(void){EnumWindows(cb,0);ExitProcess(0);}
