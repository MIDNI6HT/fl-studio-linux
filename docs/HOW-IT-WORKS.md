# How each fix works

Notes from getting FL Studio 2026 (26.1.7) to run cleanly under Wine 11.23 (Kron4ek staging wow64) on Hyprland 0.56
through XWayland. Each section: what you see, how it was found, why the fix works. Useful if you're debugging a
similar Wine app (any Delphi app behaves much like FL).

Debugging tools used throughout:
- `fl windows` (`tools/wenum.c`): every top-level window as Wine sees it: class, title, visible, enabled, owner,
  style, rect, plus children. Compare its rects with `hyprctl clients -j` to spot position mismatches.
- `FL_WINEDEBUG='fixme-all,+loaddll,+seh' fl`: DLL loads and every exception (code, address as `module+offset`,
  registers) in the session's `wine.log`.
- XTEST via python-xlib to click and drag inside XWayland windows without moving the real cursor.
- `fbclick.exe` (`tools/fbclick.c`): a click delivered inside Wine, no pointer at all (see `fl scan-plugins` below).

## Clicks land ~50 px below the cursor

**Symptom:** you have to hover about 40-50 px above a browser entry or button to hit it. The offset equals the height
of the bar plus the gap.

**Found:** `fl windows` said the main form `TFruityLoopsMainForm` was at `rect=0,0 1366x768`. Hyprland had it tiled
at `(6,51) 1354x711`.

**Why:** FL's main window is borderless and screen-sized, so Wine's X11 driver asks the WM for fullscreen
(`_NET_WM_STATE_FULLSCREEN`). We suppress that so the window tiles under the bar. Until the WM confirms the
fullscreen request, Wine ignores the ConfigureNotify events that report the new position, so its idea of the window
origin stays at (0,0). Every pointer coordinate is then translated from the wrong origin.

**Fix:** Hyprland's split fullscreen state: `fullscreen_state({ internal = 0, client = 2 })`. The client is told it
is fullscreen, so Wine is satisfied, while Hyprland keeps the window tiled. The hook in `fl-studio.lua` applies it 50
and 500 ms after the main window maps. Wine's rect immediately became `6,51 1354x711`.

## Black boxes behind drag labels and the splash

**Symptom:** dragging a sample shows the tilted sample-name label inside a black rectangle. The FL logo at launch has
a black box around it.

**Found:**
- **Layered window test:** a 20-line Win32 test (`UpdateLayeredWindow` with per-pixel alpha, top half alpha 0,
  bottom half opaque) showed the same black.
- **Native X11 test:** a plain X11 ARGB window with the same pixels was transparent. So XWayland and the compositor
  handle alpha fine.
- **Reading back from X:** the Wine window was depth 32 with an ARGB visual, and its pixels really had alpha 0
  (read back with `XGetImage`). But it also had a **bounding shape** (`XShapeGetRectangles`) cutting out the
  transparent half.
- **Wine source:** `win32u/dce.c:set_surface_shape()` always builds a 1-bit mask from the pixels whose alpha is 0
  (`shape_from_alpha_mask`), and winex11 applies it with `XShapeCombineMask(ShapeBounding)`. The old
  `HKCU\Software\Wine\X11 Driver\ShapeLayeredWindows` option is still read in `x11drv_main.c` but no longer used
  anywhere.

**Why:** XWayland's rootless mode has no way to pass an X shape on to the Wayland compositor. The area outside the
shape ends up drawn as black, even though the pixels underneath are transparent.

**Fix:** `shim/noshape.c`, loaded with `LD_PRELOAD`. `winex11.so` links `libXext.so.6` directly, so the preload
wins. The shim intercepts `XShapeCombineMask`: for a bounding mask on a **depth-32** window it clears the shape
instead. Region-shaped windows (`XShapeCombineRectangles`), input shapes and normal windows are untouched. The
window's alpha channel then makes it see-through. Some flicker remains while dragging (each label move is a full
redraw through XWayland).

## FLEX: "1 plugin(s) could not be opened"

**Symptom:** a project with FLEX opens with "Problems loading the project". The list in that dialog is blank, so it
doesn't even say which plugin.

**Found:**
- **Which plugin:** the project's channel names (FLP text events) showed "808 Astronomic", a FLEX preset from the
  `Core 808s.flex2pack` pack.
