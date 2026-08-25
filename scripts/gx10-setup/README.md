# GX10 Hermes-Agent Setup

Setup scripts for the ASUS GX10 (NVIDIA DGX Spark) inference server running
Hermes-Agent with Anthropic Claude as the LLM provider.

## System

- **Hardware**: ASUS GX10 (NVIDIA Grace-Blackwell GB10, ARM64/aarch64)
- **OS**: Ubuntu (kernel 6.17)
- **GPU**: NVIDIA GB10 with Unified Memory
- **Disk**: ~915 GB
- **User**: rene (SSH access from Soyo Windows11 client)

## Scripts

### `gx10-check.sh`

Run this first to verify prerequisites before installing Hermes-Agent:

```bash
bash gx10-check.sh
```

Checks: OS, NVIDIA driver/CUDA, memory, disk, Docker, NVIDIA Container Toolkit,
SSH config, firewall, open ports, NTP, Python/Conda.

### `install-hermes-agent.sh`

Native installation of hermes-agent via the official installer:

```bash
bash install-hermes-agent.sh
```

**Note**: The official one-liner is sufficient:
```bash
curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash
```

## Installed Configuration

- **Hermes version**: v0.20.5 (2026.8.19)
- **Install method**: git, into `~/.hermes/`
- **LLM provider**: Anthropic (OAuth via Claude account)
- **Default model**: claude-haiku-4-5-20251001 (cost-optimized)
- **Browser**: Browser Use (CLI 3.0)
- **Search**: Exa (keyless free tier)
- **TTS**: Microsoft Edge TTS (free)
- **Gateway**: systemd user service (`hermes-gateway.service`), linger enabled

## Useful Commands

```bash
hermes                          # Start CLI chat
hermes gateway status           # Check gateway service
hermes gateway start/stop       # Control gateway
journalctl --user -u hermes-gateway -f  # View gateway logs
hermes doctor                   # Diagnose issues
hermes setup                    # Re-run wizard
hermes setup model              # Change model/provider
hermes config                   # View current config
```

## Key Files on GX10

```
~/.hermes/config.yaml    # Main configuration
~/.hermes/.env           # API keys
~/.hermes/cron/          # Scheduled tasks
~/.hermes/sessions/      # Session history
~/.hermes/logs/          # Logs
```
