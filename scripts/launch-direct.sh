#!/bin/bash
# Starts a game that does not need the Steam client: runs its exe directly
# in Wine.
#
# Usage: launch-direct.sh <folder under steamapps/common> <exe> <Name> [game args...]
#   e.g. launch-direct.sh "State of War and Warmonger Classic 2001/State of War Warmonger" \
#                         "State of War Warmonger.exe" "State of War Warmonger"
#
# Log of the last run: ~/Library/Logs/<Name>.log

ROOT="$(cd "$(dirname "$0")" && pwd)"
DIR="$1"; EXE="$2"; NAME="$3"
shift 3 2>/dev/null || shift $#

export WINEPREFIX="${WG_PREFIX:-$ROOT/prefix}"
export PATH="${WG_WINE_DIR:-$ROOT/wine}/bin:$PATH"
export WINEDEBUG="${WINEDEBUG:--all}"
export WINEDLLOVERRIDES="mscoree,mshtml="
export MVK_CONFIG_LOG_LEVEL="${MVK_CONFIG_LOG_LEVEL:-0}"

GAME_DIR="$WINEPREFIX/drive_c/Program Files (x86)/Steam/steamapps/common/$DIR"
LOG="$HOME/Library/Logs/$NAME.log"

alert() {
  /usr/bin/osascript -e "display alert \"$NAME\" message \"$1\" as critical" >/dev/null 2>&1
}
log() { echo "[$(date '+%F %T')] $*" >>"$LOG"; }

EXE_RE="${EXE//./\\.}"
game_running()     { /usr/bin/pgrep -if "\\\\${EXE_RE}" >/dev/null 2>&1; }
any_game_running() { /usr/bin/pgrep -if 'steamapps\\common\\' >/dev/null 2>&1; }

# Guard against starting the same game twice (e.g. a double click on the app).
LOCK="${TMPDIR:-/tmp}/winegames-$(printf '%s' "$EXE" | tr -c 'A-Za-z0-9' '_').lock"
if ! mkdir "$LOCK" 2>/dev/null; then
  if kill -0 "$(cat "$LOCK/pid" 2>/dev/null)" 2>/dev/null; then exit 0; fi
  rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null; mkdir "$LOCK" 2>/dev/null || exit 0
fi
echo $$ > "$LOCK/pid"
trap 'rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null' EXIT

mkdir -p "$(dirname "$LOG")"
: >"$LOG"

if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  alert "Rosetta 2 is missing. Install it in Terminal with: softwareupdate --install-rosetta"
  exit 1
fi
if [ ! -f "$GAME_DIR/$EXE" ]; then
  alert "Game not found: $GAME_DIR/$EXE"
  exit 1
fi

game_running && exit 0

cd "$GAME_DIR" || exit 1
log "starting $NAME directly ($EXE $*)"
wine "$EXE" "$@" >>"$LOG" 2>&1
log "game exited"

# When no game is left, wait for all Wine processes to finish.
any_game_running || wineserver -w
log "done"
