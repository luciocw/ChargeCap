#!/bin/bash
# Compila e monta o Brizza Care.app em dist/.
# Uso: ./scripts/build-app.sh             (compila para o processador deste Mac)
#      ARCH=x86_64 ./scripts/build-app.sh  (força Intel, ex.: compilando num Mac M1/M2)
#      UNIVERSAL=1 ./scripts/build-app.sh  (um app só para Intel e Apple Silicon)
set -euo pipefail

cd "$(dirname "$0")/.."

BUILD_ARGS=(-c release)
if [[ -n "${UNIVERSAL:-}" ]]; then
    BUILD_ARGS+=(--arch arm64 --arch x86_64)
elif [[ -n "${ARCH:-}" ]]; then
    BUILD_ARGS+=(--triple "${ARCH}-apple-macosx13.0")
fi

echo "Compilando…"
swift build "${BUILD_ARGS[@]}" --product BrizzaCare
swift build "${BUILD_ARGS[@]}" --product brizza-helper
BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"

APP="dist/Brizza Care.app"
rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN_DIR/BrizzaCare" "$APP/Contents/MacOS/BrizzaCare"
cp "$BIN_DIR/brizza-helper" "$APP/Contents/MacOS/brizza-helper"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/com.luciocw.brizzacare.helper.plist "$APP/Contents/Resources/"
cp scripts/install-service.sh scripts/uninstall-service.sh "$APP/Contents/Resources/"
iconutil -c icns Support/AppIcon/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

# Assinatura local (ad-hoc). O identificador é o que o serviço confere antes de aceitar o app.
codesign --force --sign - --identifier com.luciocw.brizzacare.helper "$APP/Contents/MacOS/brizza-helper"
codesign --force --sign - --identifier com.luciocw.brizzacare "$APP"

echo "Pronto: $APP"
echo "Arraste para a pasta Aplicativos e abra."
