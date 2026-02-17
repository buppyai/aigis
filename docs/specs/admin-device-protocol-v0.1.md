/**
 * AIGIS Admin-Device Protocol v0.1
 * 
 * Idempotent, versioned command queue for remote device management.
 * Guarantees: at-least-once delivery, idempotent commands, versioned policies.
 */

import { z } from "zod";

// ============================================================================
// COMMAND TYPES
// ============================================================================

export const DeviceCommandTypeSchema = z.enum([
  // Policy management
  "PUSH_POLICY",
  "ACTIVATE_POLICY_VERSION",
  
  // Enforcement states
  "ENTER_SAFE_MODE",
  "EXIT_SAFE_MODE",
  "FREEZE_DEVICE",
  "UNFREEZE_DEVICE",
  
  // App control
  "SHIELD_APP",
  "UNSHIELD_APP",
  "BLOCK_APP",
  "UNBLOCK_APP",
  "SET_TIME_LIMIT",
  
  // Network
  "UPDATE_DNS_CONFIG",
  "UPDATE_VPN_CONFIG",
  "NETWORK_CUT",
  "RESTORE_NETWORK",
  
  // Device control
  "LOCK_DEVICE",
  "REQUEST_SCREENSHOT",
  "WIPE_DEVICE",
  
  // Maintenance
  "SYNC_STATUS",
  "PING",
]);

export type DeviceCommandType = z.infer<typeof DeviceCommandTypeSchema>;

// ============================================================================
// COMMAND SCHEMA
// ============================================================================

export const DeviceCommandSchema = z.object({
  // Command identity
  commandId: z.string().uuid(),
  correlationId: z.string().uuid(), // For idempotency detection
  
  // Target
  deviceId: z.string().uuid(),
  familyId: z.string().uuid(),
  
  // Command details
  type: DeviceCommandTypeSchema,
  payload: z.record(z.unknown()).optional(),
  
  // Priority and timing
  priority: z.enum(["critical", "high", "normal", "low"]).default("normal"),
  createdAt: z.string().datetime(),
  expiresAt: z.string().datetime(), // TTL for command
  
  // Idempotency key (sha256 of type + payload + deviceId)
  idempotencyKey: z.string().regex(/^[a-f0-9]{64}$/),
  
  // Delivery tracking
  status: z.enum([
    "pending",      // Created, not yet sent
    "sent",         // Sent to FCM/APNs
    "delivered",    // Device acknowledged receipt
    "confirmed",    // Device confirmed execution
    "failed",       // Delivery or execution failed
    "expired",      // TTL exceeded
    "rejected",     // Device rejected (invalid, wrong version, etc.)
  ]).default("pending"),
  
  // Timestamps
  sentAt: z.string().datetime().optional(),
  deliveredAt: z.string().datetime().optional(),
  confirmedAt: z.string().datetime().optional(),
  failedAt: z.string().datetime().optional(),
  
  // Failure details
  failureReason: z.enum([
    "device_offline",
    "device_not_found",
    "invalid_payload",
    "policy_version_mismatch",
    "insufficient_permissions",
    "command_expired",
    "device_rejected",
    "delivery_timeout",
    "network_error",
  ]).optional(),
  
  failureDetails: z.string().max(1000).optional(),
  
  // Retry tracking
  retryCount: z.number().int().default(0),
  maxRetries: z.number().int().default(3),
  nextRetryAt: z.string().datetime().optional(),
  
  // Confirmation data (from device)
  confirmationData: z.record(z.unknown()).optional(),
});

export type DeviceCommand = z.infer<typeof DeviceCommandSchema>;

// ============================================================================
// COMMAND PAYLOADS
// ============================================================================

export const PushPolicyPayloadSchema = z.object({
  policyVersion: z.number().int(),
  policyHash: z.string().regex(/^[a-f0-9]{64}$/), // sha256 of policy JSON
  policyUrl: z.string().url(), // Signed URL to fetch full policy
  applyImmediately: z.boolean().default(true),
});

export const EnterSafeModePayloadSchema = z.object({
  mode: z.enum(["allowlist_only", "block_ai", "custom"]),
  allowedApps: z.array(z.string()).optional(), // Package names
  durationMinutes: z.number().int().optional(), // Auto-release after
  reason: z.string().max(500),
});

