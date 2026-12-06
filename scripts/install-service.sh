#!/bin/bash
# Instala (ou atualiza) o serviço root do MacCare. Chamado pelo app com a senha de administrador
# ou manualmente: sudo ./scripts/install-service.sh <caminho/maccare-helper> <caminho/plist>
# Migra sozinho uma instalação antiga do ChargeCap 1.0.
set -euo pipefail

LABEL="com.luciocw.maccare.helper"
HELPER_DEST="/Library/PrivilegedHelperTools/maccare-helper"
PLIST_DEST="/Library/LaunchDaemons/$LABEL.plist"
SHARED_DIR="/Library/Application Support/MacCare"

LEGACY_LABEL="com.luciocw.chargecap.daemon"
LEGACY_DIR="/Library/Application Support/ChargeCap"

if [[ $EUID -ne 0 ]]; then
    echo "Este script precisa rodar como root (use sudo)." >&2
    exit 1
fi
if [[ $# -ne 2 ]]; then
    echo "Uso: $0 <maccare-helper> <plist>" >&2
    exit 1
fi

HELPER_SRC="$1"
PLIST_SRC="$2"

# Para a versão anterior, se houver.
launchctl bootout "system/$LABEL" 2>/dev/null || true

install -d -m 775 -o root -g admin "$SHARED_DIR"

# Migração do ChargeCap 1.0: leva as configurações e remove o serviço antigo.
if [[ -f "/Library/LaunchDaemons/$LEGACY_LABEL.plist" || -d "$LEGACY_DIR" ]]; then
    launchctl bootout "system/$LEGACY_LABEL" 2>/dev/null || true
    for file in settings.json status.json; do
        if [[ -f "$LEGACY_DIR/$file" && ! -f "$SHARED_DIR/$file" ]]; then
            cp "$LEGACY_DIR/$file" "$SHARED_DIR/$file"
        fi
    done
    rm -f "/Library/LaunchDaemons/$LEGACY_LABEL.plist" /Library/PrivilegedHelperTools/chargecapd
    rm -rf "$LEGACY_DIR"
    rm -f /var/log/chargecapd.log
    echo "Instalação antiga do ChargeCap migrada."
fi
sleep 1

install -d -m 755 -o root -g wheel /Library/PrivilegedHelperTools
install -m 755 -o root -g wheel "$HELPER_SRC" "$HELPER_DEST"
install -m 644 -o root -g wheel "$PLIST_SRC" "$PLIST_DEST"

for attempt in 1 2 3; do
    if launchctl bootstrap system "$PLIST_DEST" 2>/dev/null; then
        break
    fi
    if [[ $attempt -eq 3 ]]; then
        echo "Não foi possível iniciar o serviço." >&2
        exit 1
    fi
    sleep 1
done
launchctl enable "system/$LABEL"

echo "Serviço do MacCare instalado."
