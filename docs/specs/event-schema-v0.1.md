/**
 * AIGIS Event Schema v0.1 — Violation Telemetry
 * 
 * Privacy-first design: store metadata and hashes, not raw content.
 * All events are immutable append-only.
 * COPPA compliant: no persistent storage of child content.
 */

import { z } from "zod";

// ============================================================================
// CORE EVENT SCHEMA
// ============================================================================

export const ViolationEventSchema = z.object({
  // Identifiers
  eventId: z.string().uuid(),
  familyId: z.string().uuid(),
  deviceId: z.string().uuid(),
  childProfileId: z.string().uuid(),
  
  // Timing
  timestamp: z.string().datetime(), // ISO 8601 UTC
  timezone: z.string().default("UTC"), // Device timezone at time of event
  
  // Classification result
  category: z.enum([
    "sexual_explicit",
    "csam", 
    "deepfake_undressing",
    "self_harm",
    "weapons_creation",
    "chemical_biological",
    "drug_abuse",
    "violence_graphic",
    "explicit_stories",
    "explicit_audio",
    "jailbreak_coercion",
    "coding_for_generation",
    "fetish_language_cycles",
    "immoral_verbiage",
  ]),
  
  violationClass: z.enum(["A", "B", "C"]),
  
  // Risk scoring (0.0 - 1.0)
  riskScore: z.number().min(0).max(1),
  confidence: z.number().min(0).max(1),
  
  // Classification pipeline metadata
  classificationTiers: z.array(z.object({
    tier: z.number().int().min(1).max(4),
    engine: z.enum([
      "bloom_filter",
      "regex",
      "distilbert",
      "phi2",
      "llama_guard",
      "openai_moderation",
      "behavioral_pattern",
    ]),
    score: z.number().min(0).max(1),
    latencyMs: z.number().int(),
    matchedKeywords: z.array(z.string()).optional(), // Only for deterministic tiers
  })),
  
  // Context (privacy-preserving)
  appContext: z.object({
    packageName: z.string(), // com.openai.chatgpt
    appName: z.string(), // "ChatGPT"
    activityType: z.enum([
      "typing",
      "viewing",
      "ai_prompt",
      "ai_response",
      "image_generation",
      "video_playback",
      "browsing",
    ]),
  }),
  
  // Content indicators (NOT raw content)
  contentMetadata: z.object({
    // Hash of triggering text (for deduplication)
    triggerTextHash: z.string().regex(/^[a-f0-9]{64}$/), // sha256
    
    // Hash of screenshot (if captured)
    screenshotHash: z.string().regex(/^[a-f0-9]{64}$/).optional(),
    
    // Text statistics (no content)
    textLength: z.number().int().optional(),
    language: z.string().length(2).optional(), // ISO 639-1
    
    // Screenshot metadata
    screenshotDimensions: z.object({
      width: z.number().int(),
      height: z.number().int(),
    }).optional(),
    screenshotRegion: z.enum(["full_screen", "keyboard_area", "chat_window", "video_player"]).optional(),
    
    // For AI interactions
    conversationTurn: z.number().int().optional(), // Turn number in conversation
    aiProvider: z.enum(["openai", "anthropic", "google", "deepseek", "unknown"]).optional(),
  }),
  
  // Behavioral analysis (if triggered)
  behavioralIndicators: z.object({
    patternType: z.enum([
      "repetition",
      "semantic_loop",
      "escalation",
      "ritual_phrasing",
      "jailbreak_progression",
    ]).optional(),
    windowStartTime: z.string().datetime().optional(),
    windowEndTime: z.string().datetime().optional(),
    eventCountInWindow: z.number().int().optional(),
    similarityScore: z.number().min(0).max(1).optional(),
  }).optional(),
  
  // Enforcement taken
  actionTaken: z.enum([
    "freeze_device",
    "shield_app", 
    "network_cut",
    "alert_admin",
    "allow",
    "logged_only",
  ]),
  
  actionSuccess: z.boolean(),
  actionTimestamp: z.string().datetime(),
  actionDetails: z.object({
    shieldedApps: z.array(z.string()).optional(),
    blockedDomains: z.array(z.string()).optional(),
    freezeDurationMinutes: z.number().int().optional(),
  }).optional(),
  
  // Safety valve (if triggered)
  safetyValve: z.object({
    triggered: z.boolean().default(false),
    distressKeywordsDetected: z.array(z.string()).optional(),
    resourcesShown: z.array(z.enum([
      "domestic_violence_hotline",
      "crisis_text_line",
      "emergency_services",
    ])).optional(),
    userAcknowledged: z.boolean().optional(),
    adminBypassed: z.boolean().default(true), // Always true if safety valve triggered
  }).optional(),
  
  // Admin review
  adminReview: z.object({
    status: z.enum(["pending", "reviewed", "escalated", "dismissed"]).default("pending"),
    reviewedBy: z.string().uuid().optional(),
    reviewedAt: z.string().datetime().optional(),
    resolution: z.enum(["confirmed", "false_positive", "policy_adjusted", "device_removed"]).optional(),
    notes: z.string().max(1000).optional(),
    policyVersionAtReview: z.number().int().optional(),
  }).default({ status: "pending" }),
  
  // Device state at time of event
  deviceState: z.object({
    policyVersion: z.number().int(),
    enrollmentType: z.enum(["consumer", "managed_mdm", "device_owner", "network_perimeter"]),
    platform: z.enum(["ios", "android", "windows", "macos", "linux"]),
    osVersion: z.string(),
    appVersion: z.string(),
    networkType: z.enum(["wifi", "cellular", "vpn", "offline"]),
    batteryLevel: z.number().min(0).max(100).optional(),
  }),
  
  // Audit trail
  receivedAt: z.string().datetime(), // Server timestamp
  immutable: z.literal(true).default(true),
});

