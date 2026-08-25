#!/usr/bin/env bash
# Voraussetzungs-Check für Hermes-Server-Setup auf dem GX10
set -uo pipefail

hr() { printf '\n=== %s ===\n' "$1"; }

hr "OS / Kernel"
lsb_release -a 2>/dev/null || cat /etc/os-release
uname -r

hr "NVIDIA Treiber / CUDA"
if command -v nvidia-smi >/dev/null; then
  nvidia-smi
else
  echo "FEHLT: nvidia-smi nicht gefunden"
fi

hr "Speicher (Unified Memory bei GB10 wichtiger als nvidia-smi VRAM-Anzeige)"
free -h

hr "Festplatte / Platz für Modelle"
df -h /

hr "Docker"
if command -v docker >/dev/null; then
  docker --version
  systemctl is-active docker
else
  echo "FEHLT: Docker nicht installiert"
fi

hr "NVIDIA Container Toolkit"
if command -v nvidia-ctk >/dev/null; then
  nvidia-ctk --version
  echo "-- Test: GPU im Container sichtbar? --"
  docker run --rm --gpus all nvidia/cuda:13.0.0-base-ubuntu24.04 nvidia-smi 2>&1 | head -20
else
  echo "FEHLT: nvidia-container-toolkit nicht installiert"
fi

hr "SSH-Server Konfiguration"
grep -E '^(PasswordAuthentication|PermitRootLogin|PubkeyAuthentication)' /etc/ssh/sshd_config 2>/dev/null || echo "keine expliziten Einträge gefunden (Defaults aktiv)"

hr "Firewall"
if command -v ufw >/dev/null; then
  sudo ufw status verbose
else
  echo "ufw nicht installiert"
fi

hr "Offene Ports (lauschende Dienste)"
ss -tulpn 2>/dev/null | head -30

hr "Zeit-/NTP-Sync"
timedatectl

hr "Vorhandene Python/Conda-Umgebungen (falls für Serving relevant)"
command -v python3 && python3 --version
command -v conda && conda --version

echo
echo "=== Fertig. Bitte Ausgabe komplett zurückschicken. ==="
