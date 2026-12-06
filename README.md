<div align="center">

# State of War on macOS · Apple Silicon

**Play _State of War_ and _State of War: Warmonger_ (蓝色警戒, Steam) on an M1 / M2 / M3 / M4 Mac — with Wine and the Windows Steam client, no CrossOver, no Parallels, no virtual machine.**

[![macOS](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](#requirements)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-M1%E2%80%93M4-555555?logo=apple&logoColor=white)](#requirements)
[![Wine](https://img.shields.io/badge/Wine-11.0-8B0000?logo=wine&logoColor=white)](https://www.winehq.org/)
[![Steam](https://img.shields.io/badge/Steam-App%20748040-1b2838?logo=steam&logoColor=white)](https://store.steampowered.com/app/748040/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![GitHub stars](https://img.shields.io/github/stars/Thominho/state-of-war-macos?style=social)](https://github.com/Thominho/state-of-war-macos/stargazers)

[Quick start](#quick-start) · [What it fixes](#what-it-fixes) · [How it works](#how-it-works) · [Troubleshooting](#troubleshooting) · [Česky](README.cs.md)

</div>

---

_State of War_ (2000) and _State of War: Warmonger_ (2003) are classic real-time strategy games by the Czech studio **Cypron Studios**. On Steam they are sold together as **State of War : Warmonger / 蓝色警戒 (Classic 2000)** — Windows only. This project gets both running on Apple Silicon Macs, including the **voice-over / dubbing** and **correct text** (also in Czech, Slovak, Polish, Hungarian, Russian and Chinese).

One script sets everything up and drops two ordinary apps into `~/Applications`:

| App | Game | Needs the Steam client |
| --- | --- | --- |
| **State of War** | _State of War_ (2000) | yes (Steamworks) |
| **State of War Warmonger** | _State of War: Warmonger_ (2003) | no |

## Highlights

- 🎮 **Double-click to play** — real `.app`s with the game's cover as icon.
- 🖥️ **Borderless fullscreen**, upscaled with the correct aspect ratio (via [cnc-ddraw](https://github.com/FunkyFr3sh/cnc-ddraw)).
- 🗣️ **Voice-over works** (DirectShow → GStreamer).
- 🔤 **Clean text** — no "□" boxes after every line.
- 🔐 **Your own Steam account and game files** — nothing is cracked or patched; the game binaries are untouched.
- ✅ **Checksummed downloads** from official sources only; re-running the installer is safe.

## Requirements

- A Mac with **Apple Silicon** (tested on an M1 Pro with macOS 26) and **Rosetta 2**
- **State of War : Warmonger** in your Steam library ([store page](https://store.steampowered.com/app/748040/))
- About **6 GB** of free disk space
- An administrator password (once, to install GStreamer for the voice-over)

## Quick start

```bash
softwareupdate --install-rosetta --agree-to-license   # if Rosetta 2 is not installed yet
git clone https://github.com/Thominho/state-of-war-macos.git
cd state-of-war-macos
./install.sh
```

The installer walks you through the only two interactive moments:

1. **Sign in to Steam** in the Windows Steam window that opens (QR code from the Steam mobile app, or password).
2. **Enter your Mac password** when GStreamer is installed.

Then open **State of War** or **State of War Warmonger** from `~/Applications`.
On the very first start, accept the game's EULA in the Steam window; Steam then installs the Visual C++ runtime by itself.

> [!TIP]
> Drag the apps to the Dock. The language follows your macOS language (e.g. Czech → Czech text and dubbing).

## What it fixes

Each of these problems shows up when you run the Steam version under plain Wine on macOS:

| Symptom | Cause | Fix |
| --- | --- | --- |
| Windows Steam window is **black** | Steam's Chromium UI needs `--in-process-gpu` under Wine on macOS | tiny `winmm.dll` proxy that adds the switch for `steamwebhelper.exe` only ([details](steamfix/README.md)) |
| Steam **freezes and quits** at start ("BMainLoop stalled") | proxy auto-detection looks up `wpad.local`, which takes 10 s per query on macOS | proxy auto-detection off (direct connection) |
| Game **crashes**, hangs on the title screen or flickers | Wine's own DirectDraw paths (OpenGL / GDI / Vulkan) all break on macOS | [cnc-ddraw](https://github.com/FunkyFr3sh/cnc-ddraw) with its OpenGL renderer |
| **Boxes (□)** after every text | the game draws each string's terminating NUL; macOS fonts render it as `.notdef` | private copies of Times New Roman / Tahoma / Arial with an empty `.notdef`, only inside the Wine prefix |
| **No voice-over** | speech is played via DirectShow, which needs GStreamer in Wine | official GStreamer runtime |
| Steam overlay glitches | overlay hooks the renderer | overlay disabled for these two games |

## How it works

```mermaid
flowchart TD
    A["State of War.app"] --> B["launch.sh"]
    B --> C["Windows Steam client<br/>(Wine, -silent)"]
    C --> D["State of War.exe"]
    W["State of War Warmonger.app"] --> X["launch-direct.sh"] --> Y["State of War Warmonger.exe"]
    D & Y --> E["cnc-ddraw → OpenGL → Metal"]
    D & Y --> F["DirectShow speech → GStreamer"]
    D & Y --> G["GDI text → fixed fonts"]
```

Everything lives in `~/Library/Application Support/State of War macOS/`:

```
wine/        Wine 11.0 (WineHQ build for macOS by Gcenx)
prefix/      the Windows environment with Steam and the game
launch.sh    starts Steam + State of War, quits Steam when you leave the game
launch-direct.sh  starts Warmonger directly
downloads/   cached downloads
```

<details>
<summary><b>Installer steps</b> (run any of them on its own: <code>./install.sh &lt;step&gt;</code>)</summary>

| Step | Does |
| --- | --- |
| `check` | macOS, Apple Silicon, Rosetta 2, disk space |
| `wine` | downloads Wine 11.0 (checksum verified) |
| `prefix` | creates the Wine prefix |
| `steam` | installs the Windows Steam client (official installer from Valve) |
| `steamfix` | black-window fix, proxy auto-detection off, launchers |
| `login` | starts Steam so you can sign in |
| `game` | lets Steam download State of War (app 748040) |
| `cncddraw` | installs and configures cnc-ddraw 7.1 in both game folders |
| `fonts` | creates the fixed font copies |
| `gstreamer` | installs GStreamer 1.28.6 (checksum verified, asks for your password) |
| `apps` | builds the two apps in `~/Applications` |

Environment overrides: `WG_ROOT` (install folder), `WG_APPS_DIR` (apps folder), `WG_FORCE=1` (rebuild apps).

</details>

## Troubleshooting

<details>
<summary><b>The Steam window stays black</b></summary>

Close it and run `./install.sh steamfix login`. The first start of Steam downloads ~300 MB of updates and can take a few minutes before the sign-in appears.

</details>

<details>
<summary><b>Nothing happens when I open the app</b></summary>

Look at `~/Library/Logs/State of War.log`. Steam may be waiting for the EULA or an update — bring the Steam window to the front (Cmd+Tab → "wine"). If Steam is still running from an earlier session, the launcher restarts it automatically.

</details>

<details>
<summary><b>No voice-over</b></summary>

Check that `/Library/Frameworks/GStreamer.framework` exists; otherwise run `./install.sh gstreamer`. In the game, make sure _Options → Sound → Voice_ is on.

</details>

<details>
<summary><b>I want English instead of my macOS language</b></summary>

The game picks its language from the system locale. Start the launcher with another locale, e.g. `LANG=en_US.UTF-8` in `launch.sh`, or change it in the game's options if your version offers it.

</details>

<details>
<summary><b>Uninstall</b></summary>

```bash
rm -rf ~/"Library/Application Support/State of War macOS" \
       ~/Applications/"State of War.app" ~/Applications/"State of War Warmonger.app"
# optional, if nothing else uses it:
sudo rm -rf /Library/Frameworks/GStreamer.framework
```

</details>

## FAQ

**Do I need CrossOver, Whisky, Parallels or a VM?** No. Plain Wine is enough with the fixes above.

**Does this remove DRM or patch the game?** No. You sign in with your own Steam account, Steam downloads the game, and the game files are not modified. The project only adds a DirectDraw wrapper next to the game and configures Wine.

**Will it work on Intel Macs?** Probably, but it is only tested on Apple Silicon.

**Other Wine games?** The launchers are generic (`launch.sh <AppID> <exe> <Name>`), and the Steam fixes help any Windows Steam game in Wine on macOS.

## ⭐ Did it help?

If this got State of War running on your Mac, please **give the repo a star** — it helps other Mac players find it. Thank you! 🙏

Ran into a problem, or got it working on another Mac? [Open an issue](https://github.com/Thominho/state-of-war-macos/issues) — feedback is very welcome.

## Credits & licenses

- This repository: [MIT](LICENSE)
- [Wine](https://www.winehq.org/) (LGPL) — macOS builds by [Gcenx](https://github.com/Gcenx/macOS_Wine_builds), downloaded by the installer
- [cnc-ddraw](https://github.com/FunkyFr3sh/cnc-ddraw) by FunkyFr3sh (MIT), downloaded by the installer
- [GStreamer](https://gstreamer.freedesktop.org/) (LGPL), downloaded by the installer
- Steam is a trademark of Valve. _State of War_ © Cypron Studios. Not affiliated with or endorsed by Valve or Cypron Studios.

<sub>Keywords: State of War Mac, State of War macOS, State of War Warmonger Mac, 蓝色警戒 Mac, Cypron Studios, Apple Silicon, M1, M2, M3, M4, MacBook, Wine, Steam on Mac, classic RTS, retro gaming, cnc-ddraw, GStreamer.</sub>
