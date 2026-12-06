#!/bin/bash
# Builds a small macOS app bundle that starts one of the launchers in the
# background (so the app itself quits right away and never shows up as
# "not responding" in the Dock).
#
# Usage: mkapp.sh <App Name> <bundle id> <icon.png or ""> <launcher path> [launcher args...]
# Output: $WG_APPS_DIR (default ~/Applications)/<App Name>.app
set -euo pipefail

NAME="$1"; ID="$2"; ICON="$3"; LAUNCHER="$4"; shift 4
APPS="${WG_APPS_DIR:-$HOME/Applications}"
APP="$APPS/$NAME.app"
EXEC="launcher"

mkdir -p "$APPS"
if [ -e "$APP" ] && [ "${WG_FORCE:-0}" != 1 ]; then
  echo "exists, skipping: $APP (set WG_FORCE=1 to rebuild)"
  exit 0
fi
rm -rf "${APP:?}"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

ICON_KEY=""
if [ -n "$ICON" ] && [ -f "$ICON" ]; then
  TMP="$(mktemp -d)"; SET="$TMP/AppIcon.iconset"; mkdir -p "$SET"
  for s in 16 32 128 256 512; do
    sips -z "$s" "$s" "$ICON" --out "$SET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s * 2)) $((s * 2)) "$ICON" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$SET" -o "$APP/Contents/Resources/AppIcon.icns"
  rm -rf "${TMP:?}"
  ICON_KEY="<key>CFBundleIconFile</key><string>AppIcon</string>"
fi
printf 'APPL????' > "$APP/Contents/PkgInfo"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDisplayName</key><string>$NAME</string>
	<key>CFBundleName</key><string>$NAME</string>
	<key>CFBundleExecutable</key><string>$EXEC</string>
	$ICON_KEY
	<key>CFBundleIdentifier</key><string>$ID</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>1.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>LSApplicationCategoryType</key><string>public.app-category.strategy-games</string>
	<key>LSMinimumSystemVersion</key><string>11.0</string>
	<key>NSHighResolutionCapable</key><false/>
</dict>
</plist>
EOF

# Quote every argument for the generated script.
ARGS=""
for a in "$LAUNCHER" "$@"; do ARGS="$ARGS $(printf '%q' "$a")"; done
cat > "$APP/Contents/MacOS/$EXEC" <<EOF
#!/bin/bash
# $NAME.app: hands over to the launcher in the background.
if [ ! -f $(printf '%q' "$LAUNCHER") ]; then
  /usr/bin/osascript -e 'display alert "$NAME" message "Launcher not found. Run install.sh again." as critical' >/dev/null 2>&1
  exit 1
fi
/usr/bin/nohup /bin/bash$ARGS >/dev/null 2>&1 &
disown
exit 0
EOF
chmod +x "$APP/Contents/MacOS/$EXEC"
plutil -lint "$APP/Contents/Info.plist" >/dev/null
bash -n "$APP/Contents/MacOS/$EXEC"
touch "$APP"
echo "built: $APP"
