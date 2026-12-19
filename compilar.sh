#!/bin/bash
# Compila MacAlarm.app (agente de barra de menú) y la instala en /Applications.
# Uso: ./compilar.sh                → compila e instala
#      ./compilar.sh --abrir        → además la abre
#      ./compilar.sh --sin-instalar → solo la deja en .build/MacAlarm.app
set -euo pipefail
cd "$(dirname "$0")"
VERSION="0.1.2"

echo "▸ Compilando (swift build)…"
mkdir -p .build
if ! swift build -c release 2>&1 | tee .build/build.log | grep -E "error|warning: unre|Compiling|Build complete"; then :; fi
if ! grep -q "Build complete" .build/build.log; then
  echo
  echo "✗ La compilación ha fallado. Errores (también en .build/build.log):"
  grep -E "error:" .build/build.log | head -40
  exit 1
fi
BIN="$(swift build -c release --show-bin-path)/MacAlarm"

APP=".build/MacAlarm.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/es.lproj"  # menús del sistema en castellano
cp "$BIN" "$APP/Contents/MacOS/MacAlarm"
strip -S "$APP/Contents/MacOS/MacAlarm"  # sin las rutas de este Mac que deja el enlazador
cp Recursos/Ayuda-*.md "$APP/Contents/Resources/"  # ventana de Ayuda, una por idioma (Ayuda-eu/es/en.md)
cp Recursos/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>MacAlarm</string>
  <key>CFBundleDisplayName</key><string>MacAlarm</string>
  <key>CFBundleDevelopmentRegion</key><string>es</string>
  <key>CFBundleLocalizations</key><array><string>es</string></array>
  <key>CFBundleIdentifier</key><string>eus.macalarm.app</string>
  <key>CFBundleExecutable</key><string>MacAlarm</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# Firma: Apple Development → autofirmado «MacAlarm» → ad hoc.
# Solo con identificador de equipo conserva macOS los permisos y deja el Llavero de pedir la contraseña.
# Forzar otra: MACALARM_SIGN_IDENTITY="Nombre del certificado" ./compilar.sh
FIRMA="${MACALARM_SIGN_IDENTITY:-}"
[[ -z "$FIRMA" ]] && FIRMA="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development:/{print $2; exit}')"
[[ -z "$FIRMA" ]] && security find-identity -v -p codesigning 2>/dev/null | grep -q '"MacAlarm"' && FIRMA="MacAlarm"
if [[ -n "$FIRMA" ]] && ! codesign --force --deep -s "$FIRMA" "$APP" >.build/firma.log 2>&1; then
  echo "  ⚠ La firma con «$FIRMA» ha fallado (.build/firma.log): firmo ad hoc; macOS volverá a pedir permisos"
  FIRMA=""
elif [[ -z "$FIRMA" ]]; then
  echo "  (sin certificado de firma: firma ad hoc; macOS volverá a pedir permisos)"
fi
if [[ -z "$FIRMA" ]] && ! codesign --force --deep -s - "$APP" >.build/firma.log 2>&1; then
  echo "✗ No se ha podido firmar la app ni ad hoc (.build/firma.log)"; exit 1
fi
codesign --verify --deep "$APP" || { echo "✗ La firma de la app compilada no es válida"; exit 1; }

if [[ "${1:-}" == "--sin-instalar" ]]; then
  echo "✓ Compilada en $(pwd)/$APP (sin instalar)"
  exit 0
fi

echo "▸ Instalando en /Applications…"
PROCESO="/Applications/MacAlarm.app/Contents/MacOS/MacAlarm"
ABIERTA=0
pgrep -f "$PROCESO" >/dev/null && ABIERTA=1
osascript -e 'tell application "MacAlarm" to quit' >/dev/null 2>&1 || true
for _ in $(seq 1 20); do pgrep -f "$PROCESO" >/dev/null || break; sleep 1; done
if pgrep -f "$PROCESO" >/dev/null; then
  echo "✗ MacAlarm sigue abierta: ciérrala desde su menú (Salir) y vuelve a lanzar ./compilar.sh. No se ha instalado nada."
  exit 1
fi
rm -rf /Applications/MacAlarm.app
ditto "$APP" /Applications/MacAlarm.app
codesign --verify --deep /Applications/MacAlarm.app || { echo "✗ La firma de la app instalada no es válida"; exit 1; }
echo
echo "✓ Instalada en /Applications/MacAlarm.app"
if [[ "${1:-}" == "--abrir" || $ABIERTA == 1 ]]; then open /Applications/MacAlarm.app; fi
exit 0