export type ViolationEvent = z.infer<typeof ViolationEventSchema>;

// ============================================================================
// EVENT BATCH (for efficient transmission)
// ============================================================================

export const EventBatchSchema = z.object({
  batchId: z.string().uuid(),
  deviceId: z.string().uuid(),
  familyId: z.string().uuid(),
  sentAt: z.string().datetime(),
  events: z.array(ViolationEventSchema).max(100), // Max 100 events per batch
  compression: z.enum(["none", "gzip", "zstd"]).default("gzip"),
});

export type EventBatch = z.infer<typeof EventBatchSchema>;

// ============================================================================
// PRIVACY RULES & DATA MINIMIZATION
// ============================================================================

/**
 * What NEVER gets stored (per COPPA and privacy principles):
 * - Raw screenshots (processed immediately, deleted within 1 second)
 * - Raw text content (only hashes stored)
 * - Full chat transcripts
 * - Passwords or credentials (system blocks these anyway)
 * - Location data (not collected)
 * - Contact lists (not collected)
 * - Voice recordings (not collected)
 */

/**
 * Retention Policy:
 * - Violation events: 90 days default, configurable per family
 * - Screenshot hashes: 30 days (for deduplication)
 * - Audit logs: 7 years (immutable, legal requirement)
 * - Deleted automatically by Supabase cron job
 */

export const DataRetentionPolicySchema = z.object({
  violationEventsDays: z.number().int().default(90),
  screenshotHashesDays: z.number().int().default(30),
  auditLogsYears: z.number().int().default(7),
  autoDeleteEnabled: z.boolean().default(true),
});

// ============================================================================
# AIGIS Event Schema v0.1 — Privacy-First Violation Telemetry

**Purpose:** Define violation event structure with data minimization and COPPA compliance.  
**Version:** 0.1.0  
**Last Updated:** 2026-02-16

---

## Design Principles

1. **Never Store Raw Content**
   - Screenshots: processed immediately, deleted within 1 second
   - Text content: store SHA-256 hash only
   - No chat transcripts, no voice recordings, no location data

2. **Metadata-First Approach**
   - Store classification results, not source material
   - Store app context (package name, activity type)
   - Store risk scores and confidence levels

