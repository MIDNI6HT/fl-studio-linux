#!/usr/bin/env bash
# Install the fl launcher, its report tool, the XWayland transparency shim, the debugging tools, a desktop entry
# and (if FL is already installed) its icon. Everything goes under ~/.local; nothing needs root.
set -euo pipefail
cd "$(dirname "$0")"
BIN=${BIN:-$HOME/.local/bin}
LIB=${LIB:-$HOME/.local/lib/fl}
APPS=${XDG_DATA_HOME:-$HOME/.local/share}/applications

missing=()
for c in bwrap jq nsenter pw-metadata pw-top fc-list python3 make cc; do command -v "$c" >/dev/null || missing+=("$c"); done
if (( ${#missing[@]} )); then
  echo "missing commands: ${missing[*]}"
  echo "  Arch: sudo pacman -S bubblewrap jq util-linux pipewire fontconfig python base-devel ttf-liberation"
  echo "  Debian/Ubuntu: sudo apt install bubblewrap jq util-linux pipewire-bin fontconfig python3 build-essential fonts-liberation"
  echo "  Fedora: sudo dnf install bubblewrap jq util-linux pipewire-utils fontconfig python3 gcc make liberation-sans-fonts"
  exit 1
fi

install -Dm755 bin/fl "$BIN/fl"
install -Dm755 bin/fl-report "$BIN/fl-report"
install -Dm755 bin/fl-reg "$BIN/fl-reg"
echo "installed $BIN/fl, $BIN/fl-report and $BIN/fl-reg"

make -C shim -s PREFIX="$LIB" install && echo "installed $LIB/noshape.so (fixes black boxes behind transparent windows)"

if command -v clang >/dev/null && command -v llvm-dlltool >/dev/null && command -v ld >/dev/null; then
  tools/build.sh >/dev/null && install -m755 tools/wenum.exe tools/wclose.exe tools/fbclick.exe "$LIB/" \
    && echo "installed fl windows / fl close-dialogs / fl scan-plugins tools"
else
  echo "skipped wenum.exe/wclose.exe/fbclick.exe (needs clang + llvm + binutils): fl windows / fl close-dialogs /" \
       "fl scan-plugins won't work"
fi

install -Dm644 desktop/fl64.exe.desktop "$APPS/fl64.exe.desktop"
sed -i "s|^Exec=fl$|Exec=$BIN/fl|" "$APPS/fl64.exe.desktop"
echo "installed $APPS/fl64.exe.desktop"

if python3 -c 'import pefile, PIL' 2>/dev/null; then
  python3 tools/extract-icon.py 2>/dev/null || echo "icon: install FL first, then run: python3 tools/extract-icon.py"
elif command -v uv >/dev/null; then
  uv run -q --no-project --with pefile --with pillow python3 tools/extract-icon.py 2>/dev/null \
    || echo "icon: install FL first, then rerun ./install.sh"
else
  echo "icon: pip install pefile pillow, then: python3 tools/extract-icon.py"
fi

case ":$PATH:" in *":$BIN:"*) ;; *) echo "note: add $BIN to your PATH";; esac
cat <<MSG

Next:
  1. Wine build: download a Kron4ek *staging-amd64-wow64* build (Wine >= 11.21 for FL 2025.x/2026) and unpack it to
     ~/.local/share/wine-builds/  (or set FL_WINE_BUILD=/path/to/it)
  2. fl setup
  3. fl install ~/Downloads/flstudio_win64_*.exe      (official installer from image-line.com)
  4. fl                                               (or launch "FL Studio" from your app menu)
  Hyprland: copy hyprland/fl-studio.lua to ~/.config/hypr/ and add require("fl-studio") to hyprland.lua
MSG