- **The crash:** `+seh` showed `EXCEPTION_ACCESS_VIOLATION` reading address `0x10` at `engine_x64.dll+0x1d6612`, right
  after `FLEX_x64.dll` and `engine_x64.dll` loaded (`EngineV2_x64.dll` never loaded).
- **Disassembly of the faulting function:** it takes a size of 10.0, multiplies it by 64 (FreeType 26.6 fixed
  point), uses 96 dpi, and passes load flags `0x2` / `0x40020` (`FT_LOAD_NO_HINTING`, `FORCE_AUTOHINT|TARGET_LCD_V`).
  That is FreeType character-size setup. The object it reads (a font face) was NULL.
- **Which font:** `strings engine_x64.dll` lists `Arialbd.ttf` and `Verdana.ttf`, and the prefix's
  `C:\windows\Fonts` was empty. Wine renders text with its own fonts, but FLEX opens these files itself.

**Fix:** put metric-compatible free fonts under those file names: Liberation Sans as `arial.ttf`/`arialbd.ttf`, DejaVu
Sans or Noto Sans as `verdana.ttf`/`verdanab.ttf`. `fl setup` does it. Afterwards FLEX loads both engines.

Same pattern: FL's `QuickFontCache_x64.dll` loads `msgothic.ttc` by name, which is used for sharp/flat signs and
Japanese text. A free CJK `.ttc` such as Noto Sans CJK has those glyphs. (Torbuntu's guide spotted the msgothic
need first.)

## "The driver was not enabled" + MIDI settings opening at launch

FL lists PipeWire's ALSA-sequencer clients as MIDI inputs, and "Auto accept detected controller" enables them.
`PipeWire-System - input` and `PipeWire-RT-Event - input` are PipeWire's own bookkeeping ports and can't be opened, so
FL shows **FAIL** next to them, the error dialog, and the MIDI settings page.

**Fix:** disable those two (the `Enabled` value under `HKCU\Software\Image-Line\FL Studio 26\Devices\MIDI input\<name>`).
FL rewrites its settings on exit, so change the registry only while FL is closed. Real controllers you plug in later
are still auto-enabled.

## The blank window that steals keyboard input

Delphi apps own a hidden `TApplication` window, which is visible but 0x0 on Windows. Wine maps it as a real window
(800x800 at `566,-32` here, untitled). Delphi also keeps activating it, and with `focus_on_activate` Hyprland would
hand it your keystrokes.

**Fix:** it always exists before the main window does, and so does the carrot splash, which closes on its own. FL's
menus, also untitled, only appear later. So when the main window maps, the hook moves every untitled window of that
process to `special:fl-hidden` and tags it. The tag carries `no_focus` and `focus_on_activate = false`.

## Drag and drop / X buttons not reacting

FL's hints, drag images and menus are untitled override-redirect or popup windows. When one of them took focus, Wine
cancelled the drag in progress, and the click on a close button went to the hint that had just popped up under the
cursor.

**Fix:** untitled `fl64.exe` windows get `no_focus` and `no_initial_focus`. Omarchy has a similar default for
class-less XWayland popups, but FL's popups carry a class, so it missed them.

## Native Wayland driver (`fl --wayland`)

Wine 11's winewayland works for basic use, but with FL:
- the `TApplication` window was mapped as a blank 640x400 box;
- a modal "Error" `TMsgForm` lost its surface about 30 ms after mapping. FL stayed disabled with nothing visible to
  click. `fl close-dialogs` (WM_CLOSE to visible `TMsgForm`s) gets you out.

X11 mode (XWayland) is the default for now.

## Installer hangs / Wine never exits

The FL installer pulls in Microsoft Edge WebView2. Its updater (`MicrosoftEdgeUpdate.exe`, services `edgeupdate` and
`edgeupdatem`) keeps running forever when there's no network, which keeps `wineserver -w` waiting.

**Fix:**
- `fl setup` sets both services to `Start=4` (disabled).
- After FL exits, `fl` waits 15 s for Wine to wind down, then runs `wineserver -k`.
- `fl kill` stops everything.

## Registry lookups that fail (`fl --regtrace`, `fl reg`)