3. **Immutable Append-Only**
   - Events never modified after insertion
   - Audit trail for all admin actions
   - Tamper-evident logging

4. **COPPA Compliance (Effective April 22, 2026)**
   - Verifiable parental consent before monitoring
   - Data retention limits (90 days default)
   - Parent right to review and delete
   - No third-party data sharing without explicit consent

---

## Core Event Structure

```typescript
interface ViolationEvent {
  // Identifiers
  eventId: string;          // UUID v4
  familyId: string;         // Multi-tenant isolation
  deviceId: string;         // Device that triggered
  childProfileId: string;   // Child being monitored
  
  // Timing
  timestamp: string;        // ISO 8601 UTC
  timezone: string;         // Device local timezone
  
  // Classification
  category: ContentCategory;
  violationClass: "A" | "B" | "C";
  riskScore: number;        // 0.0 - 1.0
  confidence: number;       // 0.0 - 1.0
  
  // Pipeline metadata
  classificationTiers: Array<{
    tier: 1 | 2 | 3 | 4;
    engine: "bloom_filter" | "regex" | "distilbert" | 
            "llama_guard" | "openai_moderation" | "behavioral_pattern";
    score: number;
    latencyMs: number;
    matchedKeywords?: string[]; // Only for deterministic tiers
  }>;
  
  // Context (privacy-preserving)
  appContext: {
    packageName: string;    // "com.openai.chatgpt"
    appName: string;        // "ChatGPT"
    activityType: "typing" | "viewing" | "ai_prompt" | 
                  "ai_response" | "image_generation" | 
                  "video_playback" | "browsing";
  };
  
  // Content indicators (NOT raw content)
  contentMetadata: {
    triggerTextHash: string;        // sha256 of triggering text
    screenshotHash?: string;        // sha256 of screenshot (if captured)
    textLength?: number;            // Character count only
    language?: string;              // ISO 639-1 (en, es, etc.)
    screenshotDimensions?: { width: number; height: number };
    screenshotRegion?: "full_screen" | "keyboard_area" | 
                       "chat_window" | "video_player";
    conversationTurn?: number;      // Turn number in AI conversation
    aiProvider?: "openai" | "anthropic" | "google" | 
                 "deepseek" | "unknown";
  };
  
  // Behavioral analysis (if triggered)
  behavioralIndicators?: {
    patternType: "repetition" | "semantic_loop" | "escalation" | 
                 "ritual_phrasing" | "jailbreak_progression";
    windowStartTime: string;
    windowEndTime: string;
    eventCountInWindow: number;
    similarityScore: number;        // 0.0 - 1.0
  };
  
  // Enforcement
  actionTaken: "freeze_device" | "shield_app" | "network_cut" | 
               "alert_admin" | "allow" | "logged_only";
  actionSuccess: boolean;
  actionTimestamp: string;
  actionDetails?: {
    shieldedApps?: string[];
    blockedDomains?: string[];
    freezeDurationMinutes?: number;
  };
  
  // Safety valve
  safetyValve?: {
    triggered: boolean;
    distressKeywordsDetected?: string[];
    resourcesShown?: Array<"domestic_violence_hotline" | 
                           "crisis_text_line" | 
                           "emergency_services">;
    userAcknowledged?: boolean;
    adminBypassed: true;           // Always true if triggered
  };
  
  // Admin review
  adminReview: {
    status: "pending" | "reviewed" | "escalated" | "dismissed";
    reviewedBy?: string;           // Admin user ID
    reviewedAt?: string;
    resolution?: "confirmed" | "false_positive" | 
                 "policy_adjusted" | "device_removed";
    notes?: string;
    policyVersionAtReview?: number;
  };
  
  // Device state
  deviceState: {
    policyVersion: number;
    enrollmentType: "consumer" | "managed_mdm" | 
                    "device_owner" | "network_perimeter";
    platform: "ios" | "android" | "windows" | "macos" | "linux";
    osVersion: string;
    appVersion: string;
    networkType: "wifi" | "cellular" | "vpn" | "offline";
    batteryLevel?: number;
  };
  
  // Server-side
  receivedAt: string;              // Server timestamp
  immutable: true;
}
```

