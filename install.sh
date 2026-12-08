#!/usr/bin/env bash
# Install the fl launcher, its report tool, the XWayland transparency shim, the debugging tools, a desktop entry
# and (if FL is already installed) its icon. Everything goes under ~/.local; nothing needs root.
set -euo pipefail
cd "$(dirname "$0")"
BIN=${BIN:-$HOME/.local/bin}
LIB=${LIB:-$HOME/.local/lib/fl}
APPS=${XDG_DATA_HOME:-$HOME/.local/share}/applications

missing=()
for c in bwrap jq nsenter fc-list python3 make cc tar xz sha256sum awk; do command -v "$c" >/dev/null || missing+=("$c"); done
command -v curl >/dev/null || command -v wget >/dev/null || missing+=(curl)
if (( ${#missing[@]} )); then
  echo "missing commands: ${missing[*]}"
  echo "  Arch:          sudo pacman -S --needed bubblewrap jq util-linux fontconfig python base-devel curl xz ttf-liberation ttf-dejavu noto-fonts-cjk pipewire pipewire-jack"
  echo "  Debian/Ubuntu: sudo apt install bubblewrap jq util-linux fontconfig python3 build-essential curl xz-utils fonts-liberation fonts-dejavu-core fonts-noto-cjk pipewire-bin pipewire-jack"
  echo "  Fedora:        sudo dnf install bubblewrap jq util-linux fontconfig python3 gcc make curl xz liberation-sans-fonts dejavu-sans-fonts google-noto-sans-cjk-fonts pipewire-utils pipewire-jack-audio-connection-kit"
  echo "  openSUSE:      sudo zypper install bubblewrap jq gawk util-linux fontconfig python3 gcc make curl xz liberation-fonts dejavu-fonts noto-sans-cjk-fonts pipewire-tools pipewire-libjack-0_3"
  exit 1
fi
command -v pw-metadata >/dev/null || echo "note: no PipeWire tools (pw-metadata, pw-top): FL runs, without studio mode or xrun logging"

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

install -Dm644 hyprland/fl-studio.lua "${XDG_DATA_HOME:-$HOME/.local/share}/fl-studio-linux/hyprland/fl-studio.lua"   # fl doctor compares yours with it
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
  0. fl doctor                                        (checks everything and says how to fix what's missing)
  1. fl setup                                         (downloads the tested Wine build the first time, ~100 MB)
  2. fl install ~/Downloads/flstudio_win64_*.exe      (official installer from image-line.com)
  3. fl                                               (or launch "FL Studio" from your app menu)
  Optional: fl asio                                   (WineASIO: low-latency audio through PipeWire)
  Hyprland: copy hyprland/fl-studio.lua to ~/.config/hypr/ and add require("fl-studio") to hyprland.lua
MSG
