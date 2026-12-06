# FL Studio on Linux (Wine, sandboxed, low latency, Hyprland/Wayland fixes)

Run **FL Studio 2026 / 2025 / 21 on Linux** with Wine: one command to set up, one to install, one to launch. Each fix
below is explained in [docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md).

- **`fl` launcher**: a dedicated Wine prefix, the official Image-Line installer, low-latency audio through
  PipeWire/WineASIO ("studio mode" forces the buffer size while FL runs and restores it after), a **bubblewrap
  sandbox** so FL and its plugins can't read your SSH keys, browser profiles or dotfiles, no network unless you ask,
  and a recorder that logs every session (crashes, xruns, Wine errors, which plugin was loading).
- **Fixes for errors you probably searched for**: FLEX "plugin could not be opened", "The driver was not enabled",
  clicks landing below the cursor, black boxes when dragging samples, a blank white window stealing input,
  FL covering your bar on Hyprland, sharps/flats missing, the installer hanging on Microsoft Edge WebView2.

Tested on: Arch Linux (Omarchy), Hyprland 0.56 (Wayland, FL through XWayland), PipeWire 1.6, kernel 7.2,
Wine 11.23 staging (Kron4ek wow64 build), FL Studio 2026 (26.1.7). The `fl` launcher, fonts and registry fixes are
not Hyprland-specific; the window rules are (PRs for other compositors welcome).

