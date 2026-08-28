#!/usr/bin/env bash
# IBM Storage Protect BA Client – Installation (Linux DEB)
# Bezieht die aktuelle Version aus dem zentralen Manifest-Repository.
set -euo pipefail

MANIFEST_URL="https://git-pub.comramo.net/IN/IBM-ISP-BA-Client/raw/branch/main/manifest.json"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "==> Manifest abrufen: $MANIFEST_URL"
curl -fsSL "$MANIFEST_URL" -o "$WORK_DIR/manifest.json"

DOWNLOAD_URL=$(python3 -c "
import json, sys
with open('$WORK_DIR/manifest.json') as f:
    m = json.load(f)
p = m['platforms'].get('linux_deb')
if not p:
    sys.exit('linux_deb nicht im Manifest gefunden')
print(p['download_url'])
")

SHA256_URL=$(python3 -c "
import json, sys
with open('$WORK_DIR/manifest.json') as f:
    m = json.load(f)
print(m['platforms']['linux_deb']['sha256_url'])
")

FILENAME=$(basename "$DOWNLOAD_URL")
VERSION=$(python3 -c "
import json
with open('$WORK_DIR/manifest.json') as f:
    m = json.load(f)
print(m['platforms']['linux_deb']['version'])
")

echo "==> Lade IBM SP BA Client v$VERSION herunter ..."
curl -fL "$DOWNLOAD_URL" -o "$WORK_DIR/$FILENAME"
curl -fL "$SHA256_URL"   -o "$WORK_DIR/${FILENAME}.sha256"

echo "==> Prüfsumme verifizieren ..."
(cd "$WORK_DIR" && sha256sum -c "${FILENAME}.sha256")

echo "==> Entpacken ..."
tar -xf "$WORK_DIR/$FILENAME" -C "$WORK_DIR"

echo "==> Pakete installieren ..."
# BA-Client-Pakete (Basis + API) installieren
dpkg -i "$WORK_DIR"/ibmtsmapi_*.deb  2>/dev/null || true
dpkg -i "$WORK_DIR"/ibmtsmclient_*.deb

echo "==> IBM SP BA Client v$VERSION erfolgreich installiert."
