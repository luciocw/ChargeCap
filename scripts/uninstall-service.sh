#!/bin/bash
# Remove o serviço do MacCare e devolve a carga ao padrão de fábrica (até 100%).
set -euo pipefail

LABEL="com.luciocw.maccare.helper"
HELPER_PATH="/Library/PrivilegedHelperTools/maccare-helper"
PLIST_PATH="/Library/LaunchDaemons/$LABEL.plist"
SHARED_DIR="/Library/Application Support/MacCare"

if [[ $EUID -ne 0 ]]; then
    echo "Este script precisa rodar como root (use sudo)." >&2
    exit 1
fi

launchctl bootout "system/$LABEL" 2>/dev/null || true

if [[ -x "$HELPER_PATH" ]]; then
    "$HELPER_PATH" --reset || true
fi

# Itens de inicialização desligados pelo app voltam ao lugar antes de apagar a pasta.
if [[ -d "$SHARED_DIR/Desativados" ]]; then
    for stored in "$SHARED_DIR/Desativados"/*__*.plist; do
        [[ -e "$stored" ]] || continue
        name="$(basename "$stored")"
        folder="${name%%__*}"
        file="${name#*__}"
        if [[ "$folder" == "LaunchAgents" || "$folder" == "LaunchDaemons" ]]; then
            mv -n "$stored" "/Library/$folder/$file" || true
        fi
    done
fi

rm -f "$PLIST_PATH" "$HELPER_PATH"
rm -rf "$SHARED_DIR"
rm -f /var/log/maccare-helper.log

echo "Serviço do MacCare removido. A bateria volta a carregar até 100%."
