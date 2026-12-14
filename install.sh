#!/usr/bin/env bash
set -euo pipefail

APPLET_ID="com.reaperg0d.aiquota"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

stage_package() {
  local dest="$1"
  cp "$SCRIPT_DIR/metadata.json" "$dest/"
  cp -r "$SCRIPT_DIR/contents" "$dest/"
  rm -rf "$dest/contents/scripts/__pycache__"
  chmod +x "$dest/contents/scripts/fetch_quota.py"
}

case "${1:-}" in
  --uninstall)
    if ! command -v kpackagetool6 >/dev/null 2>&1; then
      echo "Error: kpackagetool6 not found." >&2
      exit 1
    fi
    if kpackagetool6 -t Plasma/Applet -s "$APPLET_ID" >/dev/null 2>&1; then
      kpackagetool6 -t Plasma/Applet -r "$APPLET_ID"
      echo "Removed $APPLET_ID."
    else
      echo "$APPLET_ID is not currently installed."
    fi
    exit 0
    ;;
  --package)
    if ! command -v zip >/dev/null 2>&1; then
      echo "Error: zip not found. Install zip to create a .plasmoid archive." >&2
      exit 1
    fi
    OUT_PATH="${2:-$SCRIPT_DIR/ai-quota.plasmoid}"
    if [[ "$OUT_PATH" != /* ]]; then
      OUT_PATH="$(pwd)/$OUT_PATH"
    fi
    STAGE_DIR="$(mktemp -d)"
    trap 'rm -rf "$STAGE_DIR"' EXIT
    stage_package "$STAGE_DIR"
    rm -f "$OUT_PATH"
    (cd "$STAGE_DIR" && zip -rq "$OUT_PATH" metadata.json contents)
    echo "Packaged $OUT_PATH"
    exit 0
    ;;
esac

if ! command -v kpackagetool6 >/dev/null 2>&1; then
  echo "Error: kpackagetool6 not found. Please install KDE Plasma 6 (kf6-kpackage / plasma-workspace)." >&2
  exit 1
fi

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT
stage_package "$STAGE_DIR"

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
