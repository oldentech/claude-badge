#!/bin/zsh
# Removes Claude Badge.
#
#   ./uninstall.sh          # quit the app, remove it and its saved badge positions
#   ./uninstall.sh --purge  # additionally delete ~/.config/claude-badge
#
# If you enabled "Launch at Login", turn it off in the badge's right-click menu
# before uninstalling, or remove it later in System Settings > General > Login Items.
set -euo pipefail

APP="$HOME/Applications/Claude Badge.app"
CONFIG_DIR="$HOME/.config/claude-badge"

PURGE=0
for arg in "$@"; do
  case "$arg" in
    --purge) PURGE=1 ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

pkill -x ClaudeBadge 2>/dev/null || true

if [[ -d "$APP" ]]; then
  rm -rf "$APP"
  echo "Removed $APP"
fi

defaults delete de.oldentech.claude-badge 2>/dev/null && echo "Removed saved badge positions" || true

if (( PURGE )) && [[ -d "$CONFIG_DIR" ]]; then
  rm -rf "$CONFIG_DIR"
  echo "Removed $CONFIG_DIR"
fi

echo "Claude Badge is uninstalled."
