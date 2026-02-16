# AIGIS — AI-Guided Integrity System

**Purpose:** Cross-platform parental/guardian control system for the AI era. Monitors AI chatbots, detects jailbreak attempts, blocks explicit content generation, and provides remote device management.

**Architecture:** Three monitoring planes (network-level DNS/VPN filtering, device-level screen/text capture, AI classification pipeline) with tiered enforcement (freeze/shield/cut/alert).

## Stack Reference

| Component | Tech |
|-----------|------|
| Mobile (Android) | Kotlin Multiplatform + Jetpack Compose |
| Mobile (iOS) | Swift + SwiftUI |
| Admin Panel | Next.js 15 + TypeScript + tRPC |
| Backend | Supabase (PostgreSQL + Edge Functions) |
| ML Classification | Python/FastAPI + TensorFlow Lite |
| VPN/Network | Go |
| Notifications | Node.js + FCM/APNs |
| Desktop (Win) | C++/Rust |
| Desktop (macOS) | Swift + System Extensions |
| Protocol | Protocol Buffers (mobile), tRPC (web) |

## Monorepo Structure

```
aigis/
├── apps/
│   ├── admin-panel/          # Next.js admin dashboard
│   ├── android-agent/        # Android AccessibilityService + VPN
│   └── ios-agent/            # Swift/SwiftUI Screen Time app
├── packages/
│   ├── shared-types/         # Zod schemas + Protobuf defs
│   ├── policy-engine/        # Classification logic (TS)
│   └── ui-components/        # shadcn/ui shared components
├── services/
│   ├── content-classifier/   # Python/FastAPI ML service
│   ├── notification-orchestrator/  # Node.js FCM/APNs
│   └── vpn-manager/          # Go VPN tunnel management
├── supabase/
│   └── migrations/           # Database schema
└── .github/workflows/        # CI/CD
```

## Build Commands

```bash
# Install dependencies
pnpm install

# Development (all packages)
pnpm dev

# Build everything
pnpm build

# Type checking
pnpm typecheck

# Linting
pnpm lint

# Testing
pnpm test
```

## DO NOT TOUCH (Security-Critical)

- `services/content-classifier/src/csam_detection/` — PhotoDNA integration, legal reporting hooks
- `android-agent/src/main/kotlin/crypto/` — Key derivation, encrypted storage
- `ios-agent/Sources/Security/` — Keychain wrapper, certificate pinning
- `supabase/migrations/*_audit_log.sql` — Immutable audit trail DDL

These require security review. Comment with `// SECURITY-CRITICAL: requires review` if you must modify.

## Key Decisions

1. **Data minimization:** Screenshots processed immediately, never stored raw. Only hashes + classification results transmitted.
2. **COPPA compliance:** Verifiable parental consent BEFORE monitoring begins. Local processing preferred.
3. **Safety valve:** Distress signal detection bypasses admin, routes directly to emergency resources.
4. **Defense in depth:** All 4 monitoring options (Accessibility, Browser Extension, Screenshot OCR, Safe AI Portal) active simultaneously where possible.

## Progressive Disclosure

- API docs: `docs/api/`
- Platform implementation details: `docs/platforms/`
- ML model specs: `docs/ml/`
- Compliance checklists: `docs/compliance/`

Last updated: 2026-02-16
