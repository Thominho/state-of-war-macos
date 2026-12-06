#!/bin/bash
# State of War + State of War: Warmonger (Steam app 748040) on Apple Silicon Macs.
#
# Sets up Wine, the Windows Steam client, the fixes these games need on macOS,
# and two apps in ~/Applications. Safe to run again; finished steps are skipped.
#
#   ./install.sh            run every step
#   ./install.sh <step>...  run only some steps (see STEPS below)
#
# Environment overrides:
#   WG_ROOT      install folder   (default: ~/Library/Application Support/State of War macOS)
#   WG_APPS_DIR  where apps go    (default: ~/Applications)
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
ROOT="${WG_ROOT:-$HOME/Library/Application Support/State of War macOS}"
export WG_APPS_DIR="${WG_APPS_DIR:-$HOME/Applications}"
DL="$ROOT/downloads"

export WINEPREFIX="$ROOT/prefix"
export WINEDEBUG=-all
export WINEDLLOVERRIDES="mscoree,mshtml="
export MVK_CONFIG_LOG_LEVEL=0
export PATH="$ROOT/wine/bin:$PATH"

STEAM_DIR="$WINEPREFIX/drive_c/Program Files (x86)/Steam"
APPID=748040
GAME_ROOT="$STEAM_DIR/steamapps/common/State of War and Warmonger Classic 2001"
SOW_DIR="$GAME_ROOT/State of War"
WM_DIR="$GAME_ROOT/State of War Warmonger"

# Pinned downloads (official sources) and their SHA-256 checksums.
WINE_URL="https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.0_1/wine-stable-11.0_1-macos-x64.tar.xz"
WINE_SHA256="b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388"
CNC_URL="https://github.com/FunkyFr3sh/cnc-ddraw/releases/download/v7.1.0.0/cnc-ddraw.zip"
CNC_SHA256="0b13ab89a64c9918189b1dadd449ef6ed3cb3b7b19cabd96d8adbd95505bb908"
GST_URL="https://gstreamer.freedesktop.org/data/pkg/osx/1.28.6/gstreamer-1.0-1.28.6-universal.pkg"
GST_SHA256="a8eb366c59b7e9e5dc049848fed6bcd203a8878aa7517c051639fda78797c6ad"
STEAM_URL="https://cdn.akamai.steamstatic.com/client/installer/SteamSetup.exe"   # always the current installer

STEPS=(check wine prefix steam steamfix login game cncddraw fonts gstreamer apps)

say()  { printf '\n\033[1;34m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33mWarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mError:\033[0m %s\n' "$*" >&2; exit 1; }

sha256() { shasum -a 256 "$1" | awk '{print $1}'; }

# fetch <url> <dest> [sha256] — resumes interrupted downloads (some mirrors are flaky)
fetch() {
  local url="$1" dest="$2" sum="${3:-}" i code
  mkdir -p "$(dirname "$dest")"
  if [ -n "$sum" ] && [ -f "$dest" ] && [ "$(sha256 "$dest")" = "$sum" ]; then return 0; fi
  for i in $(seq 1 60); do
    code=$(curl -L --http1.1 -C - --retry 3 --progress-bar -o "$dest" -w '%{http_code}' "$url") || true
    case "$code" in
      200|206) break ;;
      404|403|410) die "download not found ($code): $url — the project may have moved it; please open an issue" ;;
      416) break ;;   # already complete; the checksum below decides
    esac
    if [ -n "$sum" ] && [ -f "$dest" ] && [ "$(sha256 "$dest")" = "$sum" ]; then break; fi
    sleep 3
  done
  [ -f "$dest" ] || die "download failed: $url"
  if [ -n "$sum" ] && [ "$(sha256 "$dest")" != "$sum" ]; then
    rm -f "$dest"; die "checksum mismatch for $(basename "$dest"), please run the script again"
  fi
}

