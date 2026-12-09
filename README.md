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
- **Registry tools for plugins that won't load**: `fl --regtrace` lists the registry keys and values each plugin DLL
  looked for and didn't find. `fl install` shows what an installer wrote and where. `fl reg` recreates or moves the
  keys (with a check that refuses autostart keys). Also: how to extract installers that won't run under Wine.

Works on any distro with bubblewrap: the install steps (each distro's packages, `./install.sh`, `fl setup` building
the prefix inside the sandbox) are tested in containers on **Arch, Debian 12, Fedora 41, openSUSE Tumbleweed and
Ubuntu 24.04**. FL Studio itself is tested daily on Arch Linux (Omarchy), Hyprland 0.56 (Wayland, FL through
XWayland), PipeWire 1.6, kernel 7.2, Wine 11.23 staging (Kron4ek wow64 build), FL Studio 2026 (26.1.7). The `fl`
launcher, fonts and registry fixes work on any desktop; the window rules are Hyprland's (PRs for other compositors
welcome). Running it on another distro or desktop? An issue saying what worked helps the next person.

> FL Studio isn't officially supported on Linux. Use the official installer from
> [image-line.com](https://www.image-line.com/fl-studio-download/) with your license or the trial.

## Quick start

**1. Install fl**, the easiest way for your distro:

| Distro | Install |
|---|---|
| Debian, Ubuntu, Mint, Pop!_OS | download `fl-studio-linux_*_amd64.deb` from [Releases](https://github.com/y-essine/fl-studio-linux/releases/latest), then `sudo apt install ./fl-studio-linux_*_amd64.deb` |
| Fedora, Nobara | download `fl-studio-linux-*.x86_64.rpm` from [Releases](https://github.com/y-essine/fl-studio-linux/releases/latest), then `sudo dnf install ./fl-studio-linux-*.x86_64.rpm` |
| openSUSE | the same `.rpm`, then `sudo zypper install --allow-unsigned-rpm ./fl-studio-linux-*.x86_64.rpm` |
| Arch, Manjaro, EndeavourOS, CachyOS | `git clone https://github.com/y-essine/fl-studio-linux && cd fl-studio-linux/aur && makepkg -si` |
| Anything else | from source, below |

The packages pull in everything fl needs. From source instead (any distro, installs into `~/.local`, no root):

```sh
sudo pacman -S --needed bubblewrap jq util-linux fontconfig python base-devel curl xz ttf-liberation ttf-dejavu noto-fonts-cjk pipewire pipewire-jack   # Arch
sudo apt install bubblewrap jq util-linux fontconfig python3 build-essential curl xz-utils fonts-liberation fonts-dejavu-core fonts-noto-cjk pipewire-bin pipewire-jack   # Debian, Ubuntu
sudo dnf install bubblewrap jq util-linux fontconfig python3 gcc make curl xz liberation-sans-fonts dejavu-sans-fonts google-noto-sans-cjk-fonts pipewire-utils pipewire-jack-audio-connection-kit   # Fedora
sudo zypper install bubblewrap jq gawk util-linux fontconfig python3 gcc make curl xz liberation-fonts dejavu-fonts noto-sans-cjk-fonts pipewire-tools pipewire-libjack-0_3   # openSUSE
git clone https://github.com/y-essine/fl-studio-linux && cd fl-studio-linux && ./install.sh
```

**2. Set up FL Studio**, as your user:

```sh
fl doctor                                       # checks everything fl needs and prints the fix for anything missing
fl setup                                        # downloads the tested Wine build (~100 MB, checksum-verified), creates the prefix
fl install ~/Downloads/flstudio_win64_*.exe     # the official installer, run in the sandbox
fl                                              # or "FL Studio" in your app menu; fl --online once to sign in
fl asio                                         # optional: WineASIO, low-latency audio through PipeWire
```

Something wrong? Run `fl doctor` first; when you [open an issue](https://github.com/y-essine/fl-studio-linux/issues/new/choose),
paste its output.

- `fl setup` creates the prefix (`~/.local/share/wineprefixes/fl-studio`), adds the fonts FL and FLEX load by file
  name, sets up crash capture and turns off the Edge updater. The Wine build is Kron4ek's
  `wine-11.23-staging-amd64-wow64`; FL Studio 26.1.4 and newer need Wine 11.21 or newer (older Wine fails the
  installer's certificate: `WINTRUST_DefaultVerify returning 80096004`, fixed by
  [MR 11824](https://gitlab.winehq.org/wine/wine/-/merge_requests/11824)). For another build: `FL_WINE_BUILD=/path`.
- **Hyprland**: copy `hyprland/fl-studio.lua` (packages: `/usr/share/fl-studio-linux/hyprland/`) to `~/.config/hypr/` and add `require("fl-studio")` to `hyprland.lua`.
  To give FL a workspace of its own, set `FL_STUDIO_WORKSPACE = "2"` (any workspace name) before that line: FL and
  all its windows (plugins, dialogs) open there, silently, wherever you are, and stay out of your way when a
  script or agent starts FL. Without it, FL opens on the active workspace.

Your projects, samples and presets live in `~/Music/FL` (FL's Documents folder). Override with `FL_MUSIC`.

## Commands

| Command | What it does |
|---|---|
| `fl` | launch FL (sandboxed, offline, XWayland, studio mode at 128 frames) |
| `fl -q 64` / `fl -q 256` | other buffer size (64 = 1.3 ms, 256 = 5.3 ms at 48 kHz) |
| `fl --online` | allow network (sign-in, registration, FL Cloud, plugin activation, FLEX pack downloads) |
| `fl --wayland` | Wine's native Wayland driver instead of XWayland (still loses FL dialogs in Wine 11) |
| `fl doctor` | check everything fl needs (sandbox, display, Wine, prefix, fonts, audio, MIDI), with the fix for each problem for your distro |
| `fl setup` | download the tested Wine build (first time), create or repair the prefix (fonts, crash capture, Edge updater off) |
| `fl asio` | build WineASIO against the Wine build, install and register it, set it to follow `fl -q` |
| `fl install SETUP.exe` | run any installer (FL, VST plugins) in the prefix, then show what it wrote to the registry |
| `fl --regtrace` | launch FL logging every registry lookup; on exit, list what plugins looked for and didn't find (also `fl --regtrace install X.exe`, `fl --regtrace wine X.exe`) |
| `fl reg ...` | registry tools: `misses`, `find`, `import`, `mirror`, `copy-from`, `export`, `add`/`query`/`delete` ([details](#plugins-installers-and-the-registry)) |
| `fl wine ARGS` | any Wine command in the prefix, e.g. `fl wine winecfg`, `fl wine regedit` (joins FL's sandbox while FL runs) |
| `fl shell` | a shell inside the sandbox: see exactly what FL can see |
| `fl scan-plugins` | register newly installed plugins: runs FL's Plugin Manager, clicks "Find installed plugins" for you, closes it when the scan is done |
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
| The main window **comes up floating** (or floats again after moving it to another workspace), clicks land offset | Wine gives FL's borderless main window a fixed size (min = max size hints) and Hyprland floats fixed-size windows when it lays them out again; a launcher placing FL's first window (TApplication) left the main one on the active workspace | `fl-studio.lua`: `no_max_size` on the main window, the default float rule doesn't match it, the open hook tiles it and puts it where FL's first window went, and the fullscreen state is set again after a workspace move |
| FL **covers the bar** (Waybar, ii...), you need fullscreen toggles to see it | borderless screen-sized window + fullscreen request | main window is tiled; its fullscreen/maximize requests are suppressed |
| **Menus open in the middle of the screen** | a "center floating windows" rule | don't center `fl64.exe` windows (FL positions its popups itself) |
| Dialog or plugin window **title bar hidden under the bar**, can't reach its X | FL places it at y=0 | rules push floating FL windows below the bar |
| **Sharps/flats (♯ ♭) missing** in note names | FL's font cache loads `msgothic.ttc` by file name | `fl setup` copies a free CJK `.ttc` (Noto Sans CJK) under that name. Don't download Microsoft's msgothic from random repos |
| **`fl setup` hangs for minutes**, then `wine: could not load kernel32.dll, status c0000135`; the output has `X Error of failed request: BadValue` ... `130 (MIT-SHM)` ... `X_ShmPutImage` (seen on CachyOS) | The sandbox has its own SysV IPC namespace, where shared-memory ids start again at 0. When the host has a segment with the same id that the X server may attach (CachyOS: `ananicy-cpp` keeps a world-readable one, see `ipcs -m`), XWayland attaches that one instead of Wine's, and Wine's first draw kills `wineboot` halfway through creating the prefix | `noshape.so` makes Wine skip X shared memory (`./install.sh` builds it). If `fl setup` already failed this way, delete that half-made prefix (`~/.local/share/wineprefixes/fl-studio`, nothing is installed in it yet) and run `fl setup` again |
| **Installer hangs at the end** / Wine processes never exit | Microsoft Edge WebView2 / EdgeUpdate keeps running (forever when offline) | `fl` kills leftovers 15 s after FL exits; `fl setup` disables the `edgeupdate` services; `fl kill` stops everything |
| `fl setup` or `fl` prints **"Authorization required"**, then **"no driver could be loaded"** (nodrv) | the X server wants the `$XAUTHORITY` cookie (KDE's and GNOME's XWayland, Xorg started by GDM, SDDM or LightDM) | `fl` passes the cookie file into the sandbox (read only) whenever `$XAUTHORITY` or `~/.Xauthority` exists; if your display manager keeps it elsewhere, `export XAUTHORITY=/path/to/it` |
| **`bwrap: setting up uid map: Permission denied`** or `No permissions to create new namespace` (Ubuntu 23.10+, some hardened kernels) | unprivileged user namespaces are restricted (AppArmor's `apparmor_restrict_unprivileged_userns`, or `kernel.unprivileged_userns_clone=0`) | `fl doctor` prints the fix. Ubuntu: an AppArmor profile that lets only bubblewrap create namespaces, `/etc/apparmor.d/fl-bwrap`: `abi <abi/4.0>, include <tunables/global> profile fl-bwrap /usr/bin/bwrap flags=(unconfined) { userns, }`, loaded with `sudo apparmor_parser -r /etc/apparmor.d/fl-bwrap` (the same rule Ubuntu ships for Chrome and others; not yet tested on Ubuntu itself). Weaker, for every program: `sudo sysctl kernel.apparmor_restrict_unprivileged_userns=0`. Last resort: `fl --no-sandbox` |
| **App launcher does nothing** when FL is already running | second instance | `fl` focuses the running window instead (Hyprland) |
| Error dialogs are **invisible** but FL won't take clicks (native Wayland driver) | winewayland drops some modal dialog surfaces | use the default X11 mode; `fl close-dialogs` closes stuck message boxes |
| **Crackles / xruns** | buffer too small, CPU governor, other audio apps | `fl -q 256`, check `fl report` (xruns are logged with timestamps), `fl stats` |
| **Plugin scans fine but won't open**, opens with no sound / no presets / "content not found", asks for a serial again every time, or says it isn't installed | the plugin DLL reads a registry key at load time (install folder, content/samples folder, license) that its installer wrote somewhere else or never wrote | `fl --regtrace`, open the plugin, quit FL: you get the keys it looked for and a `.reg` template. See [Plugins, installers and the registry](#plugins-installers-and-the-registry) |
| **Plugin installer "finishes" but the plugin can't find its stuff**, or the installer errors out / crashes under Wine | a 32-bit installer wrote under `Wow6432Node` (64-bit plugins don't look there), installed "for me" (HKCU) when the plugin reads HKLM, ran in another prefix (`~/.wine`), or died before writing anything | `fl install` prints the keys it wrote, with the fix (`fl reg mirror ...`). If it won't run: [extract it instead](#when-the-installer-wont-run-extract-it) |
| A plugin crashes FL | — | `fl report` shows which DLL was loading and a winedbg backtrace (`crash.txt`) |
| Need more detail from Wine | — | `FL_WINEDEBUG='fixme-all,+loaddll,+seh' fl` (exceptions with addresses go to the session's `wine.log`) |

## Low-latency audio (WineASIO + PipeWire)

`fl` sets PipeWire's `clock.force-quantum` while FL runs (default 128 frames, `fl -q N`) and restores the old value
when FL exits, even after a crash. With [WineASIO](https://github.com/wineasio/wineasio) set to *Fixed buffersize*,
FL's ASIO buffer follows it. Load the `ntsync` kernel module (`sudo modprobe ntsync`, Linux 6.14+) for faster Wine
synchronisation; `fl` warns when it's missing.

`fl asio` sets up WineASIO: it downloads WineASIO 1.3.0 (checksum-verified), builds it with the Wine build's own
`winegcc` and headers (needs `gcc` and `make`), installs it into the Wine build and the prefix, registers it and sets
it to *Fixed buffersize* with 2 inputs and 2 outputs. Then in FL: Options → Audio settings → Device: **WineASIO**.

WineASIO talks to JACK; with PipeWire's JACK library (`pipewire-jack`, in the package lines above) no JACK server is
needed. On Debian and Ubuntu that library isn't the default `libjack.so.0` (JACK's is): `fl` points FL at PipeWire's
(`/usr/lib/x86_64-linux-gnu/pipewire-0.3/jack`), the way `pw-jack` does. Without PipeWire (PulseAudio only) FL still
runs, with Wine's own audio and without studio mode.

## Installing VST plugins

Which plugins and installers work under Wine, and the known fixes: [docs/PLUGINS.md](docs/PLUGINS.md).

**Your Linux plugins don't load in FL.** FL is a Windows program, so it needs the Windows build of each plugin
(`.dll` or `.vst3` with `x86_64-win` inside), even if the same plugin is installed for Bitwig, Reaper or Ardour.
Most free plugins publish both (Dexed, Surge XT, Vital, Dragonfly Reverb, TAL, Odin 2...). Linux-only plugins
(LSP, most LV2) can't be used in FL.

1. **Installer (`.exe`/`.msi`):** `fl install ~/Downloads/Plugin-Setup.exe`. It runs in FL's prefix and shows what
   it wrote to the registry.
2. **Zip with a `.vst3` folder:** copy the folder into the prefix's standard VST3 folder, the one FL searches:
   ```sh
   cp -r Plugin.vst3 ~/.local/share/wineprefixes/fl-studio/drive_c/Program\ Files/Common\ Files/VST3/
   ```
   VST2 `.dll`s go in `.../drive_c/Program Files/Common Files/VST2/`. Some plugins ship a data folder too: read
   their README. Surge XT wants its `SurgeXTData` in `drive_c/ProgramData/Surge XT`, for example.
3. **Register them:** `fl scan-plugins`. This is FL's own "Find installed plugins", but unattended. It works with FL
   open or closed. New plugins show up in FL's browser under Plugin database > Installed > New, and in the
   Channel rack's add menu.

`fl scan-plugins` clicks the Plugin Manager's button for you with `fbclick.exe`, a tiny tool that clicks inside a Wine
window without moving your pointer or taking focus (see [how it works](docs/HOW-IT-WORKS.md#scanning-plugins-unattended-fl-scan-plugins)).
If a plugin scans but won't open, see the next section.

## Plugins, installers and the registry

Plugin installers write registry keys, and some plugins (mostly VST2 DLLs) read those keys when FL loads them: where
they're installed, where their samples/presets/wavetables live, their license or serial, a version. On Windows that
works. Under Wine it often doesn't, and the plugin rarely says why: it scans fine in Plugin Manager, then won't open,
or opens with no content, or asks for activation every time. Official installers do this, and repackaged or
community-made installers do it more often.

How the keys end up missing:
- **32-bit installer, 64-bit plugin.** A 32-bit installer writing `HKLM\Software\Vendor` actually writes
  `HKLM\Software\Wow6432Node\Vendor` (WoW64 registry redirection, same as Windows). A 64-bit plugin reading
  `HKLM\Software\Vendor` doesn't find it. The reverse happens with 32-bit plugins (FL runs them in its bridge).
- **HKCU vs HKLM.** Installed "just for me" (HKCU), but the plugin only reads HKLM, or the other way round.
- **Wrong prefix.** The installer was double-clicked or run with plain `wine`, so it went to `~/.wine` instead of
  FL's prefix. Always use `fl install`.
- **The installer died before writing** (needs .NET, a VC++ runtime, network for activation, or a Windows version check).
- **Hand-written keys with typos**, or the wrong value type (REG_SZ vs REG_DWORD).

### 1. Find what the plugin is looking for

```sh
fl --regtrace            # open the plugin (or the project that fails), then quit FL
```

After FL exits you get every failed lookup, grouped by the DLL that made it, with hints:

```
Synth_x64.dll  64-bit  C:\Program Files\VSTPlugins\Synth_x64.dll
  missing key    HKLM\Software\Vendor\Synth
      -> found at HKLM\Software\Wow6432Node\Vendor\Synth: the other 32/64-bit view (a 32-bit installer + 64-bit plugin, or the reverse)
  missing value  HKCU\Software\Vendor\Synth  "ContentPath"
template: ~/.local/state/fl/sessions/<date>/regfix.reg  (edit, then: fl reg import ...)
```
(Vendor and plugin names are placeholders.)

- **Template:** `regfix.reg` holds what was missing. It's pre-filled when the data exists somewhere else (other view,
  other hive, another Wine prefix); otherwise each entry is a `TODO` for you to fill in.
- **Filtering:** lookups by Wine itself and normal Windows/Microsoft probes are hidden; FL's own lookups are listed
  last (FL probes lots of optional settings, so misses there are mostly normal). `fl reg misses --all` shows
  everything, `--module NAME` one DLL.
- **Run it again after each fix.** A plugin that can't open its key never asks for the values inside it, so each
  fix can reveal the next lookup.
- **Other programs:** `fl --regtrace wine "C:\Program Files\Vendor\Tool.exe"` traces a standalone app or activation
  tool; `fl reg misses SESSION` re-reads an older trace.

### 2. See what an installer wrote

`fl install SETUP.exe` compares the registry before and after and prints it (saved in `~/.local/state/fl/installs/`):

```
registry: 3 key(s) added, 0 changed, 0 removed
  + HKLM\Software\Wow6432Node\Vendor\Synth
      "InstallDir"="C:\\Program Files (x86)\\Vendor\\Synth"
note: 1 new key(s) are in the 32-bit view (Wow6432Node): a 32-bit installer wrote them. ...
        fl reg mirror 'HKLM\Software\Wow6432Node\Vendor\Synth'
```

- **Failed writes:** `fl --regtrace install SETUP.exe` also logs every registry call the installer made, including
  writes that failed.
- **Autostart warning:** the diff warns if the installer added autostart/persistence keys (`Run`, services...).

### 3. Make the keys yourself

```sh
fl reg import regfix.reg                       # the template from step 1, after you've checked it
fl reg mirror 'HKLM\Software\Wow6432Node\Vendor\Synth'   # copy a key to the other 32/64-bit view
fl reg copy-from ~/.wine 'HKLM\Software\Vendor\Synth'     # the installer ran in the wrong prefix
fl reg find synth                              # where is it? searches FL's prefix, ~/.wine and sibling prefixes
fl reg add 'HKLM\Software\Vendor\Synth' /v InstallDir /d 'C:\Program Files\Vendor\Synth' /f
fl reg add 'HKLM\Software\Vendor\Synth' /v Version /t REG_DWORD /d 3 /f /reg:32     # 32-bit plugin's view
fl reg query 'HKLM\Software\Vendor\Synth'
```

Rules that save time:
- **Paths:** use Windows paths (`C:\...`) as the plugin sees them, and point them at folders that exist in the
  prefix (`~/.local/share/wineprefixes/fl-studio/drive_c/...`) or under `~/Music/FL`. The sandbox can't see the rest
  of your home.
- **Which view:** 64-bit plugins read the plain path, 32-bit ones read `Wow6432Node`. `HKCU\Software` is shared by
  both.
- **When FL reads them:** keys are read when the plugin loads. Close and reopen the plugin (or FL) after a change.
  `fl reg` works while FL runs, in the same Wine session.
- **Safety:** `fl reg import` refuses autostart and persistence keys (`Run`/`RunOnce`, services, `Winlogon`, Image
  File Execution Options, policies, `AppInit_DLLs`...). No plugin needs those. It also flags COM-server and
  file-association keys for review. `--force` overrides, but read the file first, especially a `.reg` you
  downloaded.
- **Encoding:** `.reg` files can be UTF-8; `fl reg import` re-encodes them to UTF-16, because Wine's `reg import`
  reads UTF-8 as ANSI and mangles accented paths.

### When the installer won't run: extract it

Many installers are archives with a script. Extracting runs none of the installer's code, so it also gets you past
installers that crash under Wine, refuse to run offline, insist on a Windows version, or are a repackage you'd rather
not execute. Work in an empty folder.

| Installer (how to tell) | Tool | Command |
|---|---|---|
| **Inno Setup** (`innoextract -i setup.exe` recognizes it; "Inno Setup" in the file's strings) | [innoextract](https://constexpr.org/innoextract/) (`pacman -S innoextract`, `apt install innoextract`) | `innoextract -e -d out setup.exe` (folders named after Inno constants: `app` = the install folder, `commonpf64`, `cf`...). `-l` lists, `--password` for protected ones. Very new Inno versions may need a newer innoextract build |
| **NSIS** ("Nullsoft" in the strings) | 7-Zip (`pacman -S 7zip`, `apt install 7zip`) | `7z x -oout setup.exe`. Some older 7-Zip releases also write the script as `[NSIS].nsi`: its `WriteRegStr`/`WriteRegDWORD` lines are the registry entries |
| **MSI** (`.msi`, or an .exe that unpacks one into `%TEMP%`) | msitools (`pacman -S msitools`, `apt install msitools`) | `msiextract -C out setup.msi` (files), `msiinfo export setup.msi Registry` (the registry entries, see below). Or Wine's own: `fl wine msiexec /a setup.msi /qb TARGETDIR='C:\extracted'` |
| **InstallShield** (`data1.cab` + `data1.hdr` inside) | unshield (`pacman -S unshield`, `apt install unshield`) | `unshield -d out x data1.cab` |
| **.cab**, Microsoft self-extractors | cabextract | `cabextract -d out file.exe` |
| **zip / 7z / RAR self-extractors**, anything else | bsdtar (libarchive, usually installed), 7-Zip | `bsdtar -xf setup.exe -C out` or `7z x -oout setup.exe` |

Then:
- **Plugin files:** copy the DLL into the prefix: VST2 into `drive_c/Program Files/VSTPlugins/` (or wherever your FL
  Plugin Manager scans), VST3 bundles into `drive_c/Program Files/Common Files/VST3/`. Copy content folders where
  the plugin expects them.
- **Registry:** recreate the installer's entries by hand, and only the plugin's own keys (usually
  `Software\<Vendor>\<Product>`), then rescan in Plugin Manager.

Where the installer keeps its registry entries:
- **MSI:** `msiinfo export setup.msi Registry` prints the Registry table (columns `Registry Root Key Name Value
  Component_`):
  - `Root`: 0 = HKCR, 1 = HKCU, 2 = HKLM, 3 = HKU, -1 = HKLM for an all-users install, HKCU otherwise.
  - Values: `[INSTALLDIR]`-style values are MSI properties, so substitute the real folder. `#123` is a DWORD, `#x...`
    binary, `#%...` an expandable string. A `Name` of `+`, `-` or `*` creates/deletes the key itself.
- **NSIS:** the `[NSIS].nsi` script, if your 7-Zip wrote one (`WriteRegStr HKLM "Software\Vendor" "Path" "$INSTDIR"`).
- **Inno Setup:** innoextract doesn't print the `[Registry]` section. Either:
  - **Throwaway prefix:** run the installer once in a test prefix and read the diff, then copy only the keys you
    want:
    ```sh
    export FL_PREFIX=/tmp/fl-test; fl setup && fl install setup.exe     # diff printed at the end
    unset FL_PREFIX; fl reg copy-from /tmp/fl-test 'HKLM\Software\Vendor\Synth'
    ```
  - **innounp** (a Windows tool, `innounp -x -m setup.exe` writes `install_script.iss`), run sandboxed with
    `fl wine`.
- **Anything:** the throwaway-prefix diff works for every installer type, and `fl --regtrace` on the plugin tells
  you what it actually reads, which is what matters.

Getting a stubborn installer to run instead:
- **.NET installer** (crashes at once; `mscoree` in `fl install`'s log): `fl` turns Wine Mono off. Run
  `FL_DLLOVERRIDES="winemenubuilder.exe=d" fl install setup.exe` with Wine Mono installed in the prefix.
- **"MSVCP140.dll / VCRUNTIME140.dll not found"**: `fl install VC_redist.x64.exe` (and `.x86` for 32-bit plugins)
  from Microsoft first.
- **Activation or download step**: `fl --online install setup.exe`. Offline is the default.
- **"Requires Windows 10"**: `fl wine winecfg` → Windows version.
- **Can't find your VST folder**: point it at `C:\Program Files\VSTPlugins`. Some read
  `HKLM\Software\VST\VSTPluginsPath`: `fl reg add 'HKLM\Software\VST' /v VSTPluginsPath /d 'C:\Program Files\VSTPlugins' /f`.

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
bin/fl-reg                 registry tools behind fl reg / --regtrace / install diff (analyze, find, export, diff, check)
shim/noshape.c             LD_PRELOAD shim: no X shape masks on ARGB windows (black-box fix), no MIT-SHM in the sandbox
hyprland/fl-studio.lua     Hyprland window rules + hooks (tiling, click offset, hidden window, focus, below-bar)
tools/wenum.c, wclose.c    tiny Win32 tools behind `fl windows` / `fl close-dialogs` (build: tools/build.sh)
tools/fbclick.c            clicks a point of a Wine window without the pointer or focus (`fl scan-plugins`)
tools/extract-icon.py      FL's icon from your own FL64.exe into the icon theme (not redistributed here)
desktop/fl64.exe.desktop   app menu entry, named after FL's window class so docks show the right icon
docs/HOW-IT-WORKS.md       how each bug was found and why the fix works
```

## See also

- [Torbuntu/fl-studio-linux-setup](https://github.com/Torbuntu/fl-studio-linux-setup): a step-by-step guide with
  Bottles (GUI) instead of a script; tips on FL account sign-in through the browser (`x-scheme-handler/flstudio`).
- [Kron4ek/Wine-Builds](https://github.com/Kron4ek/Wine-Builds), [WineASIO](https://github.com/wineasio/wineasio).
- [flbridge](https://github.com/y-essine/flbridge): control FL Studio from scripts and agents (mixer, channels,
  notes, plugin parameters, silent listening), built on this setup.

Issues and PRs welcome, especially window rules for KDE/GNOME/Sway and reports from other distros.

<sub>Keywords: FL Studio Linux, FL Studio Wine, FL Studio 2026 Linux, FL Studio 2025 Linux, FL Studio 21 Linux,
FL Studio Arch Linux, FL Studio Ubuntu, FL Studio Fedora, FL Studio Hyprland, FL Studio Wayland, FL Studio XWayland,
FL Studio PipeWire, FL Studio WineASIO, FL Studio low latency Linux, FL Studio Bottles alternative, FL Studio Omarchy,
FLEX not working Wine, FLEX could not be opened, Problems loading the project plugin could not be opened,
The driver was not enabled FL Studio, FL Studio MIDI FAIL PipeWire-System, FL Studio click offset, FL Studio mouse
offset Wine, FL Studio black box drag, FL Studio black rectangle transparency, FL Studio blank white window Wine,
FL Studio covers waybar, FL Studio Edge WebView2 installer hang, VST plugin not loading Wine, VST2 registry Wine,
plugin installer Wine registry, Wow6432Node Wine, wine reg add plugin, innoextract VST, extract plugin installer Linux,
FL Studio plugin could not be loaded Linux, FL Studio install VST Linux, FL Studio VST3 Wine, Linux VST in FL Studio,
FL Studio Plugin Manager scan Wine, Dexed FL Studio Linux, Surge XT FL Studio Linux, WINTRUST_DefaultVerify 80096004, Image-Line Linux,
music production Linux, DAW on Linux.</sub>