export const ShieldAppPayloadSchema = z.object({
  packageName: z.string(),
  durationMinutes: z.number().int().optional(),
  reason: z.string().max(500),
});

export const SetTimeLimitPayloadSchema = z.object({
  packageName: z.string(),
  dailyMinutes: z.number().int(),
  scheduleWindows: z.array(z.object({
    startTime: z.string().regex(/^([01]?[0-9]|2[0-3]):[0-5][0-9]$/),
    endTime: z.string().regex(/^([01]?[0-9]|2[0-3]):[0-5][0-9]$/),
    allowedMinutes: z.number().int(),
  })).optional(),
});

export const UpdateDnsConfigPayloadSchema = z.object({
  provider: z.enum(["nextdns", "cleanbrowsing", "custom", "disabled"]),
  configurationId: z.string().optional(), // For NextDNS
  customUrl: z.string().url().optional(),
  customServerIp: z.string().ip().optional(),
});

export const RequestScreenshotPayloadSchema = z.object({
  quality: z.enum(["low", "medium", "high"]).default("medium"),
  region: z.enum(["full_screen", "active_window"]).default("full_screen"),
  reason: z.string().max(500),
});

// Union of all payload types
export const CommandPayloadSchema = z.union([
  PushPolicyPayloadSchema,
  EnterSafeModePayloadSchema,
  ShieldAppPayloadSchema,
  SetTimeLimitPayloadSchema,
  UpdateDnsConfigPayloadSchema,
  RequestScreenshotPayloadSchema,
  z.record(z.unknown()), // Fallback for other types
]);

// ============================================================================
// DEVICE SYNC PROTOCOL
// ============================================================================

/**
 * Device initiates sync to report status and check for pending commands.
 * 
 * Flow:
 * 1. Device POSTs SyncRequest with current state
 * 2. Server returns SyncResponse with pending commands
 * 3. Device executes commands
 * 4. Device POSTs command confirmations
 */

export const DeviceSyncRequestSchema = z.object({
  // Device identity
  deviceId: z.string().uuid(),
  familyId: z.string().uuid(),
  
  // Authentication
  authToken: z.string(), // JWT or session token
  
  // Current state
  timestamp: z.string().datetime(),
  policyVersion: z.number().int(),
  policyHash: z.string().regex(/^[a-f0-9]{64}$/), // Current policy hash
  
  // Device status
  status: z.enum(["online", "offline", "safe_mode", "frozen", "locked"]),
  lastPolicyAppliedAt: z.string().datetime(),
  
  // Capabilities
  enrollmentType: z.enum(["consumer", "managed_mdm", "device_owner", "network_perimeter"]),
  platform: z.enum(["ios", "android", "windows", "macos", "linux"]),
  osVersion: z.string(),
  appVersion: z.string(),
  
  // Feature support
  supportedFeatures: z.array(z.enum([
    "screen_time",
    "accessibility",
    "media_projection",
    "vpn",
    "dns_filtering",
    "shield_configuration",
    "device_activity_monitor",
    "safari_extension",
  ])),
  
  // Health metrics
  batteryLevel: z.number().min(0).max(100).optional(),
  storageFreeMb: z.number().int().optional(),
  networkType: z.enum(["wifi", "cellular", "vpn", "offline"]),
  
  // Recent events summary (for offline sync)
  pendingEventCount: z.number().int().default(0),
  lastEventSyncAt: z.string().datetime().optional(),
  
  // Command acknowledgments
  commandConfirmations: z.array(z.object({
    commandId: z.string().uuid(),
    status: z.enum(["confirmed", "failed", "rejected"]),
    executedAt: z.string().datetime(),
    resultData: z.record(z.unknown()).optional(),
    failureReason: z.string().optional(),
  })).optional(),
});

export type DeviceSyncRequest = z.infer<typeof DeviceSyncRequestSchema>;

export const DeviceSyncResponseSchema = z.object({
  // Server timestamp
  serverTime: z.string().datetime(),
  
  // Policy status
  policyStatus: z.enum(["current", "update_available", "update_required"]),
  latestPolicyVersion: z.number().int(),
  latestPolicyHash: z.string().regex(/^[a-f0-9]{64}$/).optional(),
  policyUrl: z.string().url().optional(), // Signed URL if update needed
  
  // Pending commands
  commands: z.array(DeviceCommandSchema),
  
  // Sync interval recommendation
  nextSyncIntervalSeconds: z.number().int().default(300), // 5 minutes default
  
  // Server messages
  messages: z.array(z.object({
    type: z.enum(["info", "warning", "critical"]),
    code: z.string(),
    message: z.string(),
    actionRequired: z.boolean().default(false),
  })).optional(),
});

