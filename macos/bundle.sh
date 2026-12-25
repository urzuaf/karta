#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
MACOS_DIR="$ROOT_DIR/macos"
DIST_DIR="$MACOS_DIR/dist"
APP_DIR="$DIST_DIR/Karta.app"
INSTALL=false

for arg in "$@"; do
  case "$arg" in
    --install|-i) INSTALL=true ;;
    *) echo "Usage: $0 [--install]" >&2; exit 1 ;;
  esac
done

echo "==> Building Go CLI (karta)..."
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
(cd "$ROOT_DIR" && go build -ldflags="-s -w" -o "$APP_DIR/Contents/MacOS/karta-cli" ./cmd/karta)

echo "==> Building macOS app (Karta)..."
(cd "$MACOS_DIR" && swift build -c release)
cp "$MACOS_DIR/.build/release/Karta" "$APP_DIR/Contents/MacOS/Karta"

echo "==> Generating AppIcon.icns..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
ICON_PNG="$TMP_DIR/icon_1024.png"
ICONSET="$TMP_DIR/AppIcon.iconset"
mkdir -p "$ICONSET"

"$APP_DIR/Contents/MacOS/Karta" --export-icon "$ICON_PNG"
for px in 16 32 128 256 512; do
  sips -z "$px" "$px" "$ICON_PNG" --out "$ICONSET/icon_${px}x${px}.png" >/dev/null
  px2=$((px * 2))
  sips -z "$px2" "$px2" "$ICON_PNG" --out "$ICONSET/icon_${px}x${px}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP_DIR/Contents/Resources/AppIcon.icns"

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>Karta</string>
  <key>CFBundleDisplayName</key>
  <string>Karta</string>
  <key>CFBundleIdentifier</key>
  <string>dev.karta.app</string>
  <key>CFBundleExecutable</key>
  <string>Karta</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

echo "==> Signing Karta.app (ad-hoc)..."
codesign --force --deep --sign - "$APP_DIR"

if [ "$INSTALL" = true ]; then
  TARGET="/Applications/Karta.app"
  echo "==> Installing to $TARGET..."
  rm -rf "$TARGET"
  cp -R "$APP_DIR" "$TARGET"
  echo "Done! Installed at $TARGET"
else
  echo "Done! Built at $APP_DIR"
  echo "Run '$0 --install' to install or update /Applications/Karta.app"
fi
