#!/bin/bash
# Remove o serviço do ChargeCap e devolve o Mac ao comportamento de fábrica (carga até 100%).
set -euo pipefail

LABEL="com.luciocw.chargecap.daemon"
DAEMON_PATH="/Library/PrivilegedHelperTools/chargecapd"
PLIST_PATH="/Library/LaunchDaemons/$LABEL.plist"
SHARED_DIR="/Library/Application Support/ChargeCap"

if [[ $EUID -ne 0 ]]; then
    echo "Este script precisa rodar como root (use sudo)." >&2
    exit 1
fi

launchctl bootout "system/$LABEL" 2>/dev/null || true

if [[ -x "$DAEMON_PATH" ]]; then
    "$DAEMON_PATH" --reset || true
fi

rm -f "$PLIST_PATH" "$DAEMON_PATH"
rm -rf "$SHARED_DIR"
rm -f /var/log/chargecapd.log

echo "ChargeCap removido. O Mac volta a carregar até 100%."