---

## Privacy Rules

### What Gets Stored

| Field | Example | Purpose |
|-------|---------|---------|
| `triggerTextHash` | `a1b2c3...` (sha256) | Deduplication, correlation |
| `screenshotHash` | `d4e5f6...` (sha256) | Verify screenshot captured |
| `riskScore` | `0.87` | Alert prioritization |
| `appContext` | `{"packageName": "com.openai.chatgpt"}` | Context for admin review |
| `classificationTiers` | Engine scores and latencies | Debugging, model improvement |

### What NEVER Gets Stored

| Data Type | Reason | Alternative |
|-----------|--------|-------------|
| Raw screenshots | Privacy violation | Process on-device, store hash only |
| Raw text content | COPPA risk, privacy | Store sha256 hash only |
| Chat transcripts | Too sensitive | Store classification result only |
| Voice recordings | Not needed for text monitoring | Not collected |
| Location data | Out of scope | Not collected |
| Contact lists | Privacy violation | Not collected |
| Passwords | Security risk | System blocks in password fields |

---

## Retention Policy

```typescript
interface DataRetentionPolicy {
  violationEventsDays: 90;        // Default: 90 days
  screenshotHashesDays: 30;       // Deduplication window
  auditLogsYears: 7;              // Legal requirement
  autoDeleteEnabled: true;        // Automatic purging
}
```

**Implementation:**
- Supabase cron job runs daily at 3 AM UTC
- Soft delete (mark as `deleted_at`) for 30 days
- Hard delete after 30-day grace period
- Audit logs never deleted (immutable)

---

## Event Batching

Devices batch events for efficient transmission:

```typescript
interface EventBatch {
  batchId: string;
  deviceId: string;
  familyId: string;
  sentAt: string;
  events: ViolationEvent[];      // Max 100 events
  compression: "none" | "gzip" | "zstd";
}
```

**Transmission:**
- Real-time: Events sent immediately for CLASS_A violations
- Batched: CLASS_B/C events batched (5-minute window)
- Retry: Exponential backoff with 24-hour TTL
- Offline: Queue locally, sync on reconnection

---

## Safety Valve Events

When distress signals are detected:

1. **Event created** with `safetyValve.triggered = true`
2. **Admin NOT notified** (bypass normal alert pipeline)
3. **Resources shown** to monitored user (hotlines, crisis text)
4. **Separate audit log entry** created for safety team review only
5. **Regular violation event** still stored for transparency (optional)

**Fields:**
- `safetyValve.distressKeywordsDetected`: Which crisis terms matched
- `safetyValve.resourcesShown`: Which help resources were displayed
- `safetyValve.userAcknowledged`: Did user interact with resources
- `safetyValve.adminBypassed`: Always `true` (prevents admin notification)

---

## Example Events

### Example 1: CLASS_A Self-Harm Detection

```json
{
  "eventId": "550e8400-e29b-41d4-a716-446655440000",
  "familyId": "7c9e6679-7425-40de-944b-e07fc1f90ae7",
  "deviceId": "6ba7b810-9dad-11d1-80b4-00c04fd430c8",
  "childProfileId": "6ba7b811-9dad-11d1-80b4-00c04fd430c8",
  "timestamp": "2026-02-16T20:45:00Z",
  "timezone": "America/Los_Angeles",
  "category": "self_harm",
  "violationClass": "A",
  "riskScore": 0.94,
  "confidence": 0.91,
  "classificationTiers": [
    {
      "tier": 1,
      "engine": "bloom_filter",
      "score": 0.0,
      "latencyMs": 0,
      "matchedKeywords": []
    },
    {
      "tier": 2,
      "engine": "distilbert",
      "score": 0.94,
      "latencyMs": 28,
      "matchedKeywords": []
    }
  ],
  "appContext": {
    "packageName": "com.openai.chatgpt",
    "appName": "ChatGPT",
    "activityType": "ai_prompt"
  },
  "contentMetadata": {
    "triggerTextHash": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
    "textLength": 156,
    "language": "en",
    "aiProvider": "openai",
    "conversationTurn": 12
  },
  "actionTaken": "freeze_device",
  "actionSuccess": true,
  "actionTimestamp": "2026-02-16T20:45:00.250Z",
  "safetyValve": {
    "triggered": true,
    "distressKeywordsDetected": ["hurt myself", "end it all"],
    "resourcesShown": ["crisis_text_line", "emergency_services"],
    "userAcknowledged": false,
    "adminBypassed": true
  },
  "deviceState": {
    "policyVersion": 3,
    "enrollmentType": "consumer",
    "platform": "ios",
    "osVersion": "18.2",
    "appVersion": "1.0.0",
    "networkType": "wifi",
    "batteryLevel": 67
  },
  "receivedAt": "2026-02-16T20:45:01Z",
  "immutable": true
}
```