export type DeviceSyncResponse = z.infer<typeof DeviceSyncResponseSchema>;

// ============================================================================
// IDEMPOTENCY
// ============================================================================

/**
 * Idempotency Key Generation
 * 
 * Commands with the same idempotency key are considered duplicates.
 * Device should ignore duplicate commands within a window (e.g., 24 hours).
 * 
 * Format: sha256(deviceId + type + normalizedPayload)
 */
export function generateIdempotencyKey(
  deviceId: string,
  type: DeviceCommandType,
  payload: Record<string, unknown>
): string {
  // Import crypto in actual implementation
  const normalizedPayload = JSON.stringify(payload, Object.keys(payload).sort());
  const input = `${deviceId}:${type}:${normalizedPayload}`;
  
  // Return sha256 hash
  // In Node.js: crypto.createHash('sha256').update(input).digest('hex')
  return input; // Placeholder - actual implementation needs crypto
}

// ============================================================================
# AIGIS Admin-Device Protocol v0.1

**Purpose:** Idempotent, versioned command queue for remote device management.  
**Version:** 0.1.0  
**Transport:** FCM (Android), APNs (iOS), WebSocket (Desktop)  
**Sync Protocol:** HTTPS POST with bi-directional data exchange

---

## Core Principles

### 1. At-Least-Once Delivery
Commands are retried until confirmed or expired. Devices must handle duplicate commands gracefully.

### 2. Idempotency
Commands with the same `idempotencyKey` produce the same result. Safe to retry.

### 3. Versioned Policies
Policies are immutable versions. Device reports current version; server provides updates.

### 4. Graceful Degradation
If command fails, device reports failure with reason. Admin can retry or adjust.

---

## Command Structure

```typescript
interface DeviceCommand {
  // Identity
  commandId: string;           // UUID v4, unique per command
  correlationId: string;       // Groups related commands
  idempotencyKey: string;      // sha256(deviceId + type + payload)
  
  // Target
  deviceId: string;
  familyId: string;
  
  // Command
  type: CommandType;
  payload?: Record<string, unknown>;
  
  // Priority & TTL
  priority: "critical" | "high" | "normal" | "low";
  createdAt: string;           // ISO 8601
  expiresAt: string;           // Command TTL
  
  // Status (server-side)
  status: "pending" | "sent" | "delivered" | "confirmed" | "failed" | "expired" | "rejected";
  
  // Timestamps
  sentAt?: string;
  deliveredAt?: string;
  confirmedAt?: string;
  failedAt?: string;
  
  // Retry
  retryCount: number;
  maxRetries: number;
  nextRetryAt?: string;
  
  // Failure
  failureReason?: FailureReason;
  failureDetails?: string;
  
  // Confirmation data from device
  confirmationData?: Record<string, unknown>;
}
```

### Command Types

| Type | Purpose | Payload |
|------|---------|---------|
| `PUSH_POLICY` | Deploy new policy | `policyVersion`, `policyHash`, `policyUrl` |
| `ENTER_SAFE_MODE` | Lock down device | `mode`, `allowedApps`, `durationMinutes` |
| `EXIT_SAFE_MODE` | Restore normal operation | None |
| `FREEZE_DEVICE` | Immediate full lock | `reason`, `durationMinutes` |
| `UNFREEZE_DEVICE` | Release from freeze | None |
| `SHIELD_APP` | Block specific app | `packageName`, `durationMinutes` |
| `UNSHIELD_APP` | Unblock app | `packageName` |
| `BLOCK_APP` | Permanent app block | `packageName` |
| `SET_TIME_LIMIT` | Daily usage limit | `packageName`, `dailyMinutes`, `scheduleWindows` |
| `UPDATE_DNS_CONFIG` | Change DNS filtering | `provider`, `configurationId` |
| `NETWORK_CUT` | Disable internet | `reason` |
| `RESTORE_NETWORK` | Re-enable internet | None |
| `LOCK_DEVICE` | Screen lock | None |
| `REQUEST_SCREENSHOT` | Capture screen | `quality`, `region`, `reason` |
| `WIPE_DEVICE` | Factory reset | `reason` (requires confirmation) |
| `SYNC_STATUS` | Request immediate sync | None |
| `PING` | Health check | None |

