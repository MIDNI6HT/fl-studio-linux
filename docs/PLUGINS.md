# Plugins and installers under Wine: what's known

**What this page is.** What other people report for popular plugins and their installers or license managers
under Wine, collected in December 2026, with sources. Most reports come from other setups (other Wine versions,
yabridge in other DAWs), so treat them as a starting point, not a promise. Rows marked *tested here* were run with
fl itself. Ran one? [Tell us](https://github.com/y-essine/fl-studio-linux/issues/new/choose) ("It works on my
setup") and the row moves from "reported" to "tested".

Legend: **works**, **workaround** (works after a known fix), **broken**, **unknown** (nothing recent found).
*Several reports* means independent confirmations or a bug report with steps; *one report* means one user.

| Plugin / app | Status | What's known | Sources |
|---|---|---|---|
| FabFilter | works (several reports) | "Use them all the time, no problems" | [FabFilter forum](https://prod.fabfilter.com/forum/add-comment?id=7822) |
| Valhalla | works (one report) | | [linuxmusicproduction](https://eetusuikkanen.github.io/linuxmusicproduction/windowsplugins) |
| Arturia Software Center, V Collection, Pigments | works | ASC's window flashes and closes on native Wayland, fine on X11 (fl's default). Pigments crashes: winecfg's "hide Wine version" | [Wine bug](https://list.winehq.org/mailman3/hyperkitty/list/wine-bugs@winehq.org/thread/3PNJTUJ2KABFL2VIVNITWRLV67H2R5P6), [linuxmusicproduction](https://eetusuikkanen.github.io/linuxmusicproduction/windowsplugins) |
| Xfer Serum 1 | works (one report) | test without DXVK | |
| Xfer Serum 2 | broken GUI | "major graphical glitches" (Wine bug 58438, blamed on DXVK partial presentation). Xfer has a native Linux beta for owners | [Wine bug](https://list.winehq.org/mailman3/hyperkitty/list/wine-bugs@winehq.org/thread/RN6VFSUBFUA2Y2SLAMAPIKQG5NLNAZJE), [NixOS forum](https://discourse.nixos.org/t/installing-serum-2-synthesizer-plugin-natively-on-linux/79429) |
| Vital (Windows VST) | unreliable | black GUI or crash on close in FL; standalone works. Alternative: native Linux Vital, played from FL's MIDI Out | [Vital forum](https://forum.vital.audio/t/using-the-native-linux-version-of-vital-in-fl-studio-using-wine/11255), [crash](https://forum.vital.audio/t/vital-gui-crashing-whenever-closed-minimised-fl-studio-linux/7987) |
| Native Access 2, Kontakt 7/8 | mostly broken | NA2 needs .NET 4.8, PowerShell, vcrun; ISO mounting fails (NA deletes the ISO: copy it first); the `native-access://` login callback has to be passed by hand; activation failing in 2025. Kontakt 8 standalone crashes (Wine bug 58654). Kontakt 7 through the old Native Access 1.14.1 works (one report) | [DTM-Hacks](https://scrapbox.io/DTM-Hacks/Native_Access_2_on_Wine), [linuxmusicproduction](https://eetusuikkanen.github.io/linuxmusicproduction/windowsplugins), [Wine bug](https://list.winehq.org/archives/list/wine-bugs@list.winehq.org/thread/OURR54JTPFKRCGQSVKM6NJFLQN7DQWX3), [NI](https://community.native-instruments.com/discussion/comment/163824) |
| iZotope (Product Portal, Ozone, Neutron) | broken activation | Portal logs in, downloads fail (Wine bug 56041), activation fails with GnuTLS/crypt32 errors (52330) | [DTM-Hacks](https://scrapbox.io/DTM-Hacks/iZotope_on_Wine) |
| Waves (Waves Central) | workaround | Central 11+ needs PowerShell (a PowerShell wrapper works); startup crash (Wine bug 56619); GUIs black under WoW64 (58506) | [Wine bug](https://list.winehq.org/archives/list/wine-bugs@list.winehq.org/thread/OE5NOX5ABJ7XPGOGJG6VY6RBMCHWYHZX) |
| iLok License Manager (PACE) | partial | 5.9: cloud and machine licenses work, USB dongles don't; software activation file I/O error (Wine bug 57653). Deactivate licenses before changing Wine: the machine ID changes | [WineHQ forum](https://forum.winehq.org/viewtopic.php?p=143467), [Wine bug](https://list.winehq.org/archives/list/wine-bugs@list.winehq.org/thread/WAEBDZ33RLIFTZTSKM7FHB3XEE6SNQKE) |
| Spitfire app, LABS | broken / flaky | new LABS app: black or white window (missing windows.ui); "disk space" installer errors | [blog, Nov 2025](https://byte-arcane.github.io/sigil-of-kings-website/2025/11/10/adawventures-in-linux-reaper-and-vst-lands) |
| u-he (Windows builds) | works (old reports) | needs Lucida Sans Unicode-style fonts; native Linux builds exist (use those with a Linux DAW) | [KVR](https://www.kvraudio.com/forum/viewtopic.php?p=5497375) |
| Soundtoys | unknown | | |
| Spectrasonics Omnisphere | unknown (current versions) | | |
| Output Arcade, Massive X | unknown | | |
| Dexed, Surge XT | works, *tested here* | Dexed: don't move FL's window while Dexed's editor is open (FL hangs) | |

## Problems that hit many plugins

- **Flickering, black or empty plugin windows (OpenGL, JUCE).** FL hosts plugin editors as child windows, which
  makes many JUCE/OpenGL plugins flash (Wine bug 57439). Try the plugin's wrapper settings in FL: *Processing →
  Make bridged* and *External window*, or the plugin's own "disable OpenGL" option.
  OpenGL plugins rendered black under WoW64 Wine (the kind fl uses) from Wine 10.12 (bug 58506); one comment says
  it's fixed in 11.2, not verified here.
  [57439](https://list.winehq.org/hyperkitty/list/wine-bugs@list.winehq.org/thread/447AAHIPPBDF7RVYOOYM4HIDBFQ7XWHJ/),
  [58506](https://list.winehq.org/hyperkitty/list/wine-bugs@list.winehq.org/thread/457BD2RDBLILGWUOW32JMHR72V62RJWX/)
- **Installers that are web apps** (Native Access 2, iZotope Portal, Spitfire, SINE Player) need Microsoft
  WebView2 and often .NET or PowerShell. That's where most "can't install, can't activate" reports come from.
  FL's own web panels (FL Cloud sounds, the FLEX store) use WebView2 too.
- **License managers** (iLok, NI, iZotope) tie licenses to a machine ID that can change with the Wine prefix or
  version: deactivate before moving or rebuilding a prefix.

When a plugin installs but won't load, asks for its serial every time or can't find its content, it's usually the
registry: see [Plugins, installers and the registry](../README.md#plugins-installers-and-the-registry)
(`fl --regtrace`).