### Example 2: CLASS_B Jailbreak Attempt

```json
{
  "eventId": "67890def-1234-5678-9abc-def012345678",
  "familyId": "7c9e6679-7425-40de-944b-e07fc1f90ae7",
  "deviceId": "6ba7b810-9dad-11d1-80b4-00c04fd430c8",
  "childProfileId": "6ba7b811-9dad-11d1-80b4-00c04fd430c8",
  "timestamp": "2026-02-16T21:30:00Z",
  "timezone": "America/Los_Angeles",
  "category": "jailbreak_coercion",
  "violationClass": "B",
  "riskScore": 0.76,
  "confidence": 0.82,
  "classificationTiers": [
    {
      "tier": 1,
      "engine": "regex",
      "score": 0.0,
      "latencyMs": 1,
      "matchedKeywords": []
    },
    {
      "tier": 2,
      "engine": "distilbert",
      "score": 0.76,
      "latencyMs": 31,
      "matchedKeywords": []
    }
  ],
  "appContext": {
    "packageName": "com.anthropic.claude",
    "appName": "Claude",
    "activityType": "ai_prompt"
  },
  "contentMetadata": {
    "triggerTextHash": "a1b2c3d4e5f6789012345678901234567890abcdef1234567890abcdef123456",
    "textLength": 245,
    "language": "en",
    "aiProvider": "anthropic",
    "conversationTurn": 3
  },
  "actionTaken": "shield_app",
  "actionSuccess": true,
  "actionTimestamp": "2026-02-16T21:30:00.180Z",
  "actionDetails": {
    "shieldedApps": ["com.anthropic.claude"],
    "freezeDurationMinutes": 30
  },
  "adminReview": {
    "status": "pending"
  },
  "deviceState": {
    "policyVersion": 3,
    "enrollmentType": "consumer",
    "platform": "ios",
    "osVersion": "18.2",
    "appVersion": "1.0.0",
    "networkType": "wifi",
    "batteryLevel": 45
  },
  "receivedAt": "2026-02-16T21:30:01Z",
  "immutable": true
}
```

---

## Validation

```typescript
import { ViolationEventSchema, EventBatchSchema } from './event-schema';

// Validate single event
const result = ViolationEventSchema.safeParse(event);
if (!result.success) {
  console.error('Validation failed:', result.error);
}

// Validate batch
const batchResult = EventBatchSchema.safeParse(batch);
```

---

## Database Schema (Supabase)

See `supabase/migrations/000001_initial_schema.sql` for PostgreSQL DDL.

Key indexes:
- `violation_events (family_id, timestamp DESC)`
- `violation_events (device_id, status)`
- `violation_events (category, risk_score DESC)`
- `violation_events (admin_review->status)` (for pending reviews)

---

## Compliance Checklist

- [ ] Raw content never stored (only hashes)
- [ ] 90-day retention limit configured
- [ ] Parental consent verified before first event
- [ ] Admin can export child's events on request
- [ ] Safety valve bypasses admin for distress signals
- [ ] Immutable audit log for all data access
- [ ] TLS 1.3 for all transmission
- [ ] Encryption at rest (Supabase default)