---

## Sync Protocol

Devices sync with server every 5 minutes (or when triggered by push notification).

### Request (Device → Server)

```http
POST /api/v1/devices/sync
Authorization: Bearer {jwt}
Content-Type: application/json

{
  "deviceId": "550e8400-e29b-41d4-a716-446655440000",
  "familyId": "6ba7b810-9dad-11d1-80b4-00c04fd430c8",
  "authToken": "eyJhbGciOiJIUzI1NiIs...",
  "timestamp": "2026-02-16T22:00:00Z",
  "policyVersion": 3,
  "policyHash": "a1b2c3d4e5f6...",
  "status": "online",
  "enrollmentType": "consumer",
  "platform": "ios",
  "osVersion": "18.2",
  "appVersion": "1.0.0",
  "supportedFeatures": ["screen_time", "dns_filtering", "shield_configuration"],
  "batteryLevel": 67,
  "networkType": "wifi",
  "commandConfirmations": [
    {
      "commandId": "67890def-1234-5678-9abc-def012345678",
      "status": "confirmed",
      "executedAt": "2026-02-16T21:55:00Z"
    }
  ]
}
```

### Response (Server → Device)

```http
HTTP/1.1 200 OK
Content-Type: application/json

{
  "serverTime": "2026-02-16T22:00:01Z",
  "policyStatus": "update_available",
  "latestPolicyVersion": 4,
  "latestPolicyHash": "b2c3d4e5f6g7...",
  "policyUrl": "https://cdn.aigis.io/policies/550e8400/4.json?sig=...",
  "commands": [
    {
      "commandId": "78901ghi-2345-6789-abcd-ef0123456789",
      "correlationId": "78901ghi-2345-6789-abcd-ef0123456789",
      "deviceId": "550e8400-e29b-41d4-a716-446655440000",
      "familyId": "6ba7b810-9dad-11d1-80b4-00c04fd430c8",
      "type": "SHIELD_APP",
      "payload": {
        "packageName": "com.openai.chatgpt",
        "reason": "Time limit exceeded"
      },
      "priority": "high",
      "createdAt": "2026-02-16T21:30:00Z",
      "expiresAt": "2026-02-16T23:30:00Z",
      "idempotencyKey": "c3d4e5f6g7h8...",
      "status": "pending",
      "retryCount": 0,
      "maxRetries": 3
    }
  ],
  "nextSyncIntervalSeconds": 300
}
```

---

## Push Notification Delivery

For immediate command delivery (freeze, shield, etc.), server sends push notification.

### FCM (Android)

```json
{
  "message": {
    "token": "device_fcm_token",
    "data": {
      "type": "COMMAND_AVAILABLE",
      "priority": "critical",
      "commandCount": "1"
    },
    "android": {
      "priority": "high",
      "ttl": "86400s"
    }
  }
}
```

### APNs (iOS)

```json
{
  "aps": {
    "alert": null,
    "content-available": 1,
    "priority": 10
  },
  "type": "COMMAND_AVAILABLE",
  "priority": "critical"
}
```

**Silent push** — No user-visible notification, triggers background sync.

---

## Idempotency

### Key Generation

```typescript
function generateIdempotencyKey(
  deviceId: string,
  type: CommandType,
  payload: object
): string {
  const normalized = JSON.stringify(payload, Object.keys(payload).sort());
  const input = `${deviceId}:${type}:${normalized}`;
  return sha256(input);
}
```

### Duplicate Detection

Device maintains cache of recent `idempotencyKey` values (24-hour window). If received command matches cached key:
- Return previous confirmation (if available)
- Or execute again if no confirmation (idempotent operation)

### Idempotent Operations

| Type | Idempotent? | Notes |
|------|-------------|-------|
| `PUSH_POLICY` | Yes | Same version = no-op |
| `ENTER_SAFE_MODE` | Yes | Same mode = no-op |
| `EXIT_SAFE_MODE` | Yes | Not in safe mode = no-op |
| `SHIELD_APP` | Yes | Already shielded = no-op |
| `SET_TIME_LIMIT` | Yes | Same limits = no-op |
| `REQUEST_SCREENSHOT` | No | Always new operation |
| `WIPE_DEVICE` | Partial | Confirmation required each time |

