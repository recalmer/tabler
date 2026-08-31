# Hermes & Obsidian auf Soyo - Konfigurationsguide

## Übersicht

Dieses Dokument beschreibt die optimale Konfiguration von **Hermes** und **Obsidian**, die parallel auf der **Soyo**-Plattform laufen.

```
┌─────────────────────────────────────────┐
│         Nginx Reverse Proxy (80/443)    │
├─────────────────────────────────────────┤
│                                         │
├──────────────────┬──────────────────┬───┤
│                  │                  │   │
│  Hermes :3000    │ Obsidian :4000   │   │ Soyo :5000
│  (Messaging)     │ (Sync/Vault)     │   │ (Platform)
│                  │                  │   │
└──────────────────┴──────────────────┴───┘
         ↓                  ↓              ↓
    Broadcast         Synchronization   API Backend
    Messages          Vault Data        Core Services
```

---

## 1. Deployment-Setup

### 1.1 Voraussetzungen
- Docker & Docker Compose
- Mindestens 2GB RAM
- Ports 80, 443, 3000, 4000, 5000 verfügbar

### 1.2 Quick Start
```bash
# .env Datei erstellen
cp .env.example .env

# Konfiguration anpassen
nano .env

# Services starten
docker-compose up -d

# Status prüfen
docker-compose ps
docker-compose logs -f
```

---

## 2. Kommunikationsmuster

### 2.1 Service-to-Service Kommunikation

#### Hermes → Obsidian (Daten-Push)
```
Hermes                 Obsidian
  │                       │
  └──► /obsidian/sync ───►│
       (HTTP POST)         │
       - Messages          │
       - Events            │
       - Metadata          │
```

**Endpoint:** `POST /obsidian/sync`

**Payload:**
```json
{
  "type": "message_event",
  "timestamp": "2026-08-31T10:00:00Z",
  "data": {
    "id": "msg_123",
    "source": "hermes",
    "content": "...",
    "metadata": {...}
  }
}
```

#### Obsidian → Hermes (Sync-Bestätigung)
```
Obsidian               Hermes
  │                      │
  └──► /hermes/ack ─────►│
       (HTTP POST)        │
       - Sync Status      │
       - Vault Updates    │
```

**Endpoint:** `POST /hermes/ack`

**Payload:**
```json
{
  "sync_id": "sync_123",
  "status": "completed",
  "timestamp": "2026-08-31T10:00:05Z",
  "vault_version": "v1.2.3",
  "processed_count": 42
}
```

#### Beide → Soyo (API Calls)
```
Hermes/Obsidian        Soyo
  │                      │
  └──► /api/... ────────►│
       (HTTP REST)        │
       - Auth             │
       - Data Updates     │
       - Events           │
```

**Endpoints:**
- `GET /api/health` - Status Check
- `POST /api/auth/token` - Authentication
- `POST /api/events` - Event Publishing
- `GET/POST /api/data` - Data Management

### 2.2 WebSocket-Kommunikation (Real-time)

Für echte Echtzeit-Kommunikation verwenden wir WebSockets:

```
Client ←──→ Nginx ←──→ Hermes/Obsidian
          (SSL/TLS)
```

**WebSocket-URLs:**
```
wss://soyo.local/hermes/ws    # Hermes Real-time
wss://soyo.local/obsidian/ws  # Obsidian Real-time
wss://soyo.local/api/ws       # Soyo Platform Events
```

**WebSocket Message Format:**
```json
{
  "type": "message|sync|heartbeat",
  "id": "msg_uuid",
  "service": "hermes|obsidian",
  "timestamp": "ISO8601",
  "data": {...}
}
```

---

## 3. Konfigurationsoptionen

### 3.1 Umgebungsvariablen (.env)

```bash
# Hermes
HERMES_SYNC_INTERVAL=5000        # Sync alle 5 Sekunden
HERMES_BATCH_SIZE=100            # Nachrichten pro Batch
HERMES_RETRY_ATTEMPTS=3          # Retry-Versuche
HERMES_RETRY_DELAY=1000          # Delay zwischen Retries (ms)

# Obsidian
OBSIDIAN_CACHE_TTL=3600          # Cache-Gültigkeit (Sekunden)
OBSIDIAN_SYNC_TIMEOUT=30000      # Sync-Timeout (ms)
OBSIDIAN_MAX_VAULT_SIZE=5368709120  # 5GB Limit

# Soyo
SOYO_MAX_CONNECTIONS=1000        # Max. gleichzeitige Connections
SOYO_REQUEST_TIMEOUT=30000       # Request-Timeout (ms)
```

### 3.2 Performance-Tuning

#### 3.2.1 Hermes
```yaml
# docker-compose.yml - Hermes Service
  hermes:
    resources:
      limits:
        cpus: '1.0'
        memory: 512M
      reservations:
        cpus: '0.5'
        memory: 256M
```

#### 3.2.2 Obsidian
```yaml
  obsidian:
    resources:
      limits:
        cpus: '1.0'
        memory: 512M
      reservations:
        cpus: '0.5'
        memory: 256M
```

#### 3.2.3 Soyo Platform
```yaml
  soyo:
    resources:
      limits:
        cpus: '2.0'
        memory: 1G
      reservations:
        cpus: '1.0'
        memory: 512M
```

### 3.3 Netzwerk-Konfiguration

**Nginx Rate Limiting:**
```nginx
limit_req_zone $binary_remote_addr zone=general:10m rate=10r/s;
limit_req zone=general burst=20 nodelay;
```

