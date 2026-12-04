#!/bin/zsh
# Builds "Claude Badge.app" from source with swiftc (no Xcode project needed).
#
#   ./build.sh                 # builds into ./build/Claude Badge.app
#   ./build.sh /some/folder    # builds into /some/folder/Claude Badge.app
#
# The app is compiled into a temporary folder first, so a failed build never
# removes an existing installation.
#
# Signing: with an "Apple Development" certificate in your keychain the app is
# signed with it, so macOS keeps the Accessibility permission across rebuilds.
# Without one it is signed ad hoc, and the permission must be granted again after
# every rebuild. Override with CLAUDE_BADGE_SIGN_IDENTITY ("-" forces ad hoc).
set -euo pipefail

SRC_DIR="${0:A:h}"
DEST_DIR="${1:-$SRC_DIR/build}"
APP_NAME="Claude Badge.app"
VERSION="0.3.2"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
APP="$STAGE/$APP_NAME"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 5 \
  -target "$(uname -m)-apple-macos13.0" \
  -o "$APP/Contents/MacOS/ClaudeBadge" \
  "$SRC_DIR/ClaudeBadge.swift"

# App icon, drawn by scripts/make-icon.swift.
cp "$SRC_DIR/assets/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>de.oldentech.claude-badge</string>
  <key>CFBundleName</key><string>Claude Badge</string>
  <key>CFBundleDisplayName</key><string>Claude Badge</string>
  <key>CFBundleExecutable</key><string>ClaudeBadge</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHumanReadableCopyright</key><string>MIT License</string>
</dict>
</plist>
EOF

IDENTITY="${CLAUDE_BADGE_SIGN_IDENTITY:-}"
if [[ -z "$IDENTITY" ]]; then
  IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
    | sed -n 's/^ *[0-9]*) \([0-9A-F]\{40\}\) "Apple Development: .*"$/\1/p' | head -n 1)"
fi
if [[ -n "$IDENTITY" && "$IDENTITY" != "-" ]] && codesign --force --sign "$IDENTITY" "$APP" 2>/dev/null; then
  echo "Signed with: $IDENTITY"
else
  # Ad-hoc signature: enough for a locally built app, no Apple developer account needed.
  codesign --force --sign - "$APP"
  echo "Signed ad hoc"
fi

mkdir -p "$DEST_DIR"
rm -rf "$DEST_DIR/$APP_NAME"
mv "$APP" "$DEST_DIR/$APP_NAME"
echo "Built: $DEST_DIR/$APP_NAME"
