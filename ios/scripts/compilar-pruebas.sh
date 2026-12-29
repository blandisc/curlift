#!/bin/zsh
# Compila las pruebas para el simulador, siempre con firma local (no pide cuenta ni certificado). Sin firma la app no puede
# usar el llavero, Salud ni la Actividad en vivo, y sus pruebas fallan sin que haya un error de verdad.
#
#   ios/scripts/compilar-pruebas.sh <Cenit|CenitUI|CenitWatch|CenitWatchUI> <carpeta de compilación> [opciones de xcodebuild]
#
# Después: `xcodebuild test-without-building` con el mismo esquema y la misma carpeta. PROYECTO=CenitDia compila sin el reloj.
set -euo pipefail
[[ $# -ge 2 ]] || { sed -n '2,8p' "$0"; exit 2; }
E=$1; D=$2; shift 2
if [[ "$*" == *CODE_SIGN* ]]; then echo "Este guion siempre firma: quita las opciones CODE_SIGN…"; exit 2; fi
cd "${0:A:h}/.."
if [[ $E == CenitWatch* ]]; then P=watchOS; APP=CenitWatch; S=watchsimulator; else P=iOS; APP=Cenit; S=iphonesimulator; fi
xcodebuild build-for-testing -project "${PROYECTO:-Cenit}.xcodeproj" -scheme "$E" -destination "generic/platform=$P Simulator" \
  -derivedDataPath "$D" CODE_SIGNING_ALLOWED=YES "$@"
# Que de verdad haya quedado firmada con su nombre: sin firma, solo trae la que pone el enlazador.
FIRMA=$(codesign -dv "$D/Build/Products/Debug-$S/$APP.app" 2>&1 || true)
if [[ $FIRMA != *Identifier=com.cenit.app* || $FIRMA == *linker-signed* ]]; then
  echo "La app quedó sin firma; no la uses para probar:"; echo "$FIRMA"; exit 1
fi
echo "Lista para probar, con firma local."
