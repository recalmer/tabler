#!/usr/bin/env bash
# Native Installation von hermes-agent auf dem GX10
set -euo pipefail

echo "=== Installiere hermes-agent ==="
curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash

echo
echo "=== Shell neuladen ==="
# shellcheck disable=SC1090
source ~/.bashrc

echo
echo "=== Version pruefen ==="
hermes --version || echo "hermes-Befehl noch nicht im PATH - neue Shell/SSH-Session oeffnen und 'hermes --version' pruefen"

echo
echo "=== Naechste Schritte (manuell, interaktiv) ==="
cat <<'EOF'
1. Provider konfigurieren:
     hermes model
   -> "Anthropic" waehlen, OAuth-Flow im Browser abschliessen
   (Alternativ: export ANTHROPIC_API_KEY=... vor 'hermes model')

2. Verfuegbare Modelle pruefen:
     hermes model --list

3. Kurz testen:
     hermes

4. Gateway (Hintergrunddienst) starten:
     hermes gateway
EOF