**Symptom:** a plugin scans fine but won't open, opens without its content, or asks for activation every time. Its
installer wrote registry keys, and the DLL reads them at load time. Wine doesn't print an error for a lookup that
finds nothing, because on Windows that's normal (programs probe optional keys all the time).

**What Wine can tell you:** three debug channels together show each lookup, its result and who made it.
- **`+relay`** logs calls into Wine's DLLs with their arguments and return values. A Wine-side registry setting,
  `HKCU\Software\Wine\Debug\RelayInclude`, limits it to the functions listed (`RegOpenKeyExA;RegOpenKeyExW;...`;
  `fl-reg relay-include` prints the list `fl` uses). Without it, relay logs every call and FL crawls.
  ```
  0020:0024:Call advapi32.RegOpenKeyExA(ffffffff80000002,140002000 "Software\\FakeVendor\\Synth",00000000,00020019,0024fe50) ret=14000103b
  0020:0024:Ret  advapi32.RegOpenKeyExA() retval=00000002 ret=14000103b
  ```
  `retval=2` is `ERROR_FILE_NOT_FOUND`. The predefined root shows up sign-extended (`ffffffff80000002` = HKLM) in a
  64-bit process and as `80000002` in a 32-bit one, so the log itself tells which registry view the caller sees.
- **`+reg`** gives the handle each successful open returned (`trace:reg:NtOpenKeyEx <- 0x38`). The later
  `RegQueryValueExA(00000038,"InstallDir",...)` only names the handle, so this maps the handle back to a key path.
- **`+loaddll`** gives every module's load address (`Loaded L"C:\\...\\Synth_x64.dll" at 0000000180000000:
  native`). The `ret=` address of each call falls inside the module that made it: the nearest load address below it.
- **`+pid`** prefixes each line with the process id. Thread ids get reused across processes, and FL runs 32-bit
  plugins in a separate bridge process with its own modules and its own registry view.

**Redirection:** `fl-reg analyze` replays the log and applies WoW64 redirection itself. For a 32-bit caller,
`HKLM\Software\X` means `HKLM\Software\Wow6432Node\X`, and `HKCR\CLSID` / `Interface` / ... mean
`HKCR\Wow6432Node\...`. `KEY_WOW64_64KEY` / `KEY_WOW64_32KEY` in the access mask override that.

**Hints:** for each miss it checks the prefix's registry files for the same key in the other view, in the other hive
(HKCU/HKLM), and in other prefixes (`~/.wine`, the FL prefix's siblings, `$FL_REG_PREFIXES`). Where it finds one,
it copies that data into `regfix.reg`.

Tested with tiny 64-bit and 32-bit probe programs (built like `tools/wenum.c`). They read keys a fake 32-bit
"installer" had written: the 64-bit probe missed `HKLM\Software\FakeVendor\Synth`, and the trace pointed at
`Wow6432Node\FakeVendor\Synth`. Importing the generated `regfix.reg` made the next trace clean.

**Wine's registry files**, which `fl-reg` reads directly:
- `system.reg` is HKLM and `user.reg` is HKCU (keys are relative to `REGISTRY\Machine` /
  `REGISTRY\User\S-1-5-21-0-0-0-1000`).
- Strings use C-style escapes; non-ASCII characters are written as `\xHHHH`.
- `REG_EXPAND_SZ` and `REG_MULTI_SZ` are written as `str(2):"..."` and `str(7):"..."`, which isn't valid `.reg`
  syntax, so exports turn them into `hex(2):` / `hex(7):`.
- A key that only has subkeys isn't written at all.
- wineserver saves the files about every 30 s after a change and when it exits, so they can lag behind a running
  Wine.

**`reg import` and UTF-8:** Wine's `reg import` reads a `.reg` file without a UTF-16 BOM as ANSI: `C:\Users\José`
came out as `JosÃ©`. `fl reg import` re-encodes to UTF-16LE first.

**What an installer wrote:** `fl install` copies `system.reg`/`user.reg` before the installer starts and again after
`wineserver -w` (the server saves on exit), then diffs them key by key. Keys under `Wow6432Node` are flagged with the
`fl reg mirror` command that copies them to the 64-bit view.

**Import safety:** `fl-reg check` runs before every import. It blocks keys that make Windows run something
automatically, which no plugin needs: `Run`/`RunOnce`, `Winlogon`, Image File Execution Options, services under
`HKLM\System`, policies, Active Setup, shell-execute hooks, and Wine's drive mappings. It flags COM servers
(`InprocServer32`), file-type commands and deletions for review. In the sandbox those keys couldn't reach your
Linux session anyway, but they would run inside every Wine process in the prefix.

## `fl setup` hangs, then "could not load kernel32.dll" (MIT-SHM in the sandbox)

**Symptom:** on CachyOS (kernel 7.3, Hyprland 0.57) the first `fl setup` sat for about ten minutes and printed:

```
X Error of failed request:  BadValue (integer parameter out of range for operation)
  Major opcode of failed request:  130 (MIT-SHM)
  Minor opcode of failed request:  3 (X_ShmPutImage)
