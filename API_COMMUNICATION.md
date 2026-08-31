# Hermes & Obsidian - API Communication Protocol

## Service Communication Architecture

```
┌─────────────┐         ┌──────────────┐         ┌─────────┐
│   Hermes    │────────▶│  Obsidian    │────────▶│  Soyo   │
│ :3000       │         │  :4000       │         │  :5000  │
│ (Message    │         │  (Vault      │         │ (Core   │
│  Bus)       │         │   Sync)      │         │  API)   │
└─────────────┘         └──────────────┘         └─────────┘
       ▲                       ▲                       ▲
       │                       │                       │
       └───────────────────────┴───────────────────────┘
                    Nginx Reverse Proxy
                    (SSL/TLS Termination)
```

---

## 1. Authentication

### 1.1 OAuth2 / JWT Token Flow

**Step 1: Request Token from Soyo**

```bash
curl -X POST https://soyo.local/api/auth/token \
  -H "Content-Type: application/json" \
  -H "X-Service-ID: hermes" \
  -d '{
    "client_id": "hermes",
    "client_secret": "your-secret-key",
    "grant_type": "client_credentials",
    "scope": ["messages:read", "messages:write", "sync:write"]
  }'
```

**Response:**
```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "token_type": "Bearer",
  "expires_in": 3600,
  "scope": "messages:read messages:write sync:write"
}
```

**Step 2: Use Token in Requests**

```bash
curl -X GET https://soyo.local/api/data \
  -H "Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
```

### 1.2 Service-to-Service Headers

All inter-service requests must include these headers:

```http
Authorization: Bearer <JWT_TOKEN>
X-Service-ID: hermes|obsidian|soyo
X-Request-ID: <UUID>
X-Timestamp: <ISO8601>
X-Signature: <HMAC-SHA256>
```

---

## 2. Hermes → Obsidian Communication

### 2.1 Sync Endpoint

**POST /obsidian/sync**

Hermes sends batched messages to Obsidian vault.

**Request:**
```json
{
  "sync_id": "sync_20260831_001",
  "timestamp": "2026-08-31T10:00:00Z",
  "messages": [
    {
      "id": "msg_001",
      "type": "text|file|metadata|event",
      "content": "...",
      "source": "hermes",
      "priority": "normal|high|critical",
      "tags": ["tag1", "tag2"],
      "metadata": {
        "author": "system",
        "created_at": "2026-08-31T10:00:00Z"
      }
    },
    {
      "id": "msg_002",
      "type": "event",
      "content": "User action detected",
      "source": "hermes",
      "priority": "normal"
    }
  ],
  "batch_metadata": {
    "total_messages": 2,
    "total_size_bytes": 4096,
    "compression": "gzip"
  }
}
```

**Response (200 OK):**
```json
{
  "status": "success",
  "sync_id": "sync_20260831_001",
  "received_count": 2,
  "processed_count": 2,
  "failed_count": 0,
  "vault_version": "v1.2.3",
  "sync_duration_ms": 45
}
```

**Error Response (400/500):**
```json
{
  "status": "error",
  "code": "SYNC_FAILED",
  "message": "Failed to sync messages",
  "details": {
    "error_count": 1,
    "errors": [
      {
        "message_id": "msg_002",
        "error": "Invalid message format",
        "code": "INVALID_MESSAGE"
      }
    ]
  }
}
```

### 2.2 Retry Logic

```
Try 1 ──X──> Wait 1s
Try 2 ──X──> Wait 2s
Try 3 ──X──> Wait 4s
Try 4 ──X──> Fail & Queue
```

Configuration in `.env`:
```
HERMES_RETRY_ATTEMPTS=3
HERMES_RETRY_DELAY=1000
HERMES_RETRY_BACKOFF=exponential
```

---

## 3. Obsidian → Hermes Communication

### 3.1 Acknowledgment Endpoint

**POST /hermes/ack**

Obsidian acknowledges successful sync and reports back status.

