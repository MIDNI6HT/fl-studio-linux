#!/bin/sh
cat <<'MSG'
FL Studio, as your user (not root):
  fl doctor                                      check everything, with fixes
  fl setup                                       downloads the tested Wine build (~100 MB), creates the prefix
  fl install ~/Downloads/flstudio_win64_*.exe    the official installer from image-line.com
  fl                                             or "FL Studio" in your app menu; fl --online once to sign in
Optional: fl asio (WineASIO, low latency through PipeWire; needs gcc, make)
Hyprland: copy /usr/share/fl-studio-linux/hyprland/fl-studio.lua to ~/.config/hypr/ and require("fl-studio")
MSG
