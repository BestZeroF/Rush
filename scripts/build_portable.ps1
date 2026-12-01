param(
    [string]$GodotExe = "C:\Users\FULLC\Downloads\Godot_v4.7.2-stable_win64_console.exe"
)

$ErrorActionPreference = "Stop"

# Script de compilación portable de Rush (Windows PowerShell -> Windows Desktop + Linux x86_64).
# Ejecuta la suite headless obligatoria, verifica las export templates 4.7.2 y genera ejecutables autocontenidos (embed_pck=true).

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
Set-Location $RepoRoot

if (-not (Test-Path $GodotExe)) {
    Write-Error "No se encontró el ejecutable de Godot en '$GodotExe'. Pasa la ruta correcta con -GodotExe."
    exit 1
}

Write-Host "=== [1/3] Ejecutando suite de verificación headless ===" -ForegroundColor Cyan
& $GodotExe --headless --path . "res://tests/AutomatedTestRunner.tscn" "--" "--quit-after-tests"
if ($LASTEXITCODE -ne 0) {
    Write-Error "La suite headless falló con código $LASTEXITCODE. Exportación abortada."
    exit $LASTEXITCODE
}

Write-Host "=== [2/3] Verificando export templates de Godot 4.7.2.stable ===" -ForegroundColor Cyan
$TemplateDir = Join-Path $env:APPDATA "Godot\export_templates\4.7.2.stable"
$WinTemplate = Join-Path $TemplateDir "windows_release_x86_64.exe"
$LinTemplate = Join-Path $TemplateDir "linux_release.x86_64"

if (-not (Test-Path $TemplateDir) -or (-not (Test-Path $WinTemplate) -and -not (Test-Path $LinTemplate))) {
    Write-Error @"
No se encontraron las export templates de Godot 4.7.2.stable en:
  $TemplateDir
Instálalas desde Godot Editor: Editor -> Manage Export Templates -> Download and Install (4.7.2.stable).
"@
    exit 2
}

Write-Host "Plantillas detectadas en: $TemplateDir" -ForegroundColor Green

Write-Host "=== [3/3] Exportando ejecutables portables (embed_pck = true) ===" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path "builds\windows" | Out-Null
New-Item -ItemType Directory -Force -Path "builds\linux" | Out-Null

& $GodotExe --headless --path . --export-release "Windows Desktop" "builds/windows/Rush.exe"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& $GodotExe --headless --path . --export-release "Linux" "builds/linux/Rush.x86_64"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Compilación portable completada:" -ForegroundColor Green
Write-Host "  - builds/windows/Rush.exe"
Write-Host "  - builds/linux/Rush.x86_64"