**Request:**
```json
{
  "sync_id": "sync_20260831_001",
  "status": "completed|partial|failed",
  "timestamp": "2026-08-31T10:00:05Z",
  "vault_info": {
    "version": "v1.2.3",
    "message_count": 2,
    "total_size_bytes": 4096
  },
  "processed_messages": [
    {
      "id": "msg_001",
      "status": "stored",
      "vault_id": "vault_msg_001",
      "storage_path": "/vault/2026/08/31/msg_001.md"
    },
    {
      "id": "msg_002",
      "status": "stored",
      "vault_id": "vault_msg_002",
      "storage_path": "/vault/2026/08/31/msg_002.md"
    }
  ],
  "performance": {
    "processing_time_ms": 45,
    "storage_time_ms": 30,
    "index_time_ms": 15
  }
}
```

**Response (200 OK):**
```json
{
  "status": "acknowledged",
  "sync_id": "sync_20260831_001",
  "message": "ACK received, sync marked as completed"
}
```

### 3.2 Change Notification

**POST /hermes/notify**

Obsidian notifies Hermes of vault changes.

**Request:**
```json
{
  "event_type": "vault_changed",
  "timestamp": "2026-08-31T10:00:10Z",
  "changes": [
    {
      "message_id": "msg_001",
      "action": "added|modified|deleted",
      "vault_id": "vault_msg_001",
      "new_state": {...},
      "old_state": {...}
    }
  ]
}
```

---

## 4. Both → Soyo API Communication

### 4.1 Health Check

**GET /api/health**

```bash
curl -i https://soyo.local/api/health
```

**Response (200 OK):**
```json
{
  "status": "ok",
  "timestamp": "2026-08-31T10:00:00Z",
  "services": {
    "hermes": "healthy",
    "obsidian": "healthy",
    "database": "healthy",
    "cache": "healthy"
  },
  "version": "1.0.0"
}
```

### 4.2 Event Publishing

**POST /api/events**

Both Hermes and Obsidian can publish events to Soyo.

**Request:**
```json
{
  "event_type": "message_created|vault_synced|sync_failed",
  "source_service": "hermes|obsidian",
  "timestamp": "2026-08-31T10:00:00Z",
  "data": {
    "event_id": "evt_123",
    "user_id": "user_456",
    "details": {...}
  },
  "correlation_id": "corr_789"
}
```

**Response (201 Created):**
```json
{
  "event_id": "evt_123",
  "status": "accepted",
  "timestamp": "2026-08-31T10:00:00Z"
}
```

### 4.3 Data Operations

**GET /api/data/{resource}**

Retrieve data from Soyo.

```bash
curl -H "Authorization: Bearer $TOKEN" \
  https://soyo.local/api/data/messages?limit=100&offset=0
```

**POST /api/data/{resource}**

Create/update data in Soyo.

```bash
curl -X POST -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  https://soyo.local/api/data/messages \
  -d '{
    "message_id": "msg_001",
    "content": "...",
    "metadata": {...}
  }'
```

---

## 5. WebSocket Real-Time Communication

### 5.1 Connection Establishment

**Hermes WebSocket:**
```javascript
const ws = new WebSocket('wss://soyo.local/hermes/ws');

ws.addEventListener('open', () => {
  ws.send(JSON.stringify({
    type: 'auth',
    token: 'Bearer eyJhbGci...'
  }));
});

ws.addEventListener('message', (event) => {
  const message = JSON.parse(event.data);
  console.log('Received:', message);
});
```

### 5.2 Message Format

```json
{
  "type": "message|ack|heartbeat|error",
  "id": "msg_uuid_v4",
  "service": "hermes|obsidian|soyo",
  "timestamp": "2026-08-31T10:00:00Z",
  "data": {...},
  "correlation_id": "corr_uuid"
}
```

### 5.3 Heartbeat

Every 30 seconds, send heartbeat to keep connection alive:

```json
{
  "type": "heartbeat",
  "timestamp": "2026-08-31T10:00:30Z"
}
```

---

## 6. Error Handling

### 6.1 Standard Error Response

```json
{
  "status": "error",
  "code": "ERROR_CODE",
  "message": "Human-readable error message",
  "timestamp": "2026-08-31T10:00:00Z",
  "request_id": "req_123",
  "details": {
    "field": "error description"
  }
}
```

### 6.2 Common Error Codes