wine: could not load kernel32.dll, status c0000135
```

The prefix was left with two files in `system32`.

**Found:**
- **Who died:** that X error text comes from Xlib's default error handler, which exits the process. No `wineboot.exe`
  was left running, only `services.exe` and `winedevice.exe`: it died while drawing its "updating the prefix"
  window, so the prefix was never filled in. Each later `wine` command waited minutes for a boot that wasn't
  coming, then failed on the missing `kernel32.dll`.
- **Which segment:** `ipcs -m` on the host listed a single SysV shared-memory segment: id 0, 1024 bytes, mode 666,
  created by `ananicy-cpp` (`ipcs -m -p`). Its last-attach pid was Xwayland, and its attach time (`ipcs -m -t`) was
  the second `fl setup` went wrong.
- **Ids in the sandbox:** `bwrap --unshare-ipc` gives the sandbox a new SysV IPC namespace, and the first segment
  created in a new namespace gets id 0 (`bwrap --unshare-user --unshare-ipc ... ipcmk -M 4096` prints
  `Shared memory id: 0`).

**Why:** MIT-SHM hands the X server a shared-memory *id*, and the server attaches it in its own IPC namespace. An id
made in the sandbox normally doesn't exist on the host: `XShmAttach` fails and Wine falls back to `XPutImage`. But
when the host has a segment with the same id that the X server is allowed to attach, the attach succeeds on the
wrong memory. Here that memory was too small for the image, so the first `XShmPutImage` was rejected with
`BadValue`. A large enough segment would give no error at all, only another program's memory drawn as pixels.

**Fix:** the shim also defines `XShmAttach` and returns failure, so Wine never uses MIT-SHM in the sandbox, whatever
segments the host has. `fl --no-sandbox` doesn't load the shim and shares the host's IPC namespace, so shared memory
keeps working there. With the shim rebuilt, `fl setup` on a fresh prefix finished in about 30 seconds and the host
segment's attach time no longer moved.

## Scanning plugins unattended (`fl scan-plugins`)

FL finds new plugins only when you press "Find installed plugins" in its Plugin Manager
(`System/Tools/Plugin Manager/PluginManager.exe`), which has no command-line switch for it. `fl scan-plugins` runs
it and presses the button with `tools/fbclick.c`:
- **Finding the button:** `fbclick.exe "FL Studio Plugin Manager" --list` lists the window's child controls.
  The button isn't a separate window. It's drawn inside the left panel, an Image-Line `TWPControl`, at
  client (156, 49) in Plugin Manager 1.8. `fbclick` walks down to the deepest visible child under the point
  (`ChildWindowFromPointEx`) and converts the coordinates into that child's.
- **Posted clicks are ignored:** a `PostMessage` of mouse-move, button-down and button-up does nothing on
  Image-Line's controls. They only react when the messages arrive synchronously (`SendMessage`), with a mouse-move
  before the button-down (the control tracks the hover itself). Standard Win32 buttons accept either; use
  `fbclick ... X Y post` for those.
- **No pointer, no focus:** the messages go straight to the window's procedure, so the scan works on a hidden or
  unfocused window, on any workspace, while you keep typing elsewhere. XTEST (used for the other bugs here) would
  move the real cursor.
- **When it's done:** the Plugin Manager doesn't say. It writes one `.nfo` per plugin (and a `.fst` for VSTs) under
  `Documents/Image-Line/FL Studio/Presets/Plugin database/Installed`, and rewrites `VerifiedIDs.nfo`. `fl
  scan-plugins` waits until that folder has had no writes for 45 s (`SCAN_QUIET`), then closes the window
  (`WM_CLOSE`). A full rescan of a fresh prefix takes 2-3 minutes.

## A second Wine command next to a running FL

`fl wine` and `fl shell` used to start a new sandbox every time. Started while FL was running, the new sandbox
shared FL's `/tmp` (and so its wineserver socket) but had its own PID namespace. The first program found FL's
windows. A later one started `wineboot` as if the prefix were fresh, and FL was killed (exit 137, SIGKILL) a minute
later. The likely cause: Wine expects every process of one session to see the same PIDs.

Both now join FL's sandbox with `nsenter` when FL is running (as `fl windows` already did), so they share its
wineserver and PID namespace. With FL closed they start their own sandbox as before. `fl install` still uses its
own sandbox, because it mounts the installer's folder, so it refuses to run while FL is open.

## Sandbox notes

- Everything Wine runs goes through `sbx()` in `bin/fl` (bubblewrap).
- **Wine server:** the sandbox's `/tmp` is a private directory under `$XDG_RUNTIME_DIR/fl`. That's where the
  wineserver socket lives, so other commands run in the same Wine session (`fl hang`, `fl kill`, `fl windows`) join
  the running sandbox with `nsenter`. The target is `child-pid` from bwrap's `--info-fd`.
- **seccomp with WoW64:** if you add a seccomp filter around Wine, add `SCMP_ARCH_X86` as well as x86_64. Wine WoW64
  runs 32-bit code with 32-bit syscalls, and libseccomp's default bad-arch action kills the process. Symptom: every
  32-bit `.exe` fails ("Application could not be started") and `syswow64` stays empty.
- **Crash backtraces:** GUI apps have no console, so `winedbg --auto` output would be lost. The prefix's AeDebug
  debugger is set to `cmd.exe /c winedbg --auto %ld %ld >> "Z:\...\crash.txt"`, with `ShowCrashDialog=0`, so crashes
  land in the session folder.
- **Other distros:** the sandbox gets the host's own top-level layout. `/usr` and `/etc` are bound read-only, and
  `/bin`, `/sbin`, `/lib`, `/lib32`, `/lib64` and `/libx32` are recreated as the host has them: the same symlink
  where the host has one, a read-only bind where it has a real directory. Arch links `/lib64` to `usr/lib`; Fedora
  and openSUSE link it to `usr/lib64`, where their libraries live; Debian and Ubuntu have their own links; distros
  without a merged `/usr` have real directories. Hard-coding Arch's layout made the dynamic loader vanish elsewhere.
  `/nix` is bound when it exists.
- **X authorization:** the sandbox's `$HOME` is an empty tmpfs, so `~/.Xauthority` isn't there. When
  `$XAUTHORITY` (or `~/.Xauthority`) names a file, it's bound read-only at the same path; X servers that don't use
  cookies (Hyprland's and Sway's XWayland) ignore it. `DISPLAY` can be `:0`, `:1.0` or `unix:0`; a remote X server
  (`host:10`) can't be reached from inside (no network, only the local socket) and `fl` says so.
- **DNS when online:** `/etc/resolv.conf` is often a link into `/run` (systemd-resolved, NetworkManager,
  resolvconf), and `/run` is a tmpfs in the sandbox. With `--online`, the directory it resolves to is bound in.
- **JACK for WineASIO:** WineASIO loads `libjack.so.0` at run time. PipeWire's JACK library replaces JACK's on Arch
  and Fedora; Debian and Ubuntu keep JACK's in the library path and PipeWire's in
  `/usr/lib/<arch>/pipewire-0.3/jack` (what `pw-jack` sets). `fl` sets `LD_LIBRARY_PATH` to that folder in the
  sandbox when it exists.
- **Tested in containers:** `fl setup` (the Wine download, the prefix inside the sandbox, the fonts) on Arch,
  Debian 12, Fedora 41, openSUSE Tumbleweed and Ubuntu 24.04, with each distro's package line from the README, on
  an Xvfb display. A container doesn't reproduce a desktop, a sound server or Ubuntu's AppArmor rules (the host's
  kernel decides those), so FL itself is tested on real desktops only.