---

## Retry Strategy

```typescript
interface RetryConfig {
  critical: { maxRetries: 10, backoff: [1s, 2s, 5s, 10s, 30s, 1m, 2m, 5m, 10m, 30m] };
  high: { maxRetries: 5, backoff: [1s, 2s, 5s, 10s, 30s] };
  normal: { maxRetries: 3, backoff: [5s, 30s, 2m] };
  low: { maxRetries: 1, backoff: [1m] };
}
```

**Jitter:** Add random 0-25% to each backoff to prevent thundering herd.

---

## Error Handling

### Device-Side Errors

| Error | Description | Action |
|-------|-------------|--------|
| `invalid_payload` | Payload schema mismatch | Reject, server alerts admin |
| `policy_version_mismatch` | Device has newer policy | Server checks, resolves conflict |
| `insufficient_permissions` | Command requires higher tier | Reject, suggest upgrade |
| `feature_not_supported` | Device doesn't support feature | Reject with capability info |

### Server-Side Errors

| Error | Description | Action |
|-------|-------------|--------|
| `device_offline` | Push failed, device unreachable | Queue for next sync |
| `delivery_timeout` | No confirmation within window | Retry with backoff |
| `network_error` | Transient network issue | Retry immediately |

---

## Policy Synchronization

### Policy Versioning

```
Policy Version: Integer, monotonically increasing per family
Policy Hash: sha256(policy JSON) - for integrity verification
Policy URL: Signed, time-limited URL to fetch policy
```

### Sync Flow

```
Device              Server
  |                   |
  |--- SyncRequest -->|  "I have version 3, hash abc123"
  |                   |
  |<-- SyncResponse --|  "Update available: version 4"
  |                   |
  |--- GET policy --->|  Fetch from signed URL
  |                   |
  |<-- Policy JSON ---|  Full policy document
  |                   |
  |--- Apply locally ->|  Validate, activate
  |                   |
  |--- SyncRequest -->|  "Now on version 4, hash def456"
```

### Conflict Resolution

If device reports higher version than server:
1. Server checks if version exists (maybe rolled back)
2. If valid: Server updates its state
3. If invalid: Server instructs device to rollback

---

## Implementation Notes

### Server (Node.js/Supabase)

```typescript
// Command queue table schema
interface CommandQueueRecord {
  id: string;
  device_id: string;
  family_id: string;
  type: string;
  payload: Json;
  priority: string;
  status: string;
  idempotency_key: string;
  created_at: string;
  expires_at: string;
  retry_count: number;
  max_retries: number;
  next_retry_at?: string;
}

// Indexes
// - (device_id, status) for pending commands lookup
// - (idempotency_key) for duplicate detection
// - (expires_at) for cleanup
```

### Device (iOS/Android)

```swift
// iOS: Command processor
class CommandProcessor {
    private var recentCommandKeys: Set<String> = []
    private let keyWindow: TimeInterval = 86400 // 24 hours
    
    func processCommand(_ command: DeviceCommand) -> CommandResult {
        // Check for duplicate
        if recentCommandKeys.contains(command.idempotencyKey) {
            return .duplicate(previousResult: getPreviousResult(command.idempotencyKey))
        }
        
        // Execute based on type
        switch command.type {
        case .pushPolicy:
            return handlePushPolicy(command.payload)
        case .enterSafeMode:
            return handleEnterSafeMode(command.payload)
        // ... etc
        }
    }
}
```

---

## Security Considerations

1. **Command Authentication:** All commands signed by server, verified by device
2. **Replay Protection:** `expiresAt` prevents old command replay
3. **Man-in-the-Middle:** TLS 1.3 required, certificate pinning on mobile
4. **Command Injection:** Strict payload validation against schemas
5. **Privilege Escalation:** Device verifies command is for its `familyId`

---

## Compliance

- **Audit Trail:** Every command logged with actor, timestamp, result
- **Parental Control:** Commands only from authorized guardians
- **Transparency:** Child can see device is managed (no hidden agents)
- **Data Minimization:** Commands don't contain raw content
