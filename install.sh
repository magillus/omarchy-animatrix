#!/bin/bash
# Sync this plugin into ~/.config/omarchy/plugins/mati.animatrix and reload.
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ID="$(jq -r '.id' "$SRC_DIR/manifest.json")"
DEST_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"

omarchy plugin validate "$SRC_DIR"

mkdir -p "$DEST_DIR"
# Copy in-place so omarchy-shell's directory watcher keeps its inode and hot-reloads cleanly.
cp -a "$SRC_DIR/." "$DEST_DIR/"
rm -rf "$DEST_DIR/.git" "$DEST_DIR/tests/__pycache__"

omarchy plugin validate "$DEST_DIR"
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true

if ! omarchy plugin list --json | jq -e --arg id "$PLUGIN_ID" 'any(.[]; .id == $id and .state == "enabled")' >/dev/null 2>&1; then
  omarchy plugin enable "$PLUGIN_ID" --section right
fi

echo "Installed and synced $PLUGIN_ID -> $DEST_DIR"
