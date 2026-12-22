#!/bin/bash
# Builds the Apple Silicon app: `bash godot/tools/build_mac.sh` -> "dist/Cabin Keeper 2 (Mac)/Cabin Keeper 2.app". On a Mac, after an --import.
# Godot's own macOS export refuses arm64 unless every texture is imported a second time as ASTC (twice the import time and
# a bigger project for everyone). Apple's GPUs read the BC7 textures we have, so this packs those and puts the pack into the
# official export template itself. Signed ad hoc: it runs on this Mac; to give it to others it needs an Apple Developer ID.
set -euo pipefail
cd "$(dirname "$0")/.."
NAME="Cabin Keeper 2"
VERSION=2.0.0
GODOT="${GODOT:-godot}"
TEMPLATE="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable/macos.zip"
OUT="$PWD/../dist/$NAME (Mac)"
[ -f "$TEMPLATE" ] || { echo "Install the Godot 4.7.2 export templates first (missing: $TEMPLATE)"; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -r "$TMP"' EXIT
"$GODOT" --headless --path . --export-pack macOS "$TMP/game.pck"
[ -s "$TMP/game.pck" ] || { echo "Godot wrote no pack"; exit 1; }

ditto -xk "$TEMPLATE" "$TMP"
APP="$TMP/$NAME.app"
mv "$TMP/macos_template.app" "$APP"
lipo "$APP/Contents/MacOS/godot_macos_release.universal" -thin arm64 -output "$TMP/binary"
rm "$APP/Contents/MacOS/"godot_macos_*
mv "$TMP/binary" "$APP/Contents/MacOS/$NAME"
chmod +x "$APP/Contents/MacOS/$NAME"
mv "$TMP/game.pck" "$APP/Contents/Resources/$NAME.pck"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
	<key>CFBundleDevelopmentRegion</key><string>English</string>
	<key>CFBundleExecutable</key><string>$NAME</string>
	<key>CFBundleName</key><string>$NAME</string>
	<key>CFBundleDisplayName</key><string>$NAME</string>
	<key>CFBundleIconFile</key><string>icon.icns</string>
	<key>CFBundleIdentifier</key><string>com.cabinkeeper.game2</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$VERSION</string>
	<key>CFBundleVersion</key><string>$VERSION</string>
	<key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
	<key>NSPrincipalClass</key><string>NSApplication</string>
	<key>LSApplicationCategoryType</key><string>public.app-category.simulation-games</string>
	<key>LSMinimumSystemVersion</key><string>13.0</string>
	<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
ICONS="$TMP/icon.iconset"
mkdir "$ICONS"
for s in 16 32 128 256 512; do
	sips -z $s $s ../cabin-keeper/desktop/app/icon.png --out "$ICONS/icon_${s}x$s.png" >/dev/null
	sips -z $((s * 2)) $((s * 2)) ../cabin-keeper/desktop/app/icon.png --out "$ICONS/icon_${s}x$s@2x.png" >/dev/null
done
iconutil -c icns "$ICONS" -o "$APP/Contents/Resources/icon.icns"
plutil -lint "$APP/Contents/Info.plist"

codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"
mkdir -p "$OUT"
[ ! -d "$OUT/$NAME.app" ] || rm -r "$OUT/$NAME.app"
mv "$APP" "$OUT/"
du -sh "$OUT/$NAME.app"
