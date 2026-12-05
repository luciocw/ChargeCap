#!/bin/bash
# Instala o serviço root do ChargeCap. Chamado pelo app (com a senha de administrador)
# ou manualmente: sudo ./scripts/install-service.sh <caminho/chargecapd> <caminho/plist>
set -euo pipefail

LABEL="com.luciocw.chargecap.daemon"
DAEMON_DEST="/Library/PrivilegedHelperTools/chargecapd"
PLIST_DEST="/Library/LaunchDaemons/$LABEL.plist"
SHARED_DIR="/Library/Application Support/ChargeCap"

if [[ $EUID -ne 0 ]]; then
    echo "Este script precisa rodar como root (use sudo)." >&2
    exit 1
fi
if [[ $# -ne 2 ]]; then
    echo "Uso: $0 <chargecapd> <plist>" >&2
    exit 1
fi

DAEMON_SRC="$1"
PLIST_SRC="$2"

# Para a versão anterior, se houver.
launchctl bootout "system/$LABEL" 2>/dev/null || true
sleep 1

install -d -m 755 -o root -g wheel /Library/PrivilegedHelperTools
install -m 755 -o root -g wheel "$DAEMON_SRC" "$DAEMON_DEST"
# Pasta compartilhada: o app (usuário admin) grava as configurações, o serviço grava o status.
install -d -m 775 -o root -g admin "$SHARED_DIR"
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

echo "Serviço do ChargeCap instalado."
