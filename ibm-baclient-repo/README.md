# IBM Storage Protect BA Client – Lokaler Mirror

Dieses Repository stellt die aktuellen Installationspakete des  
**IBM Storage Protect Backup-Archive (BA) Client** als lokale Quelle  
im internen Netzwerk bereit.

Die Dateien werden automatisch wöchentlich (Mittwoch 03:00 Uhr) vom  
öffentlichen IBM Software-Distributionsserver geprüft und bei neuen  
Versionen als Release-Asset hinterlegt.

---

## Aktuelle Versionen

Die jeweils aktuelle Version und die zugehörigen Download-URLs  
sind in der Datei [`manifest.json`](manifest.json) dokumentiert.

| Platform    | Paket-Typ | Dateinamen-Muster                           |
|-------------|-----------|---------------------------------------------|
| Windows x64 | `.exe`    | `8.2.x.x-TIV-TSMBAC-WinX64.exe`           |
| Linux DEB   | `.tar`    | `8.2.x.x-TIV-TSMBAC-LinuxX86_DEB.tar`     |
| Linux RPM   | `.tar`    | `8.2.x.x-TIV-TSMBAC-LinuxX86.tar`         |

Jedes Paket wird mit der originalen IBM-Prüfsummendatei  
(`.sha256sum.txt`) zusammen als Release-Asset abgelegt.

---

## Download für Installationsskripte

### Über manifest.json (empfohlen)

Die `manifest.json` enthält immer die aktuellen Download-URLs:

```bash
# Aktuelle Download-URL für Linux DEB ermitteln
MANIFEST="https://git-pub.comramo.net/IN/IBM-ISP-BA-Client/raw/branch/main/manifest.json"
URL=$(curl -fsSL "$MANIFEST" | python3 -c \
  "import json,sys; print(json.load(sys.stdin)['platforms']['linux_deb']['download_url'])")
curl -fL "$URL" -o ibm-baclient.tar
```

```powershell
# Windows: aktuelle URL ermitteln
$manifest = Invoke-RestMethod "https://git-pub.comramo.net/IN/IBM-ISP-BA-Client/raw/branch/main/manifest.json"
$url = $manifest.platforms.windows.download_url
Start-BitsTransfer -Source $url -Destination "ibm-baclient.exe"
```

### Fertige Installationsskripte

Im Verzeichnis [`scripts/`](scripts/) liegen vorgefertigte Skripte:

| Datei                              | Zweck                                 |
|------------------------------------|---------------------------------------|
| `install-baclient-linux-deb.sh`    | Installation auf Debian/Ubuntu        |
| `install-baclient-linux-rpm.sh`    | Installation auf RHEL/SLES/CentOS     |
| `get-download-url.ps1`             | Windows-Download-URL per PowerShell   |

---

## Repository-Struktur

```
.
├── .forgejo/
│   └── workflows/
│       └── sync-ibm-baclient.yml   ← Automatisierter Sync-Workflow
├── scripts/
│   ├── install-baclient-linux-deb.sh
│   ├── install-baclient-linux-rpm.sh
│   └── get-download-url.ps1
├── manifest.json                   ← Aktuelle Versionen und URLs
└── README.md
```

Die eigentlichen Binärdateien liegen **nicht im Git-Repository**,  
sondern als [Release-Assets](releases) — so bleibt das Repository schlank.

---

## IBM-Quell-URLs

Der Workflow prüft folgende IBM-Verzeichnisse und wählt automatisch  
die jeweils höchste verfügbare Version:

| Platform    | Typ       | IBM-URL |
|-------------|-----------|---------|
| Windows x64 | Haupt     | `maintenance/client/v8r2/Windows/x64/v822/` |
| Windows x64 | Patch     | `patches/client/v8r2/Windows/x64/v821/` |
| Linux DEB   | Haupt     | `maintenance/client/v8r2/Linux/LinuxX86_DEB/BA/v822/` |
| Linux DEB   | Patch     | `patches/client/v8r1/Linux/LinuxX86_DEB/v8127/` |
| Linux RPM   | Haupt     | `maintenance/client/v8r2/Linux/LinuxX86/BA/v822/` |
| Linux RPM   | Patch     | `patches/client/v8r1/Linux/LinuxX86/BA/v8127/` |

Basis-URL: `https://www3.software.ibm.com/storage/tivoli-storage-management/`

---

## Workflow manuell starten

Als Repository-Owner kannst du den Sync-Workflow jederzeit manuell  
über die Forgejo-Oberfläche auslösen:

1. Repository öffnen → Reiter **Aktionen**
2. Workflow **„Sync IBM Storage Protect BA Client"** auswählen
3. Schaltfläche **„Workflow ausführen"** klicken

---

## Integrität der Pakete

Jedes heruntergeladene Paket wird vor dem Upload gegen die  
**originale IBM-Prüfsummendatei** (SHA256) verifiziert.  
Die Prüfsummendatei wird ebenfalls als Release-Asset hinterlegt,  
damit Installationsskripte die Integrität lokal prüfen können:

```bash
# Prüfsumme nach dem Download verifizieren
sha256sum -c 8.2.2.0-TIV-TSMBAC-LinuxX86_DEB.tar.sha256sum.txt
```
