#!/bin/bash
# Starts a Steam game that needs the Steam client (Steamworks / Steam DRM):
# launches the Windows Steam client in Wine with -applaunch, waits for the
# game to exit, then shuts Steam down again.
#
# Usage: launch.sh <SteamAppID> <exe> <Name> [prelaunch-script|""] [game args...]
#   e.g. launch.sh 748040 "State of War.exe" "State of War" ""
#
# Lives in the install root next to wine/ and prefix/.
# Log of the last run: ~/Library/Logs/<Name>.log

ROOT="$(cd "$(dirname "$0")" && pwd)"
APPID="$1"; EXE="$2"; NAME="$3"; HOOK="$4"
shift 4 2>/dev/null || shift $#
GAME_ARGS=("$@")

# WG_WINE_DIR / WG_PREFIX let you try another Wine build or prefix.
export WINEPREFIX="${WG_PREFIX:-$ROOT/prefix}"
export PATH="${WG_WINE_DIR:-$ROOT/wine}/bin:$PATH"
# Keep Wine logging off: with err+d3d enabled wined3d checks for OpenGL errors
# after every call and games stutter.
export WINEDEBUG="${WINEDEBUG:--all}"
export WINEDLLOVERRIDES="mscoree,mshtml="
export MVK_CONFIG_LOG_LEVEL="${MVK_CONFIG_LOG_LEVEL:-0}"

STEAM_DIR="$WINEPREFIX/drive_c/Program Files (x86)/Steam"
LOG="$HOME/Library/Logs/$NAME.log"

# Without these the Steam browser window is black under Wine on macOS.
# --in-process-gpu is added by the winmm.dll proxy (see steamfix/).
STEAM_FLAGS=(-cef-disable-gpu -cef-disable-gpu-compositing)

alert() {
  /usr/bin/osascript -e "display alert \"$NAME\" message \"$1\" as critical" >/dev/null 2>&1
}
log() { echo "[$(date '+%F %T')] $*" >>"$LOG"; }

EXE_RE="${EXE//./\\.}"
game_running()     { /usr/bin/pgrep -if "steamapps\\\\common\\\\.*\\\\${EXE_RE}" >/dev/null 2>&1; }
any_game_running() { /usr/bin/pgrep -if 'steamapps\\common\\' >/dev/null 2>&1; }
steam_running()    { /usr/bin/pgrep -f '(^|\\)steam\.exe( |$)' >/dev/null 2>&1; }

# Guard against starting the same game twice (e.g. a double click on the app).
LOCK="${TMPDIR:-/tmp}/winegames-${APPID:-x}.lock"
if ! mkdir "$LOCK" 2>/dev/null; then
  if kill -0 "$(cat "$LOCK/pid" 2>/dev/null)" 2>/dev/null; then exit 0; fi
  rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null; mkdir "$LOCK" 2>/dev/null || exit 0
fi
echo $$ > "$LOCK/pid"
trap 'rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null' EXIT

mkdir -p "$(dirname "$LOG")"
: >"$LOG"

if [ -z "$APPID" ] || [ -z "$EXE" ] || [ -z "$NAME" ]; then
  alert "The launcher was started without its arguments."
  exit 1
fi

if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  alert "Rosetta 2 is missing. Install it in Terminal with: softwareupdate --install-rosetta"
  exit 1
fi

if [ ! -f "$STEAM_DIR/steam.exe" ]; then
  alert "Windows Steam was not found in: $WINEPREFIX"
  exit 1
fi

if [ ! -f "$STEAM_DIR/steamapps/appmanifest_$APPID.acf" ]; then
  alert "The game (AppID $APPID) is not installed in Windows Steam."
  exit 1
fi

# Already running: nothing to do.
game_running && exit 0

# Optional per-game preparation step.
if [ -n "$HOOK" ] && [ -f "$HOOK" ]; then
  log "running prelaunch hook"
  /bin/bash "$HOOK" >>"$LOG" 2>&1
fi

cd "$STEAM_DIR" || exit 1

# Steam is running but no game is (left over, or started some other way):
# restart it so the game inherits this environment (WINEDEBUG=-all).
if steam_running && ! any_game_running; then
  log "Steam already running without a game, restarting it"
  wine steam.exe -shutdown >>"$LOG" 2>&1
  for i in $(seq 1 30); do steam_running || break; sleep 1; done
  wineserver -k 2>/dev/null
  sleep 1
fi

log "starting Steam + $NAME (applaunch $APPID ${GAME_ARGS[*]})"
wine steam.exe "${STEAM_FLAGS[@]}" -silent -applaunch "$APPID" "${GAME_ARGS[@]}" >>"$LOG" 2>&1 &

# Wait for the game (Steam may first want a login, an update or a EULA).
started=0
for i in $(seq 1 300); do
  if game_running; then started=1; break; fi
  if [ "$i" -gt 30 ] && ! steam_running; then break; fi
  sleep 2
done

if [ "$started" = 1 ]; then
  log "game started"
  while game_running; do sleep 3; done
  log "game exited"
  if steam_running && ! any_game_running; then
    log "shutting down Steam"
    wine steam.exe -shutdown >>"$LOG" 2>&1
  fi
else
  log "game did not start (Steam closed or timed out)"
fi

# When no game is left, wait for all Wine processes to finish.
any_game_running || wineserver -w
log "done"
