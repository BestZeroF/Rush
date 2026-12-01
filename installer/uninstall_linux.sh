#!/usr/bin/env bash
set -euo pipefail

rm -rf "$HOME/.local/share/rush"
rm -f "$HOME/.local/bin/rush" "$HOME/.local/share/applications/rush.desktop"
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
echo "Rush desinstalado."