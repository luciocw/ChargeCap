#!/bin/bash
# Compila e monta o ChargeCap.app em dist/.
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
swift build "${BUILD_ARGS[@]}" --product ChargeCap
swift build "${BUILD_ARGS[@]}" --product chargecapd
BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"

APP="dist/ChargeCap.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN_DIR/ChargeCap" "$APP/Contents/MacOS/ChargeCap"
cp "$BIN_DIR/chargecapd" "$APP/Contents/MacOS/chargecapd"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/com.luciocw.chargecap.daemon.plist "$APP/Contents/Resources/"
cp scripts/install-service.sh scripts/uninstall-service.sh "$APP/Contents/Resources/"
iconutil -c icns Support/AppIcon/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

# Assinatura local (ad-hoc). Suficiente para uso no próprio Mac.
codesign --force --sign - "$APP/Contents/MacOS/chargecapd"
codesign --force --sign - "$APP"

echo "Pronto: $APP"
echo "Arraste para a pasta Aplicativos e abra."
