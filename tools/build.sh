#!/usr/bin/env bash
# Build wenum.exe, wclose.exe and fbclick.exe: tiny freestanding Win32 tools (no mingw needed, just clang + binutils).
#   wenum.exe   lists every top-level window Wine knows (class, title, visible, enabled, owner, style, rect) + children
#   wclose.exe  sends WM_CLOSE to visible Delphi message boxes (TMsgForm), e.g. an invisible modal dialog
#   fbclick.exe clicks a point of a window without the pointer or focus (fl scan-plugins: the Plugin Manager)
# Needs: clang, llvm-dlltool (llvm), ld with i386pep support (GNU binutils).
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
imp() { local dll=$1; shift; { echo "LIBRARY $dll.dll"; echo EXPORTS; printf '%s\n' "$@"; } >"$tmp/$dll.def"
        llvm-dlltool -m i386:x86-64 -d "$tmp/$dll.def" -l "$tmp/$dll.lib"; }
build() { local name=$1; shift
  clang --target=x86_64-pc-windows-gnu -O2 -c -ffreestanding -fno-stack-protector -fno-asynchronous-unwind-tables \
        -mno-stack-arg-probe -fno-builtin "$name.c" -o "$tmp/$name.o"
  ld -m i386pep --subsystem console -e mainCRTStartup -o "$name.exe" "$tmp/$name.o" "$@"
  echo "built tools/$name.exe"; }
imp kernel32 GetStdHandle WriteFile ExitProcess Sleep GetCommandLineA
imp user32 EnumWindows EnumChildWindows GetClassNameA GetWindowTextA IsWindowVisible IsWindowEnabled GetWindow \
    GetWindowLongA GetWindowRect GetWindowThreadProcessId wsprintfA PostMessageA SendMessageA ScreenToClient \
    ChildWindowFromPointEx MapWindowPoints
build wenum "$tmp/kernel32.lib" "$tmp/user32.lib"
build wclose "$tmp/kernel32.lib" "$tmp/user32.lib"
build fbclick "$tmp/kernel32.lib" "$tmp/user32.lib"
