#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$HOME/.local/share/rush"
BIN_DIR="$HOME/.local/bin"
DESKTOP_DIR="$HOME/.local/share/applications"

mkdir -p "$APP_DIR" "$BIN_DIR" "$DESKTOP_DIR"

cp "$SCRIPT_DIR/Rush.x86_64" "$APP_DIR/Rush.x86_64"
chmod +x "$APP_DIR/Rush.x86_64"
ln -sf "$APP_DIR/Rush.x86_64" "$BIN_DIR/rush"

cat > "$DESKTOP_DIR/rush.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Rush
Comment=Parkour 2D y speedrun
Exec=$APP_DIR/Rush.x86_64
Path=$APP_DIR
Terminal=false
Categories=Game;ActionGame;
EOF

update-desktop-database "$DESKTOP_DIR" 2>/dev/null || true
echo "Rush instalado en $APP_DIR. Ejecútalo desde el menú de aplicaciones o escribiendo 'rush'."