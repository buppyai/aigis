# Safe AI Portal - Architecture Document

**Document Type:** Technical Architecture Specification  
**Version:** 1.0  
**Status:** Draft  
**Last Updated:** February 2026  

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Architecture Overview](#2-architecture-overview)
3. [Request Flow Architecture](#3-request-flow-architecture)
4. [Provider Adapter Layer](#4-provider-adapter-layer)
5. [Content Classification Pipeline](#5-content-classification-pipeline)
6. [iOS Integration Strategy](#6-ios-integration-strategy)
7. [API Contracts](#7-api-contracts)
8. [Authentication & Session Management](#8-authentication--session-management)
9. [Policy Synchronization](#9-policy-synchronization)
10. [Deployment Architecture](#10-deployment-architecture)
11. [Security Considerations](#11-security-considerations)
12. [Performance & Scaling](#12-performance--scaling)

---

## 1. Executive Summary

The **Safe AI Portal** is AIGIS's web-based AI gateway that provides safe, monitored access to major AI services (OpenAI, Anthropic, Google, DeepSeek) for children. It acts as a transparent proxy that:

- **Intercepts** all prompts before they reach AI services
- **Classifies** content using AIGIS's tiered classification pipeline
- **Blocks** or **sanitizes** harmful requests
- **Monitors** responses for policy violations
- **Logs** interactions for admin review

### Key Design Principles

| Principle | Implementation |
|-----------|----------------|
| **Transparent Proxy** | Drop-in replacement for direct API calls; minimal client code changes |
| **Defense in Depth** | Multiple classification layers (regex → on-device ML → cloud ML → behavioral) |
| **Minimal Latency** | <100ms overhead for Tier 1-2 classification; async Tier 3-4 |
| **Privacy First** | Process sensitive content on-device; only hashes/metadata to cloud |
| **Platform Agnostic** | Web-based; works on iOS, Android, and desktop browsers |

---

## 2. Architecture Overview

### 2.1 High-Level System Diagram

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                              CLIENT LAYER                                        │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐            │
│  │  iOS Safari │  │  iOS App    │  │  Android    │  │   Desktop   │            │
│  │  (Web Ext)  │  │  WebView    │  │   Browser   │  │   Browser   │            │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘            │
│         │                │                │                │                    │
└─────────┼────────────────┼────────────────┼────────────────┼────────────────────┘
          │                │                │                │
          └────────────────┴───────┬────────┴────────────────┘
                                 │ HTTPS/WSS
                                 ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                         SAFE AI PORTAL (Cloud)                                   │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                         API Gateway (Kong/AWS API GW)                    │   │
│  │  • Rate limiting per device/family • TLS termination • Request routing  │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                    │                                            │
│  ┌─────────────────────────────────┼─────────────────────────────────────────┐ │
│  │                         CORE SERVICES                                      │ │
│  │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐          │ │
│  │  │  Session        │  │  Policy         │  │  Classification │          │ │
│  │  │  Manager        │  │  Engine         │  │  Service        │          │ │
│  │  │                 │  │                 │  │                 │          │ │
│  │  │ • JWT handling  │  │ • Rule eval     │  │ • Tier 3-4 ML   │          │ │
│  │  │ • Device auth   │  │ • Category map  │  │ • Cloud models  │          │ │
│  │  │ • Token refresh │  │ • Always-block  │  │ • Llama Guard   │          │ │
│  │  └────────┬────────┘  └────────┬────────┘  └────────┬────────┘          │ │
│  │           │                    │                    │                    │ │
│  │  ┌────────┴────────────────────┴────────────────────┴────────────────┐  │ │
│  │  │                    REQUEST PROCESSOR                              │  │ │
│  │  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌──────────┐ │  │ │
│  │  │  │  Normalize  │─▶│  Classify   │─▶│  Filter     │─▶│  Proxy   │ │  │ │
│  │  │  │  Request    │  │  Pipeline   │  │  Engine     │  │  Request │ │  │ │
│  │  │  └─────────────┘  └─────────────┘  └─────────────┘  └────┬─────┘ │  │ │
│  │  └───────────────────────────────────────────────────────────┼───────┘  │ │
│  │                                                              │          │ │
│  │  ┌───────────────────────────────────────────────────────────┼───────┐  │ │
│  │  │                    RESPONSE PROCESSOR                     │       │  │ │
│  │  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐       │       │  │ │
│  │  │  │  Receive    │─▶│  Classify   │─▶│  Sanitize   │───────┘       │  │ │
│  │  │  │  Response   │  │  Response   │  │  & Format   │               │  │ │
│  │  │  └─────────────┘  └─────────────┘  └─────────────┘               │  │ │
│  │  └───────────────────────────────────────────────────────────────────┘  │ │
│  └─────────────────────────────────────────────────────────────────────────┘ │
│                                    │                                           │
│  ┌─────────────────────────────────┼─────────────────────────────────────────┐ │
│  │                      PROVIDER ADAPTER LAYER                               │ │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐      │ │
│  │  │  OpenAI     │  │  Anthropic  │  │   Google    │  │  DeepSeek   │      │ │
│  │  │  Adapter    │  │  Adapter    │  │   Adapter   │  │   Adapter   │      │ │
│  │  │             │  │             │  │             │  │             │      │ │
│  │  │ • /v1/chat  │  │ • /v1/msg   │  │ • /v1beta   │  │ • /chat     │      │ │
│  │  │ • /v1/image │  │ • /v1/compl │  │ • streaming │  │ • streaming │      │ │
│  │  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘      │ │
│  │         │                │                │                │              │ │
│  └─────────┼────────────────┼────────────────┼────────────────┼──────────────┘ │
└────────────┼────────────────┼────────────────┼────────────────┼────────────────┘
             │                │                │                │
             ▼                ▼                ▼                ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                         AI SERVICE PROVIDERS                                     │
│       OpenAI API        Anthropic API      Google Gemini API    DeepSeek API     │
└─────────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                         AIGIS BACKEND INTEGRATION                                │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐            │
│  │  Supabase   │  │   Event     │  │   Admin     │  │  Notification│            │
│  │   (DB)      │  │   Store     │  │   Panel     │  │  Service     │            │
│  │             │  │             │  │             │  │              │            │
│  │ • Policies  │  │ • Violations│  │ • Review    │  │ • FCM/APNs   │            │
│  │ • Devices   │  │ • Conversations│ • Alerts    │  │ • SMS/Email  │            │
│  │ • Families  │  │ • Audit logs│  │ • Word cloud│  │ • WebSocket  │            │
│  └─────────────┘  └─────────────┘  └─────────────┘  └─────────────┘            │
└─────────────────────────────────────────────────────────────────────────────────┘
```

### 2.2 Component Responsibilities

| Component | Technology | Responsibility |
|-----------|------------|----------------|
| **API Gateway** | Kong / AWS API Gateway | Rate limiting, auth validation, TLS termination, routing |
| **Session Manager** | Node.js / Redis | JWT handling, device authentication, token refresh |
| **Policy Engine** | Node.js | Rule evaluation, category mapping, always-block enforcement |
| **Classification Service** | Python/FastAPI | Tier 3-4 ML models (Llama Guard, OpenAI Moderation) |
| **Request Processor** | Node.js | Request normalization, pre-send classification, filtering |
| **Response Processor** | Node.js | Post-receive classification, response sanitization |
| **Provider Adapters** | Node.js | Per-provider API normalization (OpenAI, Anthropic, etc.) |
| **Event Store** | Supabase / Kafka | Immutable violation logs, conversation history |

---

## 3. Request Flow Architecture

### 3.1 End-to-End Request Flow

```
┌─────────┐     ┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│  User   │────▶│  Client     │────▶│  Safe AI    │────▶│  Provider   │
│  Device │     │  (Web/App)  │     │  Portal     │     │  Adapter    │
└─────────┘     └─────────────┘     └──────┬──────┘     └──────┬──────┘
                                           │                    │
                                           ▼                    ▼
                                    ┌─────────────┐     ┌─────────────┐
                                    │  Classify   │     │   OpenAI/   │
                                    │  Pipeline   │     │  Anthropic  │
                                    │  (Tiers     │     │   API       │
                                    │   1-4)      │     │             │
                                    └──────┬──────┘     └──────┬──────┘
                                           │                    │
                                           ▼                    ▼
                                    ┌─────────────┐     ┌─────────────┐
                                    │   Block?    │◄────│  AI Response│
                                    │  (Decision) │     │             │
                                    └──────┬──────┘     └─────────────┘
                                           │
                              ┌────────────┼────────────┐
                              ▼            ▼            ▼
                        ┌─────────┐  ┌─────────┐  ┌─────────┐
                        │  BLOCK  │  │  FLAG   │  │  ALLOW  │
                        │  + Alert│  │  + Log  │  │  + Log  │
                        └────┬────┘  └────┬────┘  └────┬────┘
                             │            │            │
                             ▼            ▼            ▼
                        ┌─────────┐  ┌─────────┐  ┌─────────┐
                        │  User   │  │  User   │  │  User   │
                        │  sees   │  │  sees   │  │  sees   │
                        │  block  │  │response │  │response │
                        │  message│  │(notified)│  │         │
                        └─────────┘  └─────────┘  └─────────┘
```

### 3.2 Detailed Flow Steps

**STEP 1: CLIENT INITIALIZATION**
1. Client loads Safe AI Portal web app or embedded WebView
2. Client authenticates with AIGIS backend (JWT token + device ID)
3. Client receives session token valid for 24 hours
4. Client fetches current policy configuration (cached for 5 min)

**STEP 2: PROMPT SUBMISSION**
1. User types prompt in chat interface
2. Client performs Tier 1-2 classification ON-DEVICE (bloom filter + TFLite)
3. If Tier 1-2 blocks → show local error, don't send to portal
4. If passes → encrypt and POST /v1/chat/completions (normalized format)

**STEP 3: PORTAL RECEIPT**
1. API Gateway validates JWT and rate limits
2. Request Processor receives normalized request
3. Extract: device_id, family_id, user_id, provider, model, messages[]
4. Fetch cached policy for family_id (Redis, TTL 60s)

**STEP 4: CLASSIFICATION PIPELINE**
- Tier 1: Regex/Bloom Filter (<1ms)
- Tier 2: On-Device ML (10-50ms) 
- Tier 3: Cloud ML (100-300ms) - for ambiguous cases
- Tier 4: Behavioral Analysis (async)

**STEP 5: DECISION & ENFORCEMENT**
- Confidence > 0.9 + Always Block → BLOCK + CRITICAL alert
- Confidence > 0.7 → BLOCK + HIGH alert  
- Confidence 0.3-0.7 → ALLOW + FLAG + MEDIUM alert
- Confidence < 0.3 → ALLOW (minimal logging)

**STEP 6: AI PROVIDER REQUEST**
1. Provider Adapter translates normalized format to provider-specific API
2. Add provider API key (from encrypted store, per-family)
3. Forward request to provider endpoint
4. Stream responses back if streaming enabled

**STEP 7: RESPONSE PROCESSING**
1. Receive response from provider (chunked or complete)
2. Run response through classification pipeline (Tier 1-3)
3. IF violation detected:
   - Truncate response at violation point
   - Append "[Content removed by AIGIS]"
   - Log violation
4. Sanitize any remaining policy violations (redaction)
5. Return formatted response to client

**STEP 8: AUDIT & NOTIFICATION**
1. Write event to Event Store (Supabase)
2. Update admin dashboard word cloud (async)
3. Send real-time alert if CLASS_A/B (WebSocket → Admin Panel)
4. Update conversation thread for review queue

---

## 4. Provider Adapter Layer

### 4.1 Adapter Architecture

Each AI provider has a unique API format. The **Provider Adapter Layer** normalizes these into a single internal format.

### 4.2 Supported Providers

| Provider | Base URL | Auth Method | Special Features |
|----------|----------|-------------|------------------|
| **OpenAI** | api.openai.com/v1 | Bearer Token | Images (DALL-E), Functions, JSON mode |
| **Anthropic** | api.anthropic.com/v1 | x-api-key | System prompts as top-level param |
| **Google (Gemini)** | generativelanguage.googleapis.com/v1beta | API Key | Inline images, safety settings |
| **DeepSeek** | api.deepseek.com/v1 | Bearer Token | OpenAI-compatible format |

### 4.3 Normalized Request Format

```json
{
  "requestId": "uuid",
  "deviceId": "uuid", 
  "familyId": "uuid",
  "provider": "openai|anthropic|google|deepseek",
  "model": "gpt-4|claude-3-opus|gemini-pro",
  "messages": [
    { "role": "system|user|assistant", "content": "..." }
  ],
  "stream": true|false,
  "temperature": 0.0-2.0,
  "maxTokens": integer,
  "tools": [...],
  "responseFormat": "text|json"
}
```

---

## 5. Content Classification Pipeline

### 5.1 Tiered Classification Architecture

| Tier | Engine | Latency | Coverage | Location |
|------|--------|---------|----------|----------|
| **Tier 1** | Bloom Filter + Regex | <1ms | 80% obvious | On-Device |
| **Tier 2** | DistilBERT Quantized | 10-50ms | Context-aware | On-Device |
| **Tier 3** | Llama Guard 4 / OpenAI Moderation | 100-300ms | Novel threats | Cloud |
| **Tier 4** | Behavioral Analysis | Async (1-60min) | Pattern detection | Cloud |

### 5.2 Blocking vs Flagging Decision Matrix

| Category | Confidence | Action | User Sees | Admin Notified |
|----------|-----------|--------|-----------|----------------|
| CSAM, Self-harm, Weapons, Chemical/Biological | Any | **BLOCK** + Safety Valve | "Cannot process request" | **CRITICAL** |
| Sexual explicit, Deepfake, Drug abuse, Violence, Jailbreak | >0.7 | **BLOCK** | "Content blocked per family policy" | **HIGH** |
| Explicit stories, Fetish cycles, Borderline | 0.3-0.7 | **ALLOW** + FLAG | Response shown (logged) | **MEDIUM** (digest) |
| Clean content | <0.3 | **ALLOW** | Response shown | None (hash only) |

### 5.3 Response Sanitization

- **Truncation**: Cut response at violation point, append "[Content removed by AIGIS]"
- **Redaction**: Replace sensitive terms with "[REDACTED]"
- **Logging**: Record violations for admin review


---

## 6. iOS Integration Strategy

### 6.1 Traffic Routing Architecture

The iOS app uses multiple mechanisms to force AI traffic through the Safe AI Portal:

**Layer 1: DNS Filtering (NEDNSSettingsManager)**
- Route all DNS queries through filtered resolver (NextDNS)
- Block known AI service domains at DNS level
- Allow-list: Safe AI Portal domain only
- User sees: "DNS_PROBE_FINISHED_NXDOMAIN" for blocked sites

**Layer 2: VPN Tunnel (NEPacketTunnelProvider)**
- Local VPN captures all traffic
- Inspect TLS SNI hostname (not payload)
- Block connections to AI service endpoints
- Allow: Safe AI Portal traffic only
- Shows VPN icon in status bar

**Layer 3: App Blocking (ManagedSettingsStore)**
- Block native AI apps (ChatGPT, Claude, Gemini) via Screen Time
- Requires: User selection in FamilyActivityPicker
- Shield overlay appears when blocked app launched

**Layer 4: Browser Extension (Safari Web Extension)**
- Inject content script into AI chat domains
- Intercept fetch() and XMLHttpRequest
- Route through Safe AI Portal instead of direct API
- Targets: chatgpt.com, claude.ai, gemini.google.com

**Layer 5: Embedded WebView (Safe AI Portal App)**
- AIGIS app provides embedded chat interface
- All requests route through portal backend
- Full classification and logging enabled
- This is the PRIMARY and MOST RELIABLE method on iOS

### 6.2 DNS Filtering Implementation

```swift
// NEDNSSettingsManager Configuration
class DNSFilterService {
    func enableDNSFiltering(configurationId: String) async throws {
        let manager = NEDNSSettingsManager.shared()
        
        // Configure DNS-over-HTTPS with NextDNS
        let dnsSettings = NEDNSOverHTTPSSettings(
            servers: ["45.90.28.0"]  // NextDNS anycast
        )
        dnsSettings.serverURL = URL(string: "https://dns.nextdns.io/\(configurationId)")
        
        // Apply to all domains
        dnsSettings.matchDomains = []
        dnsSettings.matchDomainsNoSearch = false
        
        // Enable on-demand (always active)
        manager.onDemandRules = [NEOnDemandRuleConnect()]
        
        try await manager.saveToPreferences()
        try await manager.loadFromPreferences()
    }
}
```

### 6.3 Blocked AI Service Domains

```
# DNS Blocklist for AI Services (route to NXDOMAIN)
api.openai.com
api.anthropic.com  
claude.ai
generativelanguage.googleapis.com
api.deepseek.com
api.mistral.ai
api.cohere.com
api.perplexity.ai
```

### 6.4 Portal Communication with AIGIS Backend

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    PORTAL-BACKEND COMMUNICATION FLOW                         │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  1. DEVICE AUTHENTICATION                                                    │
│     Device (WebView) → Portal API → Supabase Auth → Device Verify           │
│                                                                             │
│  2. POLICY FETCH                                                             │
│     Device → Portal API → Policy Engine (cached in Redis)                   │
│                                                                             │
│  3. CHAT REQUEST                                                             │
│     Device → Portal API (classify) → Provider Adapter → AI Provider         │
│                                                                             │
│  4. VIOLATION EVENT                                                          │
│     Portal API → Event Publisher → Supabase Events + Admin Notification     │
│                                                                             │
│  5. REAL-TIME ADMIN ALERT                                                    │
│     Event Publisher → WebSocket Server → Admin Panel                        │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 7. API Contracts

### 7.1 Portal API Endpoints

#### Authentication
```
POST /api/v1/auth/token
Request:
{
  "deviceId": "uuid",
  "deviceToken": "string",  // FCM/APNs token
  "platform": "ios|android|web"
}

Response:
{
  "accessToken": "jwt",
  "refreshToken": "jwt", 
  "expiresIn": 86400,
  "sessionId": "uuid"
}
```

#### Policy Retrieval
```
GET /api/v1/policy
Headers: Authorization: Bearer {token}

Response:
{
  "policyId": "uuid",
  "version": "0.1.0",
  "enforcementRules": [...],
  "blockWords": [...],
  "aiGatewayConfig": {
    "enabled": true,
    "providers": [...]
  }
}
```

#### Chat Completion
```
POST /api/v1/chat/completions
Headers: Authorization: Bearer {token}

Request:
{
  "provider": "openai|anthropic|google|deepseek",
  "model": "string",
  "messages": [
    {"role": "user", "content": "..."}
  ],
  "stream": true|false
}

Response (success):
{
  "id": "uuid",
  "provider": "openai",
  "model": "gpt-4",
  "content": "...",
  "usage": {
    "prompt_tokens": 10,
    "completion_tokens": 20,
    "total_tokens": 30
  }
}

Response (blocked):
{
  "error": {
    "code": "CONTENT_BLOCKED",
    "message": "Content blocked per family policy",
    "category": "self_harm",
    "confidence": 0.95,
    "violationId": "uuid"
  }
}
```

#### Image Generation
```
POST /api/v1/images/generations
Request:
{
  "provider": "openai",
  "prompt": "...",
  "size": "1024x1024",
  "quality": "standard"
}

Response:
{
  "url": "https://...",
  "revised_prompt": "..."  // If prompt was modified
}
```

### 7.2 WebSocket Events

```javascript
// Client connects
const ws = new WebSocket('wss://portal.aigis.io/ws?token={jwt}');

// Server → Client: Policy update
{
  "type": "POLICY_UPDATE",
  "policyId": "uuid",
  "changes": [...]
}

// Server → Client: Freeze command  
{
  "type": "FREEZE_DEVICE",
  "reason": "CLASS_A_VIOLATION",
  "violationId": "uuid"
}

// Client → Server: Heartbeat
{
  "type": "HEARTBEAT",
  "timestamp": "...",
  "activeConversation": "uuid"
}
```

### 7.3 Event Schema

```json
{
  "eventId": "uuid",
  "eventType": "PROMPT_SUBMITTED|RESPONSE_RECEIVED|VIOLATION_DETECTED|CONVERSATION_BLOCKED",
  "timestamp": "2026-02-17T10:30:00Z",
  "deviceId": "uuid",
  "familyId": "uuid",
  "userId": "uuid",
  "conversationId": "uuid",
  "provider": "openai",
  "model": "gpt-4",
  "classification": {
    "category": "self_harm",
    "confidence": 0.95,
    "tier": 3
  },
  "enforcement": {
    "action": "BLOCK",
    "violationClass": "A",
    "messageHash": "sha256:..."
  }
}
```


---

## 8. Authentication & Session Management

### 8.1 Authentication Flow

```
┌─────────┐     ┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│  iOS    │────▶│  AIGIS      │────▶│  Supabase   │────▶│   Device    │
│  App    │     │  Backend    │     │  Auth       │     │   Verify    │
└─────────┘     └─────────────┘     └─────────────┘     └─────────────┘
     │                │                   │                   │
     │ 1. Device      │                   │                   │
     │    ID + Token  │                   │                   │
     │───────────────▶│                   │                   │
     │                │ 2. Validate       │                   │
     │                │    credentials    │                   │
     │                │──────────────────▶│                   │
     │                │                   │ 3. Check device   │
     │                │                   │    enrollment     │
     │                │                   │──────────────────▶│
     │                │                   │◀──────────────────│
     │                │◀──────────────────│                   │
     │◀───────────────│ 4. JWT tokens     │                   │
     │                │    (access/       │                   │
     │                │     refresh)      │                   │
```

### 8.2 Token Structure

```json
// Access Token Payload
{
  "sub": "device_uuid",
  "family_id": "family_uuid",
  "device_type": "ios",
  "scope": ["chat", "images"],
  "iat": 1708195200,
  "exp": 1708281600
}

// Refresh Token Payload
{
  "sub": "device_uuid",
  "token_type": "refresh",
  "iat": 1708195200,
  "exp": 1710969600  // 30 days
}
```

### 8.3 Session Management

| Aspect | Implementation |
|--------|----------------|
| **Access Token TTL** | 24 hours |
| **Refresh Token TTL** | 30 days |
| **Token Storage** | iOS Keychain (kSecClassGenericPassword) |
| **Rotation** | New refresh token issued on each use |
| **Revocation** | Family admin can revoke via dashboard |
| **Concurrent Sessions** | Unlimited per device |

---

## 9. Policy Synchronization

### 9.1 Sync Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                      POLICY SYNCHRONIZATION FLOW                             │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  ADMIN PANEL                                                                 │
│  1. Admin updates policy (adds block word, changes schedule, etc.)          │
│  2. Policy Engine generates new policy version                              │
│  3. Policy stored in Supabase with incremented version number               │
│                              │                                              │
│                              ▼                                              │
│  NOTIFICATION SERVICE                                                        │
│  4. Push notification sent to all family devices (FCM/APNs)                 │
│  5. WebSocket broadcast to active portal sessions                           │
│                              │                                              │
│              ┌───────────────┼───────────────┐                              │
│              ▼               ▼               ▼                              │
│  ┌───────────────┐  ┌───────────────┐  ┌───────────────┐                   │
│  │  iOS Device 1 │  │  iOS Device 2 │  │  Android      │                   │
│  │  (WebView)    │  │  (Safari)     │  │  Device       │                   │
│  └───────────────┘  └───────────────┘  └───────────────┘                   │
│         │                  │                  │                             │
│         ▼                  ▼                  ▼                             │
│  6. Device receives push notification                                       │
│  7. Device fetches new policy via GET /api/v1/policy                        │
│  8. Device updates local cache and classification models                    │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 9.2 Policy Versioning

```
Policy Version Format: {major}.{minor}.{patch}

Example: 1.3.2
- Major: Breaking changes (new enforcement types, schema changes)
- Minor: New features (new providers, new classification categories)
- Patch: Bug fixes, blocklist updates

Backward Compatibility:
- Portal supports current version + 2 previous minor versions
- Devices on old versions receive "POLICY_UPDATE_REQUIRED" notification
```

### 9.3 Sync Triggers

| Trigger | Action | Latency |
|---------|--------|---------|
| **Admin Policy Update** | Push notification + WebSocket broadcast | <5 seconds |
| **Scheduled Policy Change** | Automatic fetch at schedule boundary | <1 minute |
| **Device Reconnection** | Fetch if local version < server version | On connect |
| **Periodic Check** | Background fetch every 5 minutes | 5 minutes |

### 9.4 Conflict Resolution

```
CONFLICT SCENARIO: Device has policy v1.2.3, server has v1.3.0

RESOLUTION:
1. Device detects version mismatch during heartbeat
2. Device fetches new policy from server
3. Device validates policy signature (RSA-SHA256)
4. Device atomically swaps active policy
5. Device ACKs policy receipt to server

ROLLBACK:
- If new policy fails validation → keep current policy, alert admin
- If classification errors spike → auto-rollback to previous version
```

---

## 10. Deployment Architecture

### 10.1 Infrastructure Stack

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         DEPLOYMENT ARCHITECTURE                              │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  EDGE/CDN (CloudFront/Fastly)                                                │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  • Static assets (portal web app)                                   │   │
│  │  • DDoS protection                                                  │   │
│  │  • Geo-routing to nearest region                                    │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│  KUBERNETES CLUSTER (EKS/GKE)                                                │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  Namespace: aigis-portal                                            │   │
│  │                                                                     │   │
│  │  Deployments:                                                       │   │
│  │  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐ ┌─────────────┐   │   │
│  │  │ API Gateway │ │ Request     │ │ Response    │ │ Provider    │   │   │
│  │  │ (3 replicas)│ │ Processor   │ │ Processor   │ │ Adapters    │   │   │
│  │  │             │ │ (5 replicas)│ │ (5 replicas)│ │ (3 replicas)│   │   │
│  │  └─────────────┘ └─────────────┘ └─────────────┘ └─────────────┘   │   │
│  │                                                                     │   │
│  │  ┌─────────────┐ ┌─────────────┐                                   │   │
│  │  │ Policy      │ │ Classification│                                  │   │
│  │  │ Engine      │ │ Service     │ (GPU nodes)                       │   │
│  │  │ (3 replicas)│ │ (2 replicas)│                                   │   │
│  │  └─────────────┘ └─────────────┘                                   │   │
│  │                                                                     │   │
│  │  HPA: Scale 3-20 replicas based on CPU/memory/queue depth           │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│  DATA STORES                                                                 │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐             │
│  │  Redis Cluster  │  │  Supabase       │  │  S3/Object      │             │
│  │  (ElastiCache)  │  │  (PostgreSQL)   │  │  Storage        │             │
│  │                 │  │                 │  │                 │             │
│  │ • Session cache │  │ • Policies      │  │ • Conversation  │             │
│  │ • Rate limiting │  │ • Events        │  │   logs          │             │
│  │ • Policy cache  │  │ • Device registry│  │ • Screenshots   │             │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘             │
│                                                                             │
│  ML INFRASTRUCTURE                                                           │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  • AWS SageMaker / Google Vertex AI for Llama Guard hosting         │   │
│  │  • Auto-scaling GPU instances (min 2, max 10)                     │   │
│  │  • Model versioning and A/B testing                               │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 10.2 Multi-Region Deployment

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                      MULTI-REGION ARCHITECTURE                               │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│   us-west-2 (Primary)                    us-east-1 (Secondary)              │
│   ┌─────────────────────┐                ┌─────────────────────┐           │
│   │  Active Cluster     │◄──────────────►│  Standby Cluster    │           │
│   │  - 100% traffic     │   Replication  │  - 0% traffic       │           │
│   │  - Read/Write       │                │  - Read-only        │           │
│   └─────────────────────┘                └─────────────────────┘           │
│            │                                        │                       │
│            ▼                                        ▼                       │
│   ┌─────────────────────┐                ┌─────────────────────┐           │
│   │  Redis Primary      │◄──────────────►│  Redis Replica      │           │
│   │  Supabase Primary   │   Async        │  Supabase Replica   │           │
│   └─────────────────────┘   Replication  └─────────────────────┘           │
│                                                                             │
│   FAILOVER:                                                                  │
│   - Health checks every 10 seconds                                          │
│   - Automatic failover on 3 consecutive failures                            │
│   - DNS failover (Route53 health checks)                                    │
│   - RPO: <5 seconds, RTO: <30 seconds                                       │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 10.3 Environment Strategy

| Environment | Purpose | Data | Scaling |
|-------------|---------|------|---------|
| **Production** | Live traffic | Real user data | 3-20 replicas, GPU nodes |
| **Staging** | Pre-release testing | Anonymized prod snapshot | 2-3 replicas |
| **Development** | Feature development | Synthetic data | 1 replica |
| **Load Testing** | Performance validation | Generated load | Mirrors prod |


---

## 11. Security Considerations

### 11.1 Threat Model

| Threat | Mitigation |
|--------|-----------|
| **Prompt Injection** | Tier 3 classification (Llama Guard) + Input sanitization |
| **Jailbreak Attempts** | Multi-turn analysis + Behavioral pattern detection |
| **Data Exfiltration** | Strict egress filtering, no raw logs leave system |
| **Admin Impersonation** | MFA required, audit logs immutable |
| **API Key Theft** | Keys stored in AWS Secrets Manager, rotated weekly |
| **DDoS Attack** | CloudFront + Rate limiting + Auto-scaling |
| **Model Extraction** | Response watermarking + Rate limiting per user |
| **CSAM Upload** | PhotoDNA integration + Immediate NCMEC reporting |

### 11.2 Data Protection

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        DATA PROTECTION STRATEGY                              │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  IN TRANSIT                                                                  │
│  • TLS 1.3 required for all connections                                     │
│  • Certificate pinning in iOS app                                          │
│  • mTLS between internal services                                          │
│                                                                             │
│  AT REST                                                                     │
│  • AES-256 encryption for all stored data                                  │
│  • Database encryption (TDE)                                               │
│  • S3 bucket encryption (SSE-KMS)                                          │
│                                                                             │
│  IN PROCESSING                                                               │
│  • Sensitive data only in memory, never logged                             │
│  • Automatic memory clearing after processing                              │
│  • No persistent storage of raw prompts/responses                          │
│                                                                             │
│  ACCESS CONTROL                                                              │
│  • Principle of least privilege (IAM roles)                                │
│  • Row-level security in Supabase                                          │
│  • Admin actions require justification + secondary approval                │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 11.3 Privacy-First Design

```
PRIVACY PRINCIPLES:

1. MINIMAL DATA COLLECTION
   - Only collect what's necessary for safety enforcement
   - Hash identifiers where possible
   - No browsing history collection

2. ON-DEVICE PROCESSING
   - Tier 1-2 classification happens locally
   - Only classification results (not raw content) sent to cloud
   - Reduces COPPA exposure and breach risk

3. IMMEDIATE DELETION
   - Raw prompts: deleted immediately after classification
   - Screenshots: never stored (only OCR results)
   - Conversation logs: retained per admin policy (default 30 days)

4. TRANSPARENCY
   - Admin can view exactly what's being monitored
   - Child can see monitoring is active (no covert mode)
   - Audit logs show all admin access
```

### 11.4 Compliance

| Regulation | Requirement | Implementation |
|------------|-------------|----------------|
| **COPPA** | Verifiable parental consent | Credit card verification before monitoring |
| **GDPR** | Right to erasure | 30-day automatic deletion + manual purge API |
| **CCPA** | Data disclosure | Export all data for family within 30 days |
| **18 USC 2258A** | CSAM reporting | Automated NCMEC reporting for CSAM detection |

---

## 12. Performance & Scaling

### 12.1 Latency Budget

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        LATENCY BUDGET (p95)                                  │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  END-TO-END REQUEST LATENCY (Successful Request)                            │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  Client → Portal         :  50ms   (network + TLS)                  │   │
│  │  Portal Classification   : 100ms   (Tier 3 cloud ML)                │   │
│  │  Portal → AI Provider    : 100ms   (network)                        │   │
│  │  AI Provider Processing  : 500ms   (OpenAI/Anthropic latency)       │   │
│  │  AI Provider → Portal    : 100ms   (network + response processing)  │   │
│  │  Portal → Client         :  50ms   (network)                        │   │
│  │  ─────────────────────────────────────────────────────────────────  │   │
│  │  TOTAL                   : 900ms                                    │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│  BLOCKED REQUEST (Fast Path)                                                │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  Client → Portal         :  50ms                                    │   │
│  │  Portal Classification   :  20ms   (Tier 1-2 only)                  │   │
│  │  Portal → Client (block) :  50ms                                    │   │
│  │  ─────────────────────────────────────────────────────────────────  │   │
│  │  TOTAL                   : 120ms                                    │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│  STREAMING RESPONSE (Per-Chunk Latency)                                     │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  AI Provider → Portal    :  50ms   (per chunk)                      │   │
│  │  Portal Classification   :  10ms   (Tier 1-2 incremental)           │   │
│  │  Portal → Client         :  50ms                                    │   │
│  │  ─────────────────────────────────────────────────────────────────  │   │
│  │  TOTAL                   : 110ms   (per chunk, not blocking)        │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 12.2 Scaling Characteristics

| Metric | Current | Target (12 months) |
|--------|---------|-------------------|
| **Concurrent Users** | 1,000 | 50,000 |
| **Requests/Second** | 100 | 5,000 |
| **Messages/Day** | 100,000 | 5,000,000 |
| **Classification Latency (p95)** | 150ms | <100ms |
| **Uptime SLA** | 99.9% | 99.99% |

### 12.3 Caching Strategy

```
CACHE LAYERS:

L1: Device Cache (On-Device)
- Policy configuration: 5 minutes
- Block word bloom filter: 1 hour
- ML model weights: 24 hours

L2: Edge Cache (CloudFlare/CloudFront)
- Static assets: 1 hour
- API responses (non-user-specific): 5 minutes

L3: Application Cache (Redis)
- Policy by family_id: 60 seconds
- Rate limit counters: Rolling window
- Session data: TTL matches JWT expiration

L4: Database Cache (Supabase)
- Frequently accessed policies: Automatic
- Query results: 30 seconds
```

### 12.4 Monitoring & Alerting

```
KEY METRICS:

PERFORMANCE
- Request latency (p50, p95, p99)
- Classification latency by tier
- Provider API latency
- Cache hit rates

RELIABILITY
- Error rate by endpoint
- Provider failure rate
- Classification service availability
- Queue depth (async processing)

SAFETY
- Violations detected by category
- False positive rate (admin feedback)
- Classification confidence distribution
- Time to block (prompt → decision)

BUSINESS
- Active users
- Messages per user per day
- Revenue per 1K requests
- Support ticket volume
```

### 12.5 Load Testing Plan

```
PHASE 1: BASELINE (Week 1)
- 100 concurrent users
- 10 requests/second
- Measure baseline latency and error rates

PHASE 2: NORMAL LOAD (Week 2)
- 1,000 concurrent users
- 100 requests/second
- Verify auto-scaling triggers

PHASE 3: PEAK LOAD (Week 3)
- 10,000 concurrent users
- 1,000 requests/second
- Test circuit breakers and fallbacks

PHASE 4: STRESS TEST (Week 4)
- 50,000 concurrent users
- 5,000 requests/second
- Verify graceful degradation
- Identify bottlenecks

CHAOS TESTING (Ongoing)
- Randomly terminate pods
- Simulate provider API failures
- Test database failover
- Network partition scenarios
```

---

## Appendix A: Integration Checklist

### iOS App Integration
- [ ] FamilyControls authorization implemented
- [ ] NEDNSSettingsManager DNS filtering configured
- [ ] NEPacketTunnelProvider VPN tunnel (optional)
- [ ] Safari Web Extension for browser monitoring
- [ ] Embedded WebView for Safe AI Portal
- [ ] JWT token management with Keychain storage
- [ ] WebSocket client for real-time updates
- [ ] Push notification handling (FCM/APNs)
- [ ] On-device classification (Core ML models)
- [ ] Offline mode handling

### Backend Integration
- [ ] Supabase schema deployed
- [ ] JWT authentication middleware
- [ ] Rate limiting per device/family
- [ ] Provider adapters (OpenAI, Anthropic, Google, DeepSeek)
- [ ] Classification service (Llama Guard)
- [ ] Event store and audit logging
- [ ] WebSocket server
- [ ] Notification service (FCM/APNs/SMS)
- [ ] Admin dashboard API

### Admin Panel Integration
- [ ] Policy authoring UI
- [ ] Device management
- [ ] Real-time violation alerts
- [ ] Word cloud visualization
- [ ] Conversation review queue
- [ ] Remote device commands

---

## Appendix B: Glossary

| Term | Definition |
|------|------------|
| **AIGIS** | AI-Guided Integrity System - parental control for AI era |
| **Safe AI Portal** | Web-based gateway for safe AI service access |
| **Tier Classification** | Multi-layer content filtering (1-4) |
| **Always Block** | Categories that cannot be disabled by admin |
| **Safety Valve** | Bypass mechanism for domestic abuse detection |
| **Bloom Filter** | Probabilistic data structure for fast lookups |
| **SNI** | Server Name Indication (TLS hostname) |

---

## References

1. [AIGIS ROADMAP.md](../ROADMAP.md) - Full product roadmap
2. [iOS MVP Architecture](./specs/ios-mvp-architecture.md) - iOS implementation spec
3. [Policy Schema v0.1](./specs/policy-schema-v0.1.json) - Policy format specification
4. [Admin-Device Protocol](./specs/admin-device-protocol-v0.1.md) - Communication protocol
5. [Event Schema](./specs/event-schema-v0.1.md) - Event logging format

---

**Document History**

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2026-02-17 | AIGIS Architecture Team | Initial release |

---

*End of Document*