> FL Studio isn't officially supported on Linux. Use the official installer from
> [image-line.com](https://www.image-line.com/fl-studio-download/) with your license or the trial.

## Quick start

```sh
git clone https://github.com/y-essine/fl-studio-linux && cd fl-studio-linux
./install.sh                     # fl + fl-report into ~/.local/bin, shim + tools into ~/.local/lib/fl, app menu entry
```

1. **Wine**: FL Studio 26.1.4 and newer need **Wine 11.21 or newer** (older Wine fails the new installer certificate:
   `WINTRUST_DefaultVerify returning 80096004`; fixed by Wine
   [MR 11824](https://gitlab.winehq.org/wine/wine/-/merge_requests/11824)). Download a
   `wine-*-staging-amd64-wow64.tar.xz` from [Kron4ek/Wine-Builds](https://github.com/Kron4ek/Wine-Builds/releases)
   and unpack it into `~/.local/share/wine-builds/`. The default path is
   `~/.local/share/wine-builds/wine-11.23-staging-amd64-wow64`; for another version set `FL_WINE_BUILD=/path/to/it`.
2. `fl setup`: creates the prefix (`~/.local/share/wineprefixes/fl-studio`), adds the fonts FL and FLEX load by file
   name, sets up crash capture and turns off the Edge updater.
3. `fl install ~/Downloads/flstudio_win64_*.exe`: runs the installer in the sandbox (its folder is mounted read-only).
4. `fl`, or "FL Studio" in your app launcher. To sign in or register: `fl --online` once.
5. **Hyprland**: copy `hyprland/fl-studio.lua` to `~/.config/hypr/` and add `require("fl-studio")` to `hyprland.lua`.

Your projects, samples and presets live in `~/Music/FL` (FL's Documents folder). Override with `FL_MUSIC`.

## Commands

| Command | What it does |
|---|---|
| `fl` | launch FL (sandboxed, offline, XWayland, studio mode at 128 frames) |
| `fl -q 64` / `fl -q 256` | other buffer size (64 = 1.3 ms, 256 = 5.3 ms at 48 kHz) |
| `fl --online` | allow network (sign-in, registration, FL Cloud, plugin activation, FLEX pack downloads) |
| `fl --wayland` | Wine's native Wayland driver instead of XWayland (still loses FL dialogs in Wine 11) |
| `fl setup` | create or repair the prefix (fonts, crash capture, Edge updater off) |
| `fl install SETUP.exe` | run any installer (FL, VST plugins) in the prefix |
| `fl wine ARGS` | any Wine command in the prefix, e.g. `fl wine winecfg`, `fl wine regedit` |
| `fl shell` | a shell inside the sandbox: see exactly what FL can see |
| `fl windows` | list every window Wine has open for FL (find invisible / stuck dialogs) |
| `fl close-dialogs` | close FL's message boxes (an invisible modal dialog blocking every click) |
| `fl report` / `fl issues` / `fl sessions` | last session summary / recurring problems / history |
| `fl mark "crackle"` | timestamp "it just went wrong" into the session log (bind it to a key) |
| `fl hang` | FL frozen: dump every FL thread's backtrace |
| `fl stats` | live PipeWire view (quantum, DSP load, xruns) |
| `fl kill` | kill FL and everything in its prefix, restore audio settings |

## Troubleshooting (symptom → fix)

| Symptom / error message | Cause | Fix |
|---|---|---|
| **FLEX**: "Problems loading the project: 1 plugin(s) could not be opened", FLEX won't load or open | FLEX's engine opens `C:\windows\Fonts\Arialbd.ttf` and `Verdana.ttf` itself and crashes (null pointer) when they're missing; Wine ships no Microsoft fonts | `fl setup` (copies Liberation Sans / DejaVu or Noto Sans under those names) |
| **"The driver was not enabled"** at startup, the MIDI settings window opens by itself, MIDI inputs show **FAIL**, or "There is not enough memory available for this task (MIDI)" | FL auto-enables PipeWire's virtual ALSA sequencer ports (`PipeWire-System - input`, `PipeWire-RT-Event - input`), which can't be opened | Options → MIDI Settings → select each FAIL input → turn off **Enable**. Or with FL closed: `fl wine reg add "HKCU\Software\Image-Line\FL Studio 26\Devices\MIDI input\PipeWire-System - input" /v Enabled /d 0 /f` (same for `PipeWire-RT-Event - input`) |
| **Clicks land 40-50 px below the cursor** / you have to hover above an item to hit it (Hyprland, Sway, any tiling WM) | FL's main window asks for fullscreen; if the WM refuses, Wine ignores every later move and believes the window is at (0,0) | Hyprland: `hyprland/fl-studio.lua` sets "tiled fullscreen" (`fullscreen_state client=2, internal=0`). Other WMs: let FL be fullscreen, or give it the fullscreen state without resizing |
| **Black rectangle behind the sample name when dragging**, black box around the FL splash/logo | Wine 11 cuts a shape mask out of transparent layered windows; XWayland draws the cut-out black (the `ShapeLayeredWindows` registry option no longer does anything) | `noshape.so` shim, loaded automatically by `fl` in X11 mode (`./install.sh` builds it) |
| **Blank white/grey window** on top of FL, keyboard input goes nowhere | Delphi's hidden `TApplication` window, which Wine maps as a real window | Hyprland rules park it on a hidden workspace and make it unfocusable |
| **Drag and drop doesn't work** (samples onto the playlist), **X (close) buttons don't react** on Mixer/plugin windows | FL's untitled hint/drag windows took focus, so Wine cancelled the drag | Hyprland rules: untitled FL windows get `no_focus` |
| FL **covers the bar** (Waybar, ii...), you need fullscreen toggles to see it | borderless screen-sized window + fullscreen request | main window is tiled; its fullscreen/maximize requests are suppressed |
| **Menus open in the middle of the screen** | a "center floating windows" rule | don't center `fl64.exe` windows (FL positions its popups itself) |
| Dialog or plugin window **title bar hidden under the bar**, can't reach its X | FL places it at y=0 | rules push floating FL windows below the bar |
| **Sharps/flats (♯ ♭) missing** in note names | FL's font cache loads `msgothic.ttc` by file name | `fl setup` copies a free CJK `.ttc` (Noto Sans CJK) under that name. Don't download Microsoft's msgothic from random repos |
| **Installer hangs at the end** / Wine processes never exit | Microsoft Edge WebView2 / EdgeUpdate keeps running (forever when offline) | `fl` kills leftovers 15 s after FL exits; `fl setup` disables the `edgeupdate` services; `fl kill` stops everything |
| **App launcher does nothing** when FL is already running | second instance | `fl` focuses the running window instead (Hyprland) |
| Error dialogs are **invisible** but FL won't take clicks (native Wayland driver) | winewayland drops some modal dialog surfaces | use the default X11 mode; `fl close-dialogs` closes stuck message boxes |
| **Crackles / xruns** | buffer too small, CPU governor, other audio apps | `fl -q 256`, check `fl report` (xruns are logged with timestamps), `fl stats` |
| A plugin crashes FL | — | `fl report` shows which DLL was loading and a winedbg backtrace (`crash.txt`) |
| Need more detail from Wine | — | `FL_WINEDEBUG='fixme-all,+loaddll,+seh' fl` (exceptions with addresses go to the session's `wine.log`) |

## Low-latency audio (WineASIO + PipeWire)

`fl` sets PipeWire's `clock.force-quantum` while FL runs (default 128 frames, `fl -q N`) and restores the old value
when FL exits, even after a crash. With [WineASIO](https://github.com/wineasio/wineasio) set to *Fixed buffersize*,
FL's ASIO buffer follows it. Load the `ntsync` kernel module (`sudo modprobe ntsync`, Linux 6.14+) for faster Wine
synchronisation; `fl` warns when it's missing.

WineASIO in a Kron4ek build (what worked here, Arch):

```sh
# wineasio from the AUR provides wineasio64.dll + wineasio64.dll.so
W=~/.local/share/wine-builds/wine-11.23-staging-amd64-wow64/lib/wine
cp /usr/lib/wine/x86_64-windows/wineasio64.dll  $W/x86_64-windows/ && ln -sf wineasio64.dll    $W/x86_64-windows/wineasio.dll
cp /usr/lib/wine/x86_64-unix/wineasio64.dll.so  $W/x86_64-unix/    && ln -sf wineasio64.dll.so $W/x86_64-unix/wineasio.dll.so
cp /usr/lib/wine/x86_64-windows/wineasio64.dll ~/.local/share/wineprefixes/fl-studio/drive_c/windows/system32/
fl wine regsvr32 wineasio64.dll
fl wine reg add 'HKCU\Software\Wine\WineASIO' /v 'Fixed buffersize' /t REG_DWORD /d 1 /f
fl wine reg add 'HKCU\Software\Wine\WineASIO' /v 'Number of inputs' /t REG_DWORD /d 2 /f
fl wine reg add 'HKCU\Software\Wine\WineASIO' /v 'Number of outputs' /t REG_DWORD /d 2 /f
# then in FL: Options -> Audio settings -> Device: WineASIO
```

## The sandbox

FL runs in [bubblewrap](https://github.com/containers/bubblewrap):
- **Home folder:** empty, except the Wine build (read-only), the prefix, `~/Music/FL` and `fl`'s log folder. No SSH
  keys, GPG, browser profiles, repos or dotfiles.
- **System folders:** read-only.
- **Passed in:** only PipeWire, the X11 (or Wayland) socket, the GPU, `ntsync` and the ALSA sequencer (MIDI).
- **Environment:** cleared.
- **Network:** none unless you run `fl --online`.

Wine's `Z:` drive shows the sandbox, not your real `/`. Known gaps:
- X11 clients can snoop on other XWayland windows.
- The PipeWire socket also allows microphone capture.
- `fl --no-sandbox` runs FL unconfined, for debugging only.

## Files

```
bin/fl                     launcher (setup, install, sandbox, studio mode, session recorder, debugging commands)
bin/fl-report              turns a session's logs into summary.md/json, groups recurring issues
shim/noshape.c             LD_PRELOAD shim: no X shape masks on ARGB windows (black-box fix)
hyprland/fl-studio.lua     Hyprland window rules + hooks (tiling, click offset, hidden window, focus, below-bar)
tools/wenum.c, wclose.c    tiny Win32 tools behind `fl windows` / `fl close-dialogs` (build: tools/build.sh)
tools/extract-icon.py      FL's icon from your own FL64.exe into the icon theme (not redistributed here)
desktop/fl64.exe.desktop   app menu entry, named after FL's window class so docks show the right icon
docs/HOW-IT-WORKS.md       how each bug was found and why the fix works
```

## See also

- [Torbuntu/fl-studio-linux-setup](https://github.com/Torbuntu/fl-studio-linux-setup): a step-by-step guide with
  Bottles (GUI) instead of a script; tips on FL account sign-in through the browser (`x-scheme-handler/flstudio`).
- [Kron4ek/Wine-Builds](https://github.com/Kron4ek/Wine-Builds), [WineASIO](https://github.com/wineasio/wineasio).

Issues and PRs welcome, especially window rules for KDE/GNOME/Sway and reports from other distros.

<sub>Keywords: FL Studio Linux, FL Studio Wine, FL Studio 2026 Linux, FL Studio 2025 Linux, FL Studio 21 Linux,
FL Studio Arch Linux, FL Studio Ubuntu, FL Studio Fedora, FL Studio Hyprland, FL Studio Wayland, FL Studio XWayland,
FL Studio PipeWire, FL Studio WineASIO, FL Studio low latency Linux, FL Studio Bottles alternative, FL Studio Omarchy,
FLEX not working Wine, FLEX could not be opened, Problems loading the project plugin could not be opened,
The driver was not enabled FL Studio, FL Studio MIDI FAIL PipeWire-System, FL Studio click offset, FL Studio mouse
offset Wine, FL Studio black box drag, FL Studio black rectangle transparency, FL Studio blank white window Wine,
FL Studio covers waybar, FL Studio Edge WebView2 installer hang, WINTRUST_DefaultVerify 80096004, Image-Line Linux,
music production Linux, DAW on Linux.</sub>
