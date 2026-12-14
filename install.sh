#!/usr/bin/env bash
set -euo pipefail

APPLET_ID="com.reaperg0d.aiquota"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
  echo "Error: kpackagetool6 not found. Please install KDE Plasma 6 (kf6-kpackage / plasma-workspace)." >&2
  exit 1
fi

if [[ "${1:-}" == "--uninstall" ]]; then
  if kpackagetool6 -t Plasma/Applet -s "$APPLET_ID" >/dev/null 2>&1; then
    kpackagetool6 -t Plasma/Applet -r "$APPLET_ID"
    echo "Removed $APPLET_ID."
  else
    echo "$APPLET_ID is not currently installed."
  fi
  exit 0
fi

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT

cp "$SCRIPT_DIR/metadata.json" "$STAGE_DIR/"
cp -r "$SCRIPT_DIR/contents" "$STAGE_DIR/"
chmod +x "$STAGE_DIR/contents/scripts/fetch_quota.py"

if kpackagetool6 -t Plasma/Applet -s "$APPLET_ID" >/dev/null 2>&1; then
  kpackagetool6 -t Plasma/Applet -u "$STAGE_DIR"
  echo
  echo "Updated $APPLET_ID."
  echo "If the widget is already on your panel, restart Plasma to reload QML changes:"
  echo "  systemctl --user restart plasma-plasmashell"
else
  kpackagetool6 -t Plasma/Applet -i "$STAGE_DIR"
  echo
  echo "Installed $APPLET_ID."
  echo "To add it to your panel:"
  echo "  Right-click your panel -> Enter Edit Mode -> Add Widgets... -> search 'AI Quota'"
fi
