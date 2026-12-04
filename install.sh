#!/bin/zsh
# Installs Claude Badge from source.
#
#   ./install.sh             # build, install to ~/Applications, create config, launch
#   ./install.sh --no-launch # same, but do not start the app
#
# Steps:
#   1. checks macOS 13+ and the Swift compiler (Xcode Command Line Tools)
#   2. builds the app and installs it to ~/Applications/Claude Badge.app
#   3. creates ~/.config/claude-badge/variants.json if it does not exist yet
#   4. (re)starts the app
set -euo pipefail

SRC_DIR="${0:A:h}"
INSTALL_DIR="$HOME/Applications"
APP="$INSTALL_DIR/Claude Badge.app"
CONFIG_DIR="$HOME/.config/claude-badge"
CONFIG="$CONFIG_DIR/variants.json"

LAUNCH=1
for arg in "$@"; do
  case "$arg" in
    --no-launch) LAUNCH=0 ;;
    -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

step() { printf '\033[1m==>\033[0m %s\n' "$1"; }

# 1. Requirements
step "Checking requirements"
major="$(sw_vers -productVersion | cut -d. -f1)"
if (( major < 13 )); then
  echo "Claude Badge needs macOS 13 (Ventura) or later. Found: $(sw_vers -productVersion)" >&2
  exit 1
fi
if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "The Swift compiler was not found. Install the Xcode Command Line Tools:" >&2
  echo "    xcode-select --install" >&2
  echo "then run ./install.sh again." >&2
  exit 1
fi

# 2. Build and install
step "Building Claude Badge"
"$SRC_DIR/build.sh" "$INSTALL_DIR"

# 3. Configuration
if [[ -f "$CONFIG" ]]; then
  step "Keeping existing configuration: $CONFIG"
else
  step "Creating configuration: $CONFIG"
  mkdir -p "$CONFIG_DIR"
  cp "$SRC_DIR/examples/variants.json" "$CONFIG"
fi

# 4. Launch
if (( LAUNCH )); then
  step "Starting Claude Badge"
  pkill -x ClaudeBadge 2>/dev/null || true
  sleep 0.5
  open "$APP"
fi

cat <<EOF

Done. Claude Badge is installed at:
  $APP

Next steps:
  - Switch to Claude Desktop: the badge appears centered in the title bar.
  - Edit $CONFIG to add more apps or profiles,
    then right-click the badge and choose "Reload Configuration".
  - Find an app's bundle ID with:  osascript -e 'id of app "Claude"'
  - Right-click the badge and enable "Launch at Login" to start it automatically.
EOF