steam_running() { pgrep -f '(^|\\)steam\.exe( |$)' >/dev/null 2>&1; }
steam_start()   { (cd "$STEAM_DIR" && nohup wine steam.exe -cef-disable-gpu -cef-disable-gpu-compositing "$@" >/dev/null 2>&1 &); }
steam_stop() {
  steam_running || return 0
  (cd "$STEAM_DIR" && wine steam.exe -shutdown >/dev/null 2>&1) || true
  for _ in $(seq 1 30); do steam_running || break; sleep 1; done
  wineserver -k 2>/dev/null || true
  sleep 1
}
reg_add() { wine reg add "$@" /f >/dev/null 2>&1; }

# ---------------------------------------------------------------- steps

step_check() {
  say "Checking this Mac"
  [ "$(uname -s)" = Darwin ] || die "this script is for macOS"
  [ "$(uname -m)" = arm64 ] || warn "not an Apple Silicon Mac; this was only tested on M1-series Macs"
  if ! arch -x86_64 /usr/bin/true 2>/dev/null; then
    die "Rosetta 2 is required. Install it with:  softwareupdate --install-rosetta --agree-to-license"
  fi
  command -v perl >/dev/null || die "perl not found"
  local free_gb; free_gb=$(df -g "$HOME" | awk 'NR==2 {print $4}')
  [ "${free_gb:-0}" -ge 6 ] || warn "less than 6 GB free disk space"
  info "OK (macOS $(sw_vers -productVersion), $(uname -m))"
}

step_wine() {
  say "Wine (official WineHQ macOS build by Gcenx)"
  if [ -x "$ROOT/wine/bin/wine" ]; then info "already installed: $("$ROOT/wine/bin/wine" --version)"; return; fi
  fetch "$WINE_URL" "$DL/wine-stable-11.0_1.tar.xz" "$WINE_SHA256"
  local tmp="$DL/wine-extract"
  rm -rf "${tmp:?}"; mkdir -p "$tmp"
  tar -xJf "$DL/wine-stable-11.0_1.tar.xz" -C "$tmp"
  mkdir -p "$ROOT"
  mv "$tmp/Wine Stable.app/Contents/Resources/wine" "$ROOT/wine"
  rm -rf "${tmp:?}"
  info "installed: $("$ROOT/wine/bin/wine" --version)"
}

step_prefix() {
  say "Wine prefix"
  if [ -f "$WINEPREFIX/system.reg" ]; then info "already exists"; return; fi
  wineboot -i >/dev/null 2>&1 || true
  wineserver -w
  [ -f "$WINEPREFIX/system.reg" ] || die "creating the Wine prefix failed"
  info "created: $WINEPREFIX"
}

step_steam() {
  say "Windows Steam client"
  if [ -f "$STEAM_DIR/steam.exe" ]; then info "already installed"; return; fi
  fetch "$STEAM_URL" "$DL/SteamSetup.exe"
  local inbox="$WINEPREFIX/drive_c/users/$USER/Downloads"
  mkdir -p "$inbox"; cp "$DL/SteamSetup.exe" "$inbox/SteamSetup.exe"
  (cd "$inbox" && wine SteamSetup.exe /S >/dev/null 2>&1) || true
  wineserver -w
  [ -f "$STEAM_DIR/steam.exe" ] || die "Steam installation failed"
  info "installed"
}

step_steamfix() {
  say "Fixes for the Steam client"
  local sys="$WINEPREFIX/drive_c/windows/system32"
  # 1) black Steam window: winmm proxy that adds --in-process-gpu (see steamfix/README.md)
  cp "$REPO/steamfix/winmm.dll" "$sys/winmm.dll"
  cp "$ROOT/wine/lib/wine/x86_64-windows/winmm.dll" "$sys/winmm_orig.dll"
  reg_add 'HKCU\Software\Wine\AppDefaults\steamwebhelper.exe\DllOverrides' /v winmm /t REG_SZ /d native,builtin
  # 2) Steam freezing at start: proxy auto-detection looks up wpad.local, which takes
  #    10 s per query on macOS (mDNS) and trips Steam's 15 s watchdog. Use a direct connection.
  local direct=46000000000000000100000000000000000000000000000000000000000000000000000000000000000000000000000000000000
  reg_add 'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings\Connections' /v DefaultConnectionSettings /t REG_BINARY /d "$direct"
  reg_add 'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings\Connections' /v SavedLegacySettings /t REG_BINARY /d "$direct"
  reg_add 'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings' /v AutoDetect /t REG_DWORD /d 0
  # launchers live next to wine/ and prefix/
  cp "$REPO/scripts/launch.sh" "$REPO/scripts/launch-direct.sh" "$ROOT/"
  chmod +x "$ROOT/launch.sh" "$ROOT/launch-direct.sh"
  wineserver -k 2>/dev/null || true
  info "done"
}

