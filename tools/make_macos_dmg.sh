#!/bin/bash
# Build the downloadable KeeperFX.dmg: a ready-to-copy KeeperFX folder (app +
# KeeperFX's own data + starter config + helper to add the user's own Dungeon
# Keeper files) and a READ ME FIRST.txt. The original Dungeon Keeper files can't
# be shipped, so the user adds them with the helper.
#
# Usage: tools/make_macos_dmg.sh <KeeperFX.app> <data-dir> <keeperfx.cfg> <out.dmg>
#        tools/make_macos_dmg.sh --stage <KeeperFX.app> <data-dir> <keeperfx.cfg> <stage-dir>
#            builds only the disk image's contents (to sign them first), then
#        tools/make_macos_dmg.sh --from-stage <stage-dir> <out.dmg>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

make_image() {  # <stage-dir> <out.dmg>
    rm -f "$2"
    hdiutil create -fs HFS+ -layout SPUD -volname "KeeperFX" -srcfolder "$1" -format UDZO -ov "$2" >/dev/null
    ls -lh "$2"
}

if [ "${1:-}" = "--from-stage" ]; then make_image "$2" "$3"; exit 0; fi
MODE=dmg
if [ "${1:-}" = "--stage" ]; then MODE=stage; shift; fi
APP="$1"; DATA="$2"; CFG="$3"; OUT="$4"

if [ "$MODE" = stage ]; then
    rm -rf "$OUT"; mkdir -p "$OUT"; STAGE="$OUT"
else
    STAGE="$(mktemp -d)"
    trap 'rm -rf "$STAGE"' EXIT
fi
GAME="$STAGE/KeeperFX"
mkdir -p "$GAME"

rsync -a "$DATA/" "$GAME/"
ditto "$APP" "$GAME/KeeperFX.app"
cp "$CFG" "$GAME/keeperfx.cfg"
rm -f "$GAME/launcher-auto-file-removal.txt"   # Windows launcher housekeeping
cp "$ROOT/docs/files_required_from_original_dk.txt" "$GAME/"
# The helper is a small app (signed and notarised with the game), not a .command
# script, so it opens without a Gatekeeper warning. A compiled launcher runs its
# AppleScript; an osacompile applet stub would need the build Mac's macOS.
HELPER="$GAME/Add Dungeon Keeper Files.app"
H="$ROOT/tools/macos_dmg/helper"
mkdir -p "$HELPER/Contents/MacOS" "$HELPER/Contents/Resources"
clang -O2 -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 -o "$HELPER/Contents/MacOS/AddDKFiles" "$H/launcher.c"
cp "$H/AddDKFiles.applescript" "$H/add-dk-files.sh" "$HELPER/Contents/Resources/"
chmod +x "$HELPER/Contents/Resources/add-dk-files.sh"
[ -f "$APP/Contents/Resources/KeeperFX.icns" ] && cp "$APP/Contents/Resources/KeeperFX.icns" "$HELPER/Contents/Resources/"
cat > "$HELPER/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Add Dungeon Keeper Files</string>
    <key>CFBundleIdentifier</key><string>com.keeperfx.add-dk-files</string>
    <key>CFBundleExecutable</key><string>AddDKFiles</string>
    <key>CFBundleIconFile</key><string>KeeperFX</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>11.0</string>
    <key>NSAppleEventsUsageDescription</key><string>Shows the folder picker and the result.</string>
</dict>
</plist>
PLIST
codesign --force --sign - "$HELPER"
cp "$ROOT/tools/macos_dmg/READ ME FIRST.txt" "$STAGE/"

if [ "$MODE" = stage ]; then echo "staged: $STAGE"; else make_image "$STAGE" "$OUT"; fi