**Hermes Limits:**
- 10 requests/sec (allgemein)
- 20 burst allowed
- 5 requests/sec für WebSocket

**Obsidian Limits:**
- 10 requests/sec (allgemein)
- 20 burst allowed
- 5 requests/sec für WebSocket

---

## 4. Datensynchronisierung

### 4.1 Sync-Flow

```
1. Hermes sammelt Messages (Buffer)
   ↓
2. Nach SYNC_INTERVAL (5s) oder Buffer voll
   ↓
3. POST zu /obsidian/sync mit Batch
   ↓
4. Obsidian speichert in Vault
   ↓
5. Obsidian sendet ACK zu /hermes/ack
   ↓
6. Hermes markiert als "synced"
```

### 4.2 Fehlerbehandlung

**Bei Sync-Fehler:**
1. Hermes speichert lokal (Queue)
2. Retry nach RETRY_DELAY
3. Max RETRY_ATTEMPTS Versuche
4. Nach fehlgeschlagen: Alert to Soyo API

**Dead Letter Queue (DLQ):**
```
failed_sync.json (lokal in Hermes)
├── timestamp
├── attempt_count
├── error_message
└── payload
```

---

## 5. Security-Konfiguration

### 5.1 TLS/SSL

```bash
# Selbstsigniertes Zertifikat erstellen (Entwicklung)
mkdir -p ssl
openssl req -x509 -newkey rsa:4096 -nodes \
  -out ssl/cert.pem -keyout ssl/key.pem -days 365

# In Produktion: Let's Encrypt verwenden
```

### 5.2 Authentication (JWT)

Alle Inter-Service Calls müssen einen gültigen JWT-Token enthalten:

```
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Token Generation:**
```bash
# POST /api/auth/token
curl -X POST https://soyo.local/api/auth/token \
  -H "Content-Type: application/json" \
  -d '{
    "client_id": "hermes",
    "client_secret": "secret123",
    "scope": "messages:write,sync:read"
  }'
```

### 5.3 CORS-Konfiguration

```nginx
add_header Access-Control-Allow-Origin "http://localhost:3000, http://localhost:4000, http://localhost:5000" always;
add_header Access-Control-Allow-Methods "GET, POST, PUT, DELETE, OPTIONS" always;
add_header Access-Control-Allow-Headers "Content-Type, Authorization" always;
```

---

## 6. Monitoring & Logging

### 6.1 Health Checks

```bash
# Alle Services überprüfen
curl https://soyo.local/health

# Individual Services
curl https://soyo.local/hermes/health
curl https://soyo.local/obsidian/health
curl https://soyo.local/api/health
```

### 6.2 Logs abrufen

```bash
# Alle Logs
docker-compose logs -f

# Einzelne Services
docker-compose logs -f hermes
docker-compose logs -f obsidian
docker-compose logs -f soyo
docker-compose logs -f nginx
```

### 6.3 Metriken

**Zu exportierende Metriken:**
- `hermes_messages_total` - Gesamtzahl Nachrichten
- `hermes_sync_duration_ms` - Sync-Dauer
- `obsidian_vault_size_bytes` - Vault-Größe
- `obsidian_sync_lag_ms` - Sync-Verzögerung
- `soyo_api_requests_total` - API-Requests
- `soyo_api_duration_ms` - API-Latenz

---

## 7. Troubleshooting

### Problem: Services starten nicht

```bash
# Logs prüfen
docker-compose logs

# Ports überprüfen
lsof -i :3000 -i :4000 -i :5000

# Services neu starten
docker-compose restart
```

### Problem: Sync-Fehler zwischen Hermes und Obsidian

```bash
# Logs für Sync-Fehler prüfen
docker-compose logs hermes | grep -i sync
docker-compose logs obsidian | grep -i sync

# Netzwerk-Konnektivität prüfen
docker-compose exec hermes curl -v http://obsidian:4000/health
```

### Problem: SSL-Fehler

```bash
# Zertifikat überprüfen
openssl x509 -in ssl/cert.pem -text -noout

# Nginx-Konfiguration testen
docker-compose exec nginx nginx -t
```

---

## 8. Produktions-Checkliste

- [ ] SSL-Zertifikate konfiguriert (Let's Encrypt)
- [ ] JWT-Secrets gesetzt (.env)
- [ ] CORS-Origins konfiguriert
- [ ] Database-Credentials in .env
- [ ] Monitoring eingerichtet
- [ ] Backups konfiguriert
- [ ] Logs-Rotation eingerichtet
- [ ] Rate Limiting getestet
- [ ] Load Test durchgeführt
- [ ] Disaster Recovery Plan

---

## 9. Wichtige URLs

| Service | Port | URL |
|---------|------|-----|
| Nginx (HTTP) | 80 | http://soyo.local |
| Nginx (HTTPS) | 443 | https://soyo.local |
| Hermes API | 3000 | http://hermes:3000 (intern) |
| Obsidian API | 4000 | http://obsidian:4000 (intern) |
| Soyo API | 5000 | http://soyo:5000 (intern) |
| Hermes WS | - | wss://soyo.local/hermes/ws |
| Obsidian WS | - | wss://soyo.local/obsidian/ws |
| Soyo WS | - | wss://soyo.local/api/ws |

---

## Kontakt & Support

Bei Fragen oder Problemen: rene@it-calmer.de