step_login() {
  say "Steam sign-in"
  if grep -qs '"AccountName"' "$STEAM_DIR/config/loginusers.vdf"; then info "already signed in"; return; fi
  steam_stop
  steam_start
  info "The Windows Steam client is starting. The first start downloads an update (~300 MB)."
  info "Sign in with YOUR Steam account in the Steam window (QR code or password)."
  info "If the window stays black for more than a minute, close it and run: ./install.sh login"
  read -r -p "    Press Enter once you are signed in... " _
  grep -qs '"AccountName"' "$STEAM_DIR/config/loginusers.vdf" || die "not signed in yet, run ./install.sh login again"
  info "signed in"
}

step_game() {
  say "Downloading State of War from your Steam library"
  local m="$STEAM_DIR/steamapps/appmanifest_$APPID.acf" log="$STEAM_DIR/logs/content_log.txt"
  if [ -f "$SOW_DIR/State of War.exe" ] && grep -qs '"StateFlags"[[:space:]]*"4"' "$m"; then info "already installed"; return; fi
  steam_stop
  if [ ! -f "$m" ]; then
    mkdir -p "$STEAM_DIR/steamapps"
    cat > "$m" <<EOF
"AppState"
{
	"appid"		"$APPID"
	"Universe"		"1"
	"name"		"State of War : Warmonger"
	"StateFlags"		"1026"
	"installdir"		"State of War and Warmonger Classic 2001"
	"LastUpdated"		"0"
	"SizeOnDisk"		"0"
	"buildid"		"0"
	"AutoUpdateBehavior"		"0"
	"AllowOtherDownloadsWhileRunning"		"0"
	"UserConfig"
	{
		"language"		"english"
	}
}
EOF
  fi
  steam_start -silent
  info "waiting for Steam to download ~1.6 GB (you must own the game on Steam)..."
  local i
  for i in $(seq 1 720); do
    if grep -qs "AppID $APPID state changed : Fully Installed,\$" "$log" && [ -f "$SOW_DIR/State of War.exe" ]; then break; fi
    sleep 5
  done
  [ -f "$SOW_DIR/State of War.exe" ] || die "the download did not finish; check that your Steam account owns State of War (app $APPID) and run ./install.sh game again"
  steam_stop
  info "installed"
}

step_cncddraw() {
  say "cnc-ddraw (DirectDraw replacement for old 2D games)"
  [ -d "$SOW_DIR" ] || die "game folder not found, run ./install.sh game first"
  fetch "$CNC_URL" "$DL/cnc-ddraw-7.1.0.0.zip" "$CNC_SHA256"
  local tmp="$DL/cnc-ddraw"
  rm -rf "${tmp:?}"; mkdir -p "$tmp"
  unzip -qo "$DL/cnc-ddraw-7.1.0.0.zip" -d "$tmp"
  # borderless fullscreen, upscaled with the right aspect ratio, OpenGL renderer
  tr -d '\r' < "$tmp/ddraw.ini" | sed -E \
    -e 's/^fullscreen=false/fullscreen=true/' -e 's/^windowed=false/windowed=true/' \
    -e 's/^maintas=false/maintas=true/' -e 's/^renderer=auto/renderer=opengl/' > "$tmp/ddraw.ini.mac"
  local d
  for d in "$SOW_DIR" "$WM_DIR"; do
    [ -d "$d" ] || continue
    cp "$tmp/ddraw.dll" "$d/ddraw.dll"
    cp "$tmp/ddraw.ini.mac" "$d/ddraw.ini"
    cp -R "$tmp/Shaders" "$d/"
  done
  local exe
  for exe in "State of War.exe" "State of War Warmonger.exe"; do
    reg_add "HKCU\\Software\\Wine\\AppDefaults\\$exe\\DllOverrides" /v ddraw /t REG_SZ /d native,builtin
    reg_add "HKCU\\Software\\Wine\\AppDefaults\\$exe\\DllOverrides" /v gameoverlayrenderer /t REG_SZ /d ""
  done
  wineserver -k 2>/dev/null || true
  info "installed into both game folders"
}

