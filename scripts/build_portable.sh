#!/usr/bin/env bash
set -euo pipefail

# Script de compilación portable de Rush (Linux Flatpak -> Windows Desktop + Linux x86_64).
# Ejecuta la suite headless obligatoria, verifica las export templates 4.7.2 y genera ejecutables autocontenidos (embed_pck=true).

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

GODOT_CMD=(flatpak run org.godotengine.Godot)
if [[ -n "${RUSH_GODOT_BIN:-}" ]]; then
    GODOT_CMD=("$RUSH_GODOT_BIN")
fi

echo "=== [1/3] Ejecutando suite de verificación headless ==="
"${GODOT_CMD[@]}" --headless --path . res://tests/AutomatedTestRunner.tscn -- --quit-after-tests

echo "=== [2/3] Verificando export templates de Godot 4.7.2.stable ==="
TEMPLATE_DIRS=(
    "$HOME/.var/app/org.godotengine.Godot/data/godot/export_templates/4.7.2.stable"
    "$HOME/.local/share/godot/export_templates/4.7.2.stable"
)

FOUND_TEMPLATES=""
for dir in "${TEMPLATE_DIRS[@]}"; do
    if [[ -d "$dir" ]] && [[ -f "$dir/windows_release_x86_64.exe" || -f "$dir/linux_release.x86_64" ]]; then
        FOUND_TEMPLATES="$dir"
        break
    fi
done

if [[ -z "$FOUND_TEMPLATES" ]]; then
    echo "ERROR: No se encontraron las export templates de Godot 4.7.2.stable." >&2
    echo "Rutas comprobadas:" >&2
    for dir in "${TEMPLATE_DIRS[@]}"; do
        echo "  - $dir" >&2
    done
    echo "Instálalas desde Godot Editor: Editor -> Administrar plantillas de exportación -> Descargar e instalar (4.7.2.stable)." >&2
    exit 2
fi

echo "Plantillas detectadas en: $FOUND_TEMPLATES"

echo "=== [3/3] Exportando ejecutables portables (embed_pck = true) ==="
mkdir -p builds/windows builds/linux

"${GODOT_CMD[@]}" --headless --path . --export-release "Windows Desktop" "builds/windows/Rush.exe"
"${GODOT_CMD[@]}" --headless --path . --export-release "Linux" "builds/linux/Rush.x86_64"
chmod +x builds/linux/Rush.x86_64

echo "Compilación portable completada:"
echo "  - builds/windows/Rush.exe"
echo "  - builds/linux/Rush.x86_64"