| Code | HTTP | Description |
|------|------|-------------|
| `UNAUTHORIZED` | 401 | Invalid/missing authentication |
| `FORBIDDEN` | 403 | No permission to access resource |
| `NOT_FOUND` | 404 | Resource not found |
| `INVALID_REQUEST` | 400 | Bad request format |
| `SYNC_FAILED` | 422 | Sync operation failed |
| `SERVICE_UNAVAILABLE` | 503 | Service temporarily down |
| `TIMEOUT` | 504 | Request timeout |

### 6.3 Retry Strategy

```javascript
async function callWithRetry(fn, maxRetries = 3) {
  for (let i = 0; i < maxRetries; i++) {
    try {
      return await fn();
    } catch (error) {
      if (!isRetryable(error) || i === maxRetries - 1) throw error;
      await sleep(Math.pow(2, i) * 1000); // Exponential backoff
    }
  }
}

function isRetryable(error) {
  return error.status >= 500 || error.code === 'TIMEOUT';
}
```

---

## 7. Rate Limiting

All endpoints respect rate limiting:

```
X-RateLimit-Limit: 1000
X-RateLimit-Remaining: 999
X-RateLimit-Reset: 1693386000
```

**Limits:**
- Hermes ↔ Obsidian: 100 req/min
- Any service ↔ Soyo: 1000 req/min
- WebSocket: 10 msg/sec per connection

---

## 8. Request/Response Examples

### 8.1 Complete Sync Flow Example

**1. Hermes prepares sync:**
```bash
SYNC_ID=$(uuidgen)
TOKEN=$(curl -s -X POST https://soyo.local/api/auth/token \
  -d '{"client_id":"hermes","client_secret":"secret"}' \
  | jq -r '.access_token')
```

**2. Hermes sends to Obsidian:**
```bash
curl -X POST https://soyo.local/obsidian/sync \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d @sync_payload.json
```

**3. Obsidian processes and responds:**
```bash
# Obsidian automatically sends ACK
curl -X POST https://soyo.local/hermes/ack \
  -H "Authorization: Bearer $OBSIDIAN_TOKEN" \
  -d '{
    "sync_id": "'$SYNC_ID'",
    "status": "completed",
    "processed_count": 42
  }'
```

**4. Hermes confirms in Soyo:**
```bash
curl -X POST https://soyo.local/api/events \
  -H "Authorization: Bearer $TOKEN" \
  -d '{
    "event_type": "sync_completed",
    "source_service": "hermes",
    "data": {"sync_id": "'$SYNC_ID'"}
  }'
```

---

## 9. Testing & Debugging

### 9.1 cURL Testing

```bash
# Test Hermes health
curl -v http://localhost:3000/health

# Test Obsidian health
curl -v http://localhost:4000/health

# Test Soyo API health
curl -v http://localhost:5000/health

# Test sync endpoint
curl -X POST http://localhost:4000/obsidian/sync \
  -H "Content-Type: application/json" \
  -d '{"sync_id":"test","messages":[]}'
```

### 9.2 Postman Collection

Import this Postman collection for testing:
- Available in `./postman_collection.json`
- Contains all endpoint examples
- Pre-configured auth and variables

### 9.3 Logging

Set `LOG_LEVEL=debug` in `.env` for verbose logging:

```
HERMES_LOG_LEVEL=debug
OBSIDIAN_LOG_LEVEL=debug
SOYO_LOG_LEVEL=debug
```

---

## 10. Performance Tuning

### 10.1 Batch Size Optimization

```
Message Count | Batch Size | Sync Time
1-10          | 10         | ~10ms
10-100        | 50         | ~30ms
100-1000      | 100        | ~50ms
1000+         | 500        | ~150ms
```

Configure in `.env`:
```
HERMES_BATCH_SIZE=100
HERMES_BATCH_TIMEOUT=5000
```

### 10.2 Connection Pooling

```
HTTP Keep-Alive: enabled
Max connections: 100
Connection timeout: 30s
```

---

## Changelog

**v1.0.0** (2026-08-31)
- Initial API specification
- Sync protocol defined
- WebSocket support documented
- Error handling standardized