step_fonts() {
  say "Font fix (no more boxes after text)"
  local src="/System/Library/Fonts/Supplemental" dst="$WINEPREFIX/drive_c/windows/Fonts" f n=0
  mkdir -p "$dst"
  for f in "Times New Roman" "Times New Roman Bold" "Times New Roman Italic" "Times New Roman Bold Italic" \
           "Tahoma" "Tahoma Bold" "Arial" "Arial Bold" "Arial Italic" "Arial Bold Italic"; do
    if [ -f "$src/$f.ttf" ]; then perl "$REPO/tools/notofu.pl" "$src/$f.ttf" "$dst/$f.ttf" >/dev/null; n=$((n + 1)); fi
  done
  info "$n fixed font copies placed in the Wine prefix (your macOS fonts are not touched)"
}

step_gstreamer() {
  say "GStreamer (needed for the voice-over / dubbing)"
  if [ -d /Library/Frameworks/GStreamer.framework/Libraries ]; then info "already installed"; return; fi
  fetch "$GST_URL" "$DL/gstreamer-1.0-1.28.6-universal.pkg" "$GST_SHA256"
  info "Installing to /Library/Frameworks/GStreamer.framework. macOS will ask for your password."
  if sudo installer -pkg "$DL/gstreamer-1.0-1.28.6-universal.pkg" -target /; then
    info "installed"
  else
    warn "GStreamer was not installed; the games run, but without voice-over"
  fi
}

step_apps() {
  say "Apps in $WG_APPS_DIR"
  local icon="" cover="$STEAM_DIR/appcache/librarycache/$APPID/library_600x900.jpg"
  if [ -f "$cover" ]; then
    icon="$DL/icon-stateofwar.png"
    sips -s format png "$cover" --out "$DL/cover.png" >/dev/null
    sips --cropToHeightWidth 286 600 --cropOffset 128 0 "$DL/cover.png" --out "$DL/band.png" >/dev/null
    sips --padToHeightWidth 600 600 --padColor 2A2118 "$DL/band.png" --out "$icon" >/dev/null
    rm -f "$DL/cover.png" "$DL/band.png"
  fi
  bash "$REPO/tools/mkapp.sh" "State of War" io.github.state-of-war-macos.sow "$icon" \
    "$ROOT/launch.sh" "$APPID" "State of War.exe" "State of War" ""
  bash "$REPO/tools/mkapp.sh" "State of War Warmonger" io.github.state-of-war-macos.warmonger "$icon" \
    "$ROOT/launch-direct.sh" "State of War and Warmonger Classic 2001/State of War Warmonger" \
    "State of War Warmonger.exe" "State of War Warmonger"
}

# ---------------------------------------------------------------- main

run=("$@")
[ ${#run[@]} -gt 0 ] || run=("${STEPS[@]}")
for s in "${run[@]}"; do
  declare -F "step_$s" >/dev/null || die "unknown step '$s' (steps: ${STEPS[*]})"
done
mkdir -p "$ROOT" "$DL"
for s in "${run[@]}"; do "step_$s"; done

if [ ${#run[@]} -eq ${#STEPS[@]} ]; then
  say "All done"
  info "Start the games from $WG_APPS_DIR: 'State of War' and 'State of War Warmonger'."
  info "First start of State of War: accept the EULA in the Steam window; Steam then"
  info "installs the Visual C++ runtime by itself. Logs: ~/Library/Logs/<game>.log"
fi
