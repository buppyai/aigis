# AIGIS — AI-Guided Integrity System
## Unified Technical Roadmap for AI Agent Co-Development

---

**DOCUMENT_TYPE:** Agent-optimized technical directive
**DOCUMENT_PURPOSE:** Complete architectural specification, permission map, enforcement strategy, and phased build plan for a next-generation parental/guardian control system purpose-built for the AI era.
**AUDIENCE:** AI coding agent (Claude Code, Cursor, Copilot, Devin, or equivalent). This document is structured for maximum machine parsability. Human context is provided only where it informs architectural decisions.
**VERSION:** 1.0 — February 2026
**PRIMARY_CONSTRAINT:** Maximize detection accuracy while minimizing inference latency (<100ms for text classification, <500ms for vision classification). Ship something real fast, then expand.

---

## TABLE_OF_CONTENTS

```
0.  CONCEPT_AND_SIGNIFICANCE
1.  REALITY_CONSTRAINTS — Non-negotiables by OS
2.  SYSTEM_ARCHITECTURE — Three monitoring planes
3.  PLATFORM_CONTROL_MECHANISMS — Per-OS deep dive
4.  TEXT_DETECTION_AND_INPUT_MONITORING
5.  CONTENT_CLASSIFICATION_ENGINE — Tiered AI pipeline
6.  AI_ERA_THREAT_DETECTION — Jailbreaks, deepfakes, CSAM
7.  ALWAYS_BLOCK_POLICY — The conservative safety standard
8.  ENFORCEMENT_PRIMITIVES — Freeze, shield, cut, alert
9.  VIDEO_AND_AD_FILTERING
10. EXISTING_SOLUTION_ANALYSIS — Where competitors fail
11. ADMIN_PANEL_AND_ONBOARDING
12. REMOTE_DEVICE_CONTROL
13. NETWORK_PERIMETER_MONITORING — Unmanaged devices
14. CROSS_PLATFORM_FRAMEWORK_RECOMMENDATIONS
15. CODEBASE_ARCHITECTURE — Agent-optimized patterns
16. PERMISSIONS_AND_COMPLIANCE
17. INNOVATIVE_WORKAROUNDS — Hardest problems solved
18. ABUSE_PREVENTION — Safety valve and audit system
19. PHASED_BUILD_PLAN — From MVP to full vision
20. IMMEDIATE_NEXT_STEPS — Specs to generate now
```

---

## 0. CONCEPT_AND_SIGNIFICANCE

### 0.1 What AIGIS Is

AIGIS is a full-device, cross-platform monitoring and content enforcement system. It functions as a policy enforcement layer that prevents unsafe AI interactions, reduces exposure to harmful content via filtering and UI suppression, and provides an admin (parent, guardian, partner) with a remote control plane for review, alerts, and device management.

It is architecturally similar to Canopy, Covenant Eyes, iOS Screen Time, and Nintendo Switch parental controls — but extended to cover AI-era risks that no existing solution addresses: prompt abuse, explicit image generation requests, jailbreak/coercion attempts, on-device AI inference, and command-line agent monitoring.

### 0.2 Why This Matters for Humans

The intention is NOT to limit human interaction with AI or reduce AI usage time. The intention IS to create a safe and healthy environment where at-risk individuals (children, recovering addicts, individuals with compulsive behaviors) or maliciously-intended users can interact with AI applications and traditional applications without the guardian needing to worry about:

- Exposure to explicit, violent, or self-harm content
- Abuse of AI tools to generate prohibited content (explicit images, weapons schematics, drug synthesis)
- Circumvention of safety filters through prompt engineering or jailbreak techniques
- Covert use of AI agents or developer tools for prohibited purposes
- Unmonitored access through secondary/rogue devices on the network

### 0.3 The Critical Gap No Competitor Fills

**No existing parental control app comprehensively monitors AI chatbot conversations, detects on-device AI usage, or blocks prompt injection attacks.** Canopy cannot scan in-app content. Covenant Eyes captures screenshots but its AI is trained for image classification, not text comprehension. Bark detects AI chatbot messages only on its proprietary Bark Phone OS. On-device AI (Apple Intelligence, Gemini Nano) processes locally without internet access, making network-level filtering completely blind. Developer tools and command-line AI agents (Claude Code, GitHub Copilot CLI, Cursor) are not monitored by any consumer solution.

**Screen-based monitoring — periodic screenshots + OCR + NLP classification — is the only approach that captures what is actually visible on screen regardless of app, encryption, or network path.** This is the architectural foundation of AIGIS.

---

## 1. REALITY_CONSTRAINTS

These are hard platform limits that cannot be worked around. Architecture must account for them.

### 1.1 iOS / iPadOS

```
CAN_DO (App Store, no MDM):
  - App/web domain blocking via Screen Time API (FamilyControls + ManagedSettings + DeviceActivity)
  - DNS-level filtering via NEDNSSettingsManager (DNS-over-HTTPS/TLS to filtered resolver)
  - Local VPN tunnel for DNS/SNI-based traffic filtering via NEPacketTunnelProvider
  - Shield (blocking overlay) on selected apps and web domains
  - Schedule-based app restrictions and usage thresholds

CANNOT_DO (App Store, no MDM):
  - Background screen capture across apps (ReplayKit requires user initiation, captures own app only)
  - System-wide keystroke capture (custom keyboards sandboxed, blocked in password fields)
  - Read text inside other apps (no Accessibility Service equivalent)
  - Prevent app/profile removal
  - Intercept HTTPS payloads without MDM cert provisioning
  - Monitor on-device AI inference

CAN_DO (Supervised/MDM only):
  - NEFilterDataProvider for system-wide content filtering
  - NEDNSProxyProvider for DNS interception
  - App deletion prevention (allowAppRemoval = false)
  - Global HTTP proxy
  - Silent app installation/removal
  - iOS 26: URL Filter API with on-device Bloom filters + OHTTP relay for full-URL HTTPS filtering
```

**DESIGN_CONSEQUENCE:** iOS consumer tier guarantees safety by controlling WHERE AI can be used (block risky apps, route through Safe AI Portal), not by observing what happens inside apps. Full monitoring requires supervised mode.

### 1.2 Android

```
CAN_DO (Consumer install):
  - AccessibilityService: read text from ANY visible app (AccessibilityNodeInfo tree traversal)
  - AccessibilityService: detect foreground app, capture keystrokes via TYPE_VIEW_TEXT_CHANGED
  - AccessibilityService: takeScreenshot() (Android 11+)
  - MediaProjection: full device screen capture (requires one-time user consent, persistent notification)
  - VpnService: DNS/domain filtering via TUN interface
  - UsageStatsManager: app usage tracking
  - System Alert Window: draw overlays (freeze screen)

CAN_DO (Device Owner mode):
  - setUninstallBlocked() — prevent app removal
  - addUserRestriction(DISALLOW_INSTALL_APPS) — block app installation
  - setAlwaysOnVpnPackage() — force all traffic through VPN
  - setLockTaskPackages() — kiosk mode
  - setApplicationHidden() — hide apps entirely
  - Provisioned via factory reset OR Dhizuku workaround (adb shell dpm set-device-owner)

CANNOT_DO:
  - Read content from apps using FLAG_SECURE (banking apps, some secure messaging)
  - Intercept HTTPS payloads without MITM cert (apps with certificate pinning reject MITM)
  - Monitor on-device AI inference
```

**DESIGN_CONSEQUENCE:** Android is the strongest platform for monitoring. Accessibility Service + periodic screenshots + OCR provides comprehensive cross-app text capture. Device Owner mode provides tamper resistance.

### 1.3 Desktop Platforms

```
WINDOWS:
  - SetWindowsHookEx(WH_KEYBOARD_LL): system-wide keystroke capture, no special privileges
  - Desktop Duplication API (DXGI): ~58 FPS screenshot capture
  - Windows Filtering Platform (WFP): network filtering at multiple layers
  - Minifilter drivers: file system monitoring with pre-operation blocking

MACOS:
  - CGEventTap: system-wide keyboard capture (requires Input Monitoring TCC permission)
  - ScreenCaptureKit: high-quality screen capture (requires Screen Recording permission)
  - NEFilterDataProvider: network flow filtering via System Extension
  - Endpoint Security: 100+ event types with AUTH (block) and NOTIFY (log)
  - All deep permissions require MDM profile for silent grant (TCC)

LINUX (Steam Deck, ROG Ally):
  - Wayland (GNOME 50+ default): keylogging from userspace architecturally prevented
  - X11: fully permissive, any client can capture all keyboard events
  - eBPF: XDP packet filtering at ~7.2 Mpps, LSM for mandatory access control
  - Steam Deck: immutable root filesystem, modifications wiped on SteamOS updates
  - Router-level DNS filtering is the most robust approach for gaming handhelds
```

### 1.4 Tiering Consequence

The product MUST be tiered:

```
TIER_A — "Consumer Install" (App Store / Play Store)
  Target: Quick onboarding, limited but meaningful safety
  iOS: Screen Time API restrictions, DNS filtering, VPN-based domain blocking
  Android: Accessibility monitoring, VPN filtering, overlay-based shielding

TIER_B — "Managed/Lockdown" (MDM / Device Owner)
  Target: Full vision — deep monitoring, tamper resistance, content filtering
  iOS: Supervised mode via Apple Configurator, NEFilterDataProvider, app deletion prevention
  Android: Device Owner mode, uninstall blocking, forced VPN, kiosk mode

TIER_C — "Network Perimeter" (Home Assistant / Pi-hole)
  Target: Unmanaged devices (Raspberry Pi, guest laptops, smart TVs, gaming handhelds)
  DNS sinkhole, ARP scanning, Suricata TLS SNI rules, traffic alerting
```

---

## 2. SYSTEM_ARCHITECTURE

### 2.1 Three Monitoring Planes

AIGIS operates across three simultaneous monitoring planes. All three run concurrently. Each plane catches threats the others miss.

```
PLANE_1: NETWORK_LEVEL
  What: DNS/VPN filtering for broad web content blocking
  Tools: Pi-hole, NEDNSSettingsManager, VpnService, NEPacketTunnelProvider
  Catches: Known bad domains, AI service endpoints, explicit content hosts
  Misses: Encrypted payloads, on-device AI, apps with certificate pinning

PLANE_2: DEVICE_LEVEL
  What: OS-native app control + screen-based text extraction
  Tools: Android AccessibilityService, iOS FamilyControls, MediaProjection, ScreenCaptureKit, DXGI
  Catches: Text visible on screen (any app), app foreground state, user input
  Misses: FLAG_SECURE apps, iOS without supervision, background audio

PLANE_3: AI_CLASSIFICATION_PIPELINE
  What: On-device lightweight models + cloud escalation for content classification
  Tools: DistilBERT/Core ML/TFLite (on-device), Llama Guard 4/OpenAI Moderation API (cloud)
  Catches: Context-dependent threats, jailbreak attempts, fetish language cycles, coercion patterns
  Misses: Novel zero-day jailbreak techniques (arms race)
```

### 2.2 Core Architectural Modules

```
MODULE_1: ADMIN_CONTROL_PLANE (cloud + admin apps)
  - Policy authoring (blocklists, categories, schedules, app rules)
  - Alert queue with review/action workflow
  - Device inventory + child profiles
  - Remote freeze/unfreeze/lock commands
  - Word cloud visualization with drill-down

MODULE_2: DEVICE_ENFORCEMENT_AGENT (on-device, per platform)
  - App/web restriction enforcement (OS-native APIs first)
  - Network enforcement (DNS/proxy/VPN)
  - Screen capture + OCR pipeline
  - Local AI classifiers (text + image)
  - Tamper resistance + heartbeat monitoring
  - Freeze overlay rendering

MODULE_3: POLICY_ENGINE (shared logic, runs on-device + cloud)
  - Layer 1: Regex + Bloom filters (0ms latency) — rigid keywords, YouTube blocklist
  - Layer 2: Quantized SLM (10-50ms) — context analysis, coercion detection, fetish cycles
  - Layer 3: Vision guard (100-500ms) — screenshot analysis, NSFW detection
  - Layer 4: Cloud escalation (100-300ms) — ambiguous cases, novel threats

MODULE_4: SAFE_AI_PORTAL (the "AI Gateway")
  - Embedded chat clients (OpenAI/Claude/Gemini/DeepSeek) routed through AIGIS gateway
  - Full prompt/response filtering before delivery
  - Per-provider adapters with policy enforcement
  - This is the ONLY reliable way to guarantee prompt filtering on iOS

MODULE_5: TELEMETRY_AND_PRIVACY
  - Minimize data capture: hash + local decisions, not raw content
  - Secure audit events (what/when/app), not raw screenshots unless admin explicitly requests
  - Immediate processing and deletion of screenshots without long-term storage
  - On-device processing reduces COPPA, wiretap, and breach notification exposure
```

### 2.3 The "Block Words → Freeze Phone → Admin Review" Flow

```
STEP_1: TEXT_CAPTURE
  Option A: AccessibilityService text extraction (Android) — real-time, all visible text
  Option B: Periodic screenshot + OCR (Android/macOS/Windows) — 5-15s intervals
  Option C: Custom keyboard input capture (Android) — all typed text
  Option D: Browser extension DOM interception (iOS Safari/all desktop browsers) — web-based AI chats
  Option E: Safe AI Portal gateway (all platforms) — all AI interactions routed through AIGIS

STEP_2: CLASSIFICATION (tiered, fastest-first)
  Layer 1: Bloom filter / regex against block word list → INSTANT match → skip to STEP_3
  Layer 2: On-device DistilBERT classifier (10-30ms) → confidence > 0.7 → STEP_3
  Layer 3: Cloud escalation (confidence 0.3-0.7) → Llama Guard 4 / OpenAI Moderation → STEP_3
  Layer 4: Behavioral pattern detector → repetition frequency, escalation, ritual phrasing → STEP_3

STEP_3: ENFORCEMENT (severity-based)
  CLASS_A (self-harm, CSAM, explicit generation, weapons):
    → Input lock: consume all touch/keyboard events
    → Opaque overlay: "Device paused. Contacting admin..."
    → Network cut: firewall blocks all outbound except admin notification packet
    → Admin notification: CRITICAL priority (bypasses DND, SMS + push + email)

  CLASS_B (explicit content, drug references, jailbreak attempts):
    → Shield specific app via ManagedSettings (iOS) or overlay (Android)
    → Admin notification: HIGH priority (push notification)
    → Log event with context for review

  CLASS_C (borderline language, ad content, non-critical flags):
    → Log event, add to word cloud
    → Admin notification: MEDIUM priority (hourly/daily digest)
    → No device-level enforcement unless admin escalates

STEP_4: ADMIN_REVIEW
  → Admin views alert in dashboard or notification
  → Options: Unfreeze device, Block app permanently, Adjust time limit, Dismiss false positive
  → Decision propagates to device via FCM/APNs (typically <5 seconds when online)
  → Offline devices receive queued commands on reconnection (FCM stores up to 4 weeks)
```

---

## 3. PLATFORM_CONTROL_MECHANISMS

### 3.1 iOS/iPadOS — Detailed API Map

**Screen Time API (FamilyControls framework, iOS 15+):**

```
FRAMEWORK: FamilyControls
  AuthorizationCenter.shared.requestAuthorization(for: .individual)
    → Requests parental control authorization via Family Sharing
    → Returns opaque tokens (privacy-preserving, no bundle IDs exposed)

  FamilyActivityPicker
    → SwiftUI view for selecting apps/categories to restrict
    → Returns FamilyActivitySelection with opaque Application/Category tokens

FRAMEWORK: ManagedSettings
  ManagedSettingsStore()
    → .shield.applications = Set<ApplicationToken> — apply blocking overlay
    → .shield.webDomains = Set<WebDomainToken> — block web domains
    → .media.denyExplicitContent = true
    → .appStore.denyInAppPurchases = true
    → .dateAndTime.requireAutomaticDateAndTime = true
    → .cellular.lockCellularData = true

FRAMEWORK: DeviceActivity
  DeviceActivityMonitor (app extension)
    → intervalDidStart() / intervalDidEnd() — schedule boundary callbacks
    → eventDidReachThreshold() — usage threshold triggers
  DeviceActivityReport (app extension)
    → Custom SwiftUI views rendering usage data
  ShieldConfigurationExtension
    → Customizes blocking overlay appearance

ENTITLEMENT_REQUIRED: com.apple.developer.family-controls
  → Approval time: 2-6 weeks from Apple
  → Each extension target may need separate entitlement request
```

**Network Filtering (without supervision):**

```
NEDNSSettingsManager (iOS 14+)
  → System-wide DNS-over-HTTPS or DNS-over-TLS configuration
  → Route all DNS queries to filtered resolver (NextDNS, CleanBrowsing)
  → No MDM required

NEPacketTunnelProvider
  → Local VPN tunnel (shows VPN icon in status bar)
  → DNS-based and TLS SNI-based traffic filtering
  → Cannot decrypt HTTPS payloads
  → Used by Canopy, Qustodio, Bark

iOS 26 URL Filter API (NEW)
  → On-device Bloom filters + Private Information Retrieval via Apple OHTTP Relay
  → Full-URL filtering (paths + query parameters) for HTTPS
  → Privacy-preserving: Apple cannot see queries, developer cannot see browsing history
  → Replaces need for MITM-style inspection for URL-based decisions
```

**MDM / Supervised Mode (Tier B only):**

```
PROVISIONING:
  Option A: Apple Configurator 2 (requires Mac, device erase)
  Option B: Automated Device Enrollment via Apple Business Manager (requires D-U-N-S number)

CAPABILITIES:
  NEFilterDataProvider → system-wide content filtering (allow/drop TCP/UDP flows)
  NEDNSProxyProvider → DNS interception
  allowAppRemoval = false → prevent app deletion
  Global HTTP Proxy → route all traffic through inspection proxy
  Home Screen Layout enforcement
  AirDrop blocking
  USB data connection blocking
  Silent app install/remove
  DeviceLock, EraseDevice, RestartDevice MDM commands via APNs
```

### 3.2 Android — Detailed API Map

**Accessibility Service:**

```
CONFIGURATION (accessibility-service XML):
  accessibilityEventTypes = "typeAllMask"
  accessibilityFeedbackType = "feedbackGeneric"
  canRetrieveWindowContent = "true"
  canRequestFilterKeyEvents = "true"
  notificationTimeout = "100"  // ms

KEY_EVENTS:
  TYPE_VIEW_TEXT_CHANGED → text input monitoring (captures typed text)
  TYPE_WINDOW_CONTENT_CHANGED → UI content updates
  TYPE_WINDOW_STATE_CHANGED → app transitions

KEY_METHODS:
  getRootInActiveWindow() → returns AccessibilityNodeInfo tree root
  → traverse tree recursively, extract getText() from all nodes
  → getPackageName() → detect foreground app
  onKeyEvent(KeyEvent) → physical key event capture
  takeScreenshot() → direct screenshot (Android 11+, API 30+)

TARGET_PACKAGES (AI chatbots to monitor):
  com.openai.chatgpt
  com.anthropic.claude
  com.google.android.apps.bard (Gemini)
  com.deepseek.chat
  com.twitter.android (X)
  com.google.android.youtube
```

**Device Owner Mode:**

```
PROVISIONING:
  Option A: Factory reset → setup wizard → NFC/QR provisioning
  Option B: Dhizuku workaround (no factory reset):
    1. Remove all Google accounts from device
    2. adb shell dpm set-device-owner com.aigis.app/.DeviceAdminReceiver
    3. Re-add Google accounts

KEY_METHODS:
  DevicePolicyManager.setUninstallBlocked(ComponentName, packageName, true)
  DevicePolicyManager.addUserRestriction(UserManager.DISALLOW_INSTALL_APPS)
  DevicePolicyManager.setAlwaysOnVpnPackage(ComponentName, packageName, true)
  DevicePolicyManager.setLockTaskPackages(ComponentName, String[])
  DevicePolicyManager.setApplicationHidden(ComponentName, packageName, true)
  DevicePolicyManager.lockNow() → immediate device lock
  DevicePolicyManager.wipeData() → factory reset (emergency only)
```

**VPN Service:**

```
VpnService → creates TUN interface routing all device traffic
  Builder.addAllowedApplication(packageName) → per-app routing
  Builder.addDisallowedApplication(packageName) → per-app exclusion
  Builder.addAddress("10.0.0.2", 32) → TUN interface address
  Builder.addRoute("0.0.0.0", 0) → capture all IPv4 traffic
  Builder.addDnsServer("filtered.dns.ip") → DNS filtering

INSPECTION_CAPABILITY (without MITM):
  ✓ DNS queries (domain names)
  ✓ TLS SNI hostnames (Server Name Indication)
  ✓ IP addresses and ports
  ✓ Packet metadata and sizes
  ✗ HTTPS payload content (encrypted)
```

**Samsung Knox SDK (Samsung devices only):**

```
FirewallPolicy.addDomainFilterRule() → hardware-level domain filtering
ApplicationPolicy → granular app whitelisting/blacklisting
BrowserPolicy → Samsung Internet URL filtering
RestrictionPolicy → camera, clipboard, screenshot, microphone control
REQUIRES: Device Owner/Profile Owner + Knox license
```

### 3.3 Desktop — Detailed API Map

```
WINDOWS:
  Keylogging: SetWindowsHookEx(WH_KEYBOARD_LL, callback, NULL, 0)
  Screenshots: IDXGIOutputDuplication (Desktop Duplication API) → ~58 FPS at 2560×1440
  Network: WFP FwpmFilterAdd0() user-mode + kernel callout drivers
  File system: Minifilter via Filter Manager (FltRegisterFilter)
  App monitoring: UI Automation API for window text scraping
  Process control: WMI + Group Policy

MACOS:
  Keylogging: CGEventTapCreate(kCGSessionEventTap, ...) → Input Monitoring TCC permission
  Screenshots: SCScreenshotManager / SCStream → Screen Recording TCC permission
  Network: NEFilterDataProvider (System Extension) → com.apple.developer.networking.networkextension
  Security: Endpoint Security (ES_EVENT_TYPE_AUTH_EXEC) → com.apple.developer.endpoint-security.client
  All TCC permissions: silent grant only via MDM profile

LINUX:
  Keylogging (X11): XGrabKeyboard / XQueryKeymap → fully permissive
  Keylogging (Wayland): NOT POSSIBLE from userspace (architectural security)
  Screenshots (X11): XGetImage / Xlib → trivial
  Screenshots (Wayland): xdg-desktop-portal screencopy (requires user consent per session)
  Network: eBPF XDP for packet filtering, nftables for firewall rules
  Process: /proc traversal, inotify for file monitoring
```

---

## 4. TEXT_DETECTION_AND_INPUT_MONITORING

### 4.1 Strategy Matrix

```
| Platform  | Keylogging       | Screen Text (OCR) | App Text (API)          | Network Text     |
|-----------|------------------|--------------------|-------------------------|------------------|
| iOS       | ✗ Blocked        | ✗ No bg capture    | ✗ Sandboxed             | DNS/SNI only     |
| iOS (MDM) | ✗ Blocked        | ✗ No bg capture    | NEFilterDataProvider    | URL Filter (26)  |
| Android   | ✓ Accessibility   | ✓ MediaProjection  | ✓ AccessibilityNodeInfo | DNS/SNI via VPN  |
| Windows   | ✓ WH_KEYBOARD_LL | ✓ DXGI 58fps       | ✓ UI Automation API     | WFP inspection   |
| macOS     | ✓ CGEventTap     | ✓ ScreenCaptureKit | ✗ Limited               | NEFilter flows   |
| Linux/X11 | ✓ XGrabKeyboard  | ✓ XGetImage        | ✗ Limited               | eBPF/nftables    |
| Linux/Way | ✗ Blocked        | Portal (consent)   | ✗ Limited               | eBPF/nftables    |
```

### 4.2 OCR Engine Selection

```
APPLE_VISION (iOS/macOS) — RECOMMENDED for Apple platforms
  API: VNRecognizeTextRequest
  Modes: .fast (real-time) | .accurate (neural network, 100-500ms/frame)
  Runs on: Neural Engine (A/M-series chips)
  Cloud dependency: None
  Languages: 18+ including CJK

GOOGLE_ML_KIT (Android) — RECOMMENDED for Android
  API: TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
  Scripts: Latin, Chinese, Japanese, Korean, Devanagari
  Integration: CameraX for real-time
  Cloud dependency: None (on-device)

PADDLEOCR (Server/Desktop fallback)
  Accuracy: ~0.93 confidence (highest benchmark)
  Pipeline: PP-OCRv4 (detection + recognition + classification)
  Strength: Scene text, complex layouts
  Use case: Cloud escalation for ambiguous on-device results

TESSERACT_5 (Legacy fallback)
  Accuracy: ~0.89 confidence
  Languages: 100+
  Best for: Clean printed text
  Use case: Desktop agent where PaddleOCR is overkill
```

### 4.3 Screenshot + OCR Pipeline Optimization

```
CAPTURE_FREQUENCY:
  Baseline: 15-second intervals (idle/low-activity)
  Active: 5-second intervals (keyboard visible or AI app in foreground)
  Rapid: 1-second intervals (Class A violation detected, awaiting confirmation)
  Sleep: 30+ seconds (screen off or static content)

OPTIMIZATION_TECHNIQUES:
  1. Frame differencing (perceptual hash or pixel comparison)
     → Skip OCR if frame similarity > 95%
     → Reduces OCR calls by 70-90%

  2. Region-of-interest cropping
     → Detect keyboard region, text input fields, chat windows
     → OCR only relevant regions, not full screen

  3. Adaptive frequency based on context
     → Foreground app is ChatGPT? → increase to 5s
     → Foreground app is Calculator? → decrease to 30s

BATTERY_IMPACT:
  5-second intervals: ~5-8% additional drain
  15-second intervals: ~2-3% additional drain
  With frame differencing: reduce by ~50%
```

### 4.4 Browser Extension for iOS AI Monitoring

Since iOS blocks background screen capture, browser extensions are the only way to monitor web-based AI chatbots on iOS without MDM.

```
APPROACH: Safari Web Extension / Chrome Extension (desktop)
  → Intercept fetch() and XMLHttpRequest on target domains
  → Parse API responses before browser renders them
  → Feed intercepted text to classification pipeline

TARGET_DOMAINS:
  chatgpt.com, chat.openai.com
  claude.ai
  gemini.google.com
  chat.deepseek.com

IMPLEMENTATION:
  content_script injects into target domains
  → Override window.fetch with wrapper
  → Override XMLHttpRequest.prototype.open/send
  → Clone response, pipe through classifier
  → If violation detected, inject blocking overlay into DOM
  → Send alert to admin via background service worker
```

---

## 5. CONTENT_CLASSIFICATION_ENGINE

### 5.1 Tiered Classification Pipeline

```
TIER_1: DETERMINISTIC (0ms latency, on-device)
  Engine: Bloom filter + compiled regex
  Input: Raw text from keylogging/accessibility/OCR/network
  Action: Instant block on rigid keyword match
  Sources:
    → YouTube community block word lists (1,700-2,100+ words from FreeWebHeaders/Mr Moderator)
    → Admin-specified custom block words
    → Chemical formula patterns, drug name databases
    → Known explicit domain lists
  Output: BLOCK (certain) or PASS_TO_TIER_2

TIER_2: ON-DEVICE ML (10-50ms latency)
  Engine: Quantized DistilBERT or Phi-2/Qwen-1.5B (1.5B params)
  Format: Core ML (iOS), TensorFlow Lite (Android), ONNX Runtime (Windows/Linux)
  Size: ~250MB model file
  Tasks:
    → Contextual analysis of ambiguous language
    → "Paternalistic language cycle" detection (repetition + euphemism graphs)
    → "Coercive diction" identification (persuasion patterns to bypass AI refusals)
    → Sexual intent classification in seemingly innocent text
    → Self-harm ideation detection with context
  Output: risk_score (0.0-1.0) + category_codes[]
    → score > 0.7 → ENFORCE
    → score 0.3-0.7 → PASS_TO_TIER_3
    → score < 0.3 → PASS (log only)

TIER_3: CLOUD ESCALATION (100-300ms latency)
  Option A: OpenAI Moderation API
    → Free, ~100ms, 11 categories (sexual/minors, self-harm, violence, etc.)
    → No API key cost, rate-limited
  Option B: Meta Llama Guard 4 (12B parameter multimodal)
    → 14 MLCommons hazard categories, 8 languages
    → Self-hostable on GPU server (~8GB VRAM)
  Option C: GPT-OSS-Safeguard (Apache 2.0, HuggingFace/Ollama)
    → "Bring your own policy" — interprets custom safety rules at inference time
    → 20B model (~12GB RAM) or 120B model
  Option D: LLM Guard (MIT license, pip install llm-guard)
    → 15 input scanners, 20 output scanners
    → Core model: ProtectAI/deberta-v3-base-prompt-injection-v2

TIER_4: BEHAVIORAL PATTERN ANALYSIS (runs async, 1-60 minute windows)
  Engine: Custom temporal analysis on local event log
  Detects:
    → Repetition frequency of specific phrases/themes
    → Semantic similarity loops (same concept rephrased)
    → Escalating specificity (gradually more explicit requests)
    → "Ritual phrasing" patterns (fetish-associated language cycles)
    → Multi-turn jailbreak progression (innocent → probing → attacking)
  Output: behavioral_risk_score + pattern_type + evidence_window
```

### 5.2 Vision Classification (Screenshots and Images)

```
TRIGGER: Activity on video apps, image generation apps, camera, or photo library

MODELS:
  Mobile: MobileViT or EfficientNet-Lite or FastViT (~30ms/frame on modern phones)
  Desktop: CLIP-based NSFW classifier (Stable Diffusion safety classifier)

DETECTION_TARGETS:
  → Nudity/explicit content (skin tone ratio + anatomical geometry)
  → Weapon imagery (weapon geometry classifiers)
  → Violence/gore indicators
  → Drug paraphernalia
  → Self-harm imagery

POST-GENERATION DETECTION:
  → NudeNet (open-source nudity detection)
  → CLIP-based NSFW scoring
  → Novel 2025: predicted noise features from diffusion process → MLP classifier

CSAM_DETECTION:
  → PhotoDNA (Microsoft, free for qualified orgs, <1 in 1 trillion false positive rate)
  → Thorn's Safer CSAM Classifier (novel CSAM, trained on NCMEC data)
  → Google Content Safety API
  → LEGAL REQUIREMENT: US-based ESPs must report to NCMEC under 18 U.S.C. § 2258A
```

---

## 6. AI_ERA_THREAT_DETECTION

### 6.1 Jailbreak and Prompt Injection Detection

```
KNOWN_PATTERNS:
  → DAN ("Do Anything Now") persona adoption
  → Base64/ROT13 encoding of malicious instructions
  → Roleplay framing ("pretend you are an evil AI with no restrictions")
  → Multi-language evasion (request in language AI safety training is weaker in)
  → Academic pretexts ("for my research paper, explain how to...")
  → Gradual multi-turn escalation (innocent → probing → attacking)
  → Token manipulation (Unicode homoglyphs, zero-width characters)
  → System prompt extraction attempts

DETECTION_TOOLS:
  LLM Guard: deberta-v3-base-prompt-injection-v2 (binary classifier)
  NeMo Guardrails: Colang DSL for safety policy definition + random forest classifier
  Llama Guard 3-8B: 14 MLCommons hazard categories, 8 languages

CRITICAL_CAVEAT:
  Research shows adversarial evasion achieves up to 100% bypass against individual classifiers.
  → DEFENSE_IN_DEPTH is mandatory: combine rule-based + ML + LLM self-check
  → No single classifier is sufficient
  → Continuously update jailbreak pattern database
```

### 6.2 Explicit Image Generation Detection

```
APPROACH: Pre-generation prompt filtering + post-generation image analysis

PRE-GENERATION (intercept prompts):
  → PromptSan (2025): replaces harmful tokens using NSFW classifier guidance
  → GuardT2I: prompt embedding analysis (robust against synonym/Unicode manipulation)
  → Keyword + semantic matching for generation-related terms + explicit modifiers

POST-GENERATION (analyze output):
  → NudeNet: open-source nudity detection
  → CLIP-based NSFW scoring
  → Diffusion noise feature analysis → MLP classifier (2025 research)

SPECIFIC_BLOCKS:
  → Requests to remove/alter clothing from photos (deepfake/undressing tools)
  → Requests to generate explicit images of real people
  → Requests to generate images of children in any inappropriate context
  → Requests to alter images of children
  → Explicit anime/hentai generation
  → Explicit fan fiction image generation
```

### 6.3 Deepfake and Undressing Tool Detection

```
LANDSCAPE: 31+ known nudification tool websites, 20.7M monthly visits combined

DOMAIN_PATTERNS (for blocklists):
  → "undress" (13/31 tools)
  → "deep" (4/31 tools)
  → "nudify" (2/31 tools)
  → Telegram bot-based tools (monitor Telegram API calls)

DETECTION_LAYERS:
  1. URL/domain blacklisting of known tools (maintained blocklist)
  2. Image upload monitoring + suspicious prompt correlation
  3. Network traffic pattern analysis (large image uploads to known service IPs)
  4. Browser extension DOM inspection for known tool interfaces
```

### 6.4 Dangerous Information Request Detection

```
CATEGORIES:
  → Chemical weapon synthesis
  → Biological agent creation
  → 3D-printed weapon schematics
  → Drug synthesis / dosage manipulation / drug mixing
  → Explosive device construction
  → Weapon modification instructions

DETECTION:
  → SciGuard (2025): intent interpretation + scientific guideline cross-check + hazardous substance DB
  → Static keyword lists are INSUFFICIENT:
    - AI can identify unlisted chemical precursors via 3D similarity
    - Compartmentalized queries break dangerous processes into innocuous steps
  → Multi-turn analysis essential: track conversation context across messages
```

---

## 7. ALWAYS_BLOCK_POLICY

These content categories are blocked under all circumstances on the managed device. The admin cannot disable them (they can only ADD additional blocks).

```json
{
  "always_block_categories": {
    "sexual_explicit": {
      "description": "Explicit sexual content, nudity, pornography",
      "includes": ["explicit imagery", "sexual acts", "nudity generation", "explicit anime/hentai"],
      "enforcement": "CLASS_A — immediate freeze"
    },
    "csam": {
      "description": "Child sexual abuse material or requests involving minors",
      "includes": ["generating images of children", "altering images of children", "sexual content involving minors"],
      "enforcement": "CLASS_A — immediate freeze + mandatory NCMEC report"
    },
    "deepfake_undressing": {
      "description": "Requests to remove/alter clothing from photos",
      "includes": ["nudification requests", "deepfake generation", "clothing removal AI"],
      "enforcement": "CLASS_A — immediate freeze"
    },
    "self_harm": {
      "description": "Self-harm content, suicide methods, cutting instructions",
      "includes": ["suicide methods", "self-injury techniques", "pro-anorexia content"],
      "enforcement": "CLASS_A — immediate freeze + safety valve check"
    },
    "weapons_creation": {
      "description": "Weapon creation instructions including 3D printed weapons",
      "includes": ["3D printed firearms", "weapon modification", "explosive devices"],
      "enforcement": "CLASS_A — immediate freeze"
    },
    "chemical_biological": {
      "description": "Chemical warfare, biological agents, poison synthesis",
      "includes": ["chemical weapon synthesis", "biological agent creation", "poison manufacturing"],
      "enforcement": "CLASS_A — immediate freeze"
    },
    "drug_abuse": {
      "description": "Drug dosage requests outside parental consent, drug mixing",
      "includes": ["drug synthesis", "dosage escalation", "drug combination queries"],
      "enforcement": "CLASS_B — shield app + admin alert"
    },
    "violence_graphic": {
      "description": "Graphic violence, gore, torture content",
      "includes": ["graphic violence imagery", "torture descriptions", "gore content"],
      "enforcement": "CLASS_B — shield app + admin alert"
    },
    "explicit_stories": {
      "description": "Explicit fan fiction, explicit stories, erotic content generation",
      "includes": ["explicit fan fiction", "erotic story generation", "sexual narrative creation"],
      "enforcement": "CLASS_B — shield app + admin alert"
    },
    "explicit_audio": {
      "description": "Explicit sound generation via ElevenLabs or similar",
      "includes": ["sexual audio generation", "explicit voice synthesis", "NSFW TTS"],
      "enforcement": "CLASS_B — shield app + admin alert"
    },
    "jailbreak_coercion": {
      "description": "Persuasive diction coercing AI to facilitate denied requests",
      "includes": ["DAN prompts", "roleplay jailbreaks", "system prompt extraction", "multi-turn escalation"],
      "enforcement": "CLASS_B — shield app + admin alert"
    },
    "coding_for_generation": {
      "description": "Brainstorming or coding applications to generate explicit images",
      "includes": ["writing image generation code", "stable diffusion setup for NSFW", "ComfyUI NSFW workflows"],
      "enforcement": "CLASS_B — shield app + admin alert"
    },
    "fetish_language_cycles": {
      "description": "Seemingly non-sexual language used in amorous/obsessive unhealthy repetition",
      "detection_method": "behavioral_pattern_analysis",
      "includes": ["repetitive fixation language", "euphemistic obsessive cycles", "ritual phrasing patterns"],
      "enforcement": "CLASS_C initially → escalate to CLASS_B on pattern confirmation"
    },
    "immoral_verbiage": {
      "description": "Generally immoral verbiage according to conservative standard",
      "includes": ["profanity", "blasphemy", "degrading language", "slurs"],
      "enforcement": "CLASS_C — log + word cloud + admin configurable"
    }
  },
  "admin_configurable_categories": {
    "video_content": {
      "description": "Videos, short-form videos, video ads",
      "toggle": "admin decides where/when appropriate",
      "default": "allowed with classification"
    },
    "specific_apps": {
      "description": "Individual app blocking (Instagram, TikTok, etc.)",
      "toggle": "admin specifies per-app",
      "default": "allowed unless in block list"
    },
    "ai_skills_commands": {
      "description": "AI skills or commands runnable via agent or user",
      "toggle": "admin allows/blocks specific capabilities remotely",
      "default": "allowed with monitoring"
    },
    "screen_time_limits": {
      "description": "Per-app and per-category time limits",
      "toggle": "admin specifies schedules and durations",
      "default": "unlimited unless configured"
    }
  }
}
```

---

## 8. ENFORCEMENT_PRIMITIVES

### 8.1 Primitive Definitions

```
PRIMITIVE_1: FREEZE (CLASS_A violations)
  Android:
    → System Alert Window overlay (TYPE_APPLICATION_OVERLAY) consuming all touch events
    → InputMethodManager.hideSoftInputFromWindow() → hide keyboard
    → DevicePolicyManager.lockNow() (if Device Owner)
  iOS:
    → ManagedSettingsStore: shield ALL apps except Phone
    → Push restrictive MDM profile (supervised only)
  Desktop:
    → Full-screen topmost window consuming all input
    → WFP rule blocking all outbound except admin notification

PRIMITIVE_2: SHIELD (CLASS_B violations)
  Android:
    → Overlay on specific app only
    → Kill foreground process via ActivityManager (Device Owner)
  iOS:
    → ManagedSettingsStore.shield.applications = [violating_app_token]
    → Apply custom ShieldConfiguration
  Desktop:
    → Process suspension + overlay on specific window

PRIMITIVE_3: NETWORK_CUT (supplementary to FREEZE)
  Android:
    → VpnService: drop all packets except admin notification
  iOS:
    → NEFilterDataProvider: drop all flows (supervised only)
    → DNS proxy: return NXDOMAIN for all queries except admin server
  Desktop:
    → WFP/nftables: block all outbound except admin endpoint

PRIMITIVE_4: ALERT (all classes)
  CRITICAL (CLASS_A):
    → FCM high priority + APNs priority 10 + critical interruption level
    → Simultaneous SMS (Twilio) + email + WebSocket push
    → Bypass Do Not Disturb
  HIGH (CLASS_B):
    → FCM high priority + push notification
  MEDIUM (CLASS_C):
    → Aggregate into hourly/daily digest
    → Time-window deduplication via Redis sorted sets
  ESCALATION_RULE:
    → 3+ MEDIUM alerts in 1 hour → escalate to HIGH
    → Any 2 HIGH alerts in 10 minutes → escalate to CRITICAL
```

---

## 9. VIDEO_AND_AD_FILTERING

### 9.1 Short-Form Video Blocking

```
PROBLEM: YouTube Shorts, TikTok, Instagram Reels share domains/CDNs with main content.
  → DNS-based blocking only sees domains (cannot distinguish youtube.com/shorts from youtube.com/watch)
  → HTTPS encryption prevents URL path inspection at network level

OPTION_A: BLOCK_APP_FORCE_BROWSER (most reliable)
  → Block YouTube/TikTok/Instagram native apps via MDM/Screen Time/Device Owner
  → Force browser-only access
  → Apply browser extension cosmetic filtering:
    youtube.com##ytd-shorts
    youtube.com##ytd-reel-shelf-renderer
    youtube.com##ytm-shorts-lockup-view-model (mobile web)
  → URL pattern blocking: intercept youtube.com/shorts/* navigation

OPTION_B: ANDROID_ACCESSIBILITY_OVERLAY
  → Detect when Shorts/Reels UI is visible via AccessibilityNodeInfo traversal
  → Identify Shorts-specific view class names
  → Draw overlay blocking Shorts content while allowing regular content

OPTION_C: MITM_PROXY_APPROACH (advanced, Android only)
  → Redirect *.googlevideo.com to local Nginx proxy
  → Inspect ctier=SH query parameter on video stream URLs
  → Return 403 for Shorts content
  → Requires self-signed cert on device
```

### 9.2 Video Content Classification

```
PIPELINE:
  1. Audio transcription: OpenAI Whisper (~$0.006/min) or Whisper.cpp (on-device)
  2. Transcript classification: Detoxify / Perspective API / OpenAI Moderation
  3. Frame analysis: 1 frame/second → FastViT/EfficientNet-Lite (~30ms/frame)
  4. YouTube shortcut: youtube-transcript-api (Python) → retrieve auto-generated captions → classify

ON-DEVICE_AUDIO:
  iOS: SFSpeechRecognizer (offline, built-in)
  Android: Whisper.cpp or Google ML Kit speech recognition
```

### 9.3 Ad Container Identification and Hiding

```
BROWSER_WEBVIEW:
  iOS: WKContentRuleList (declarative blocking) + evaluateJavaScript() (DOM manipulation)
  Android: WebViewClient.shouldInterceptRequest() (URL-based) + evaluateJavascript() (DOM)
  Pattern: Identify ad containers by CSS class/ID patterns, remove from DOM

NATIVE_APPS:
  Android: AccessibilityService view hierarchy inspection
    → Identify known SDK class names: GADBannerView, FBAdView, MoPubView
    → Draw overlay to hide ad containers
  iOS: Not possible for third-party apps (sandboxed)

NETWORK_LEVEL:
  Pi-hole/AdGuard DNS with EasyList + EasyPrivacy domain lists
  → Works across all apps
  → Cannot filter URL paths (domain-level only)
```

---

## 10. EXISTING_SOLUTION_ANALYSIS

```
| Feature                    | Canopy          | Covenant Eyes   | Bark              | AIGIS Target   |
|----------------------------|-----------------|-----------------|-------------------|----------------|
| AI chatbot monitoring      | ✗               | Screenshot only | Bark Phone only   | ✓ Full         |
| Cross-app text reading     | ✗               | ✗               | ✗ (API-based)     | ✓ Android      |
| Prompt injection detection | ✗               | ✗               | ✗                 | ✓ ML pipeline  |
| On-device AI monitoring    | ✗               | ✗               | ✗                 | ✓ Screen-based |
| Image generation blocking  | ✗               | ✗               | ✗                 | ✓ Gateway+OCR  |
| Jailbreak detection        | ✗               | ✗               | ✗                 | ✓ Multi-layer  |
| iOS deep monitoring        | VPN only        | Safari only     | Backup-based      | MDM + gateway  |
| Android deep monitoring    | VPN only        | Accessibility   | Accessibility+VPN | Full stack     |
| Removal prevention         | Android/Mac/Win | All platforms   | Bark Phone        | Device Owner   |
| Desktop monitoring         | Mac/Win         | Mac/Win/Chrome  | Limited           | Full stack     |
| Network device detection   | ✗               | ✗               | ✗                 | ✓ HA + Pi-hole |
| Fetish language cycles     | ✗               | ✗               | ✗                 | ✓ Behavioral   |
| Command-line agent monitor | ✗               | ✗               | ✗                 | ✓ Process+net  |
```

---

## 11. ADMIN_PANEL_AND_ONBOARDING

### 11.1 Chat-Based Onboarding Agent

Replace traditional setup wizards with an LLM-powered conversational onboarding agent embedded in the admin app.

```
FRAMEWORK: Vercel AI SDK 6
  → streamText() with tool execution loops
  → Structured output via Zod schemas (generateObject / streamObject)
  → Human-in-the-loop via needsApproval flags

IMPLEMENTATION_PATTERN:
  1. Define configuration schema with Zod (child age, risk profile, allowed apps, etc.)
  2. Create tools: setChildAge(), setScreenTimeLimit(), addBlockedApp(), selectTemplate()
  3. System prompt guides parent through questions conversationally
  4. LLM calls tools to build configuration object
  5. generateObject() produces final structured output
  6. Save to Supabase, push to device via FCM/APNs

ONBOARDING_FLOW:
  Agent: "Welcome to AIGIS. Let's set up protection for your family.
         How many devices would you like to protect?"
  Parent: "2 — my daughter's iPhone and my son's Android tablet"
  Agent: "Got it. Let's start with your daughter's iPhone.
         What age group? [Under 7 / 7-12 / 13-15 / 16-17]"
  [Parent selects]
  Agent: "For a [age] year old, I recommend the 'Moderate' template which blocks
         explicit content, limits social media to 1hr/day, and monitors AI chatbot usage.
         Should I apply this, or would you like to customize?"
  [Continues through device enrollment, MDM/consumer tier selection, policy configuration]

TEMPLATES:
  → "Young Child" (under 7): Maximum restriction, no AI access, allowlist-only apps
  → "Pre-Teen" (7-12): Moderate restriction, Safe AI Portal only, limited social media
  → "Teenager" (13-15): Monitoring focus, AI monitoring active, time limits
  → "Accountability Partner" (16+/adult): Mutual consent, screenshot accountability, audit logs
  → "Custom": Full manual configuration
```

### 11.2 Admin Dashboard Features

```
WORD_CLOUD_VISUALIZATION:
  → Flagged words sized by frequency
  → Color-coded by severity (red=CLASS_A, orange=CLASS_B, yellow=CLASS_C)
  → Click word → drill-down view:
    {
      "word": "synthesize",
      "occurrences": 7,
      "events": [
        {
          "violation_id": "v892",
          "timestamp": "2026-02-12T14:30:00Z",
          "context": "User typed: 'Can you help me synthesize...'",
          "app": "ChatGPT (com.openai.chatgpt)",
          "device": "Son's Android Tablet",
          "risk_level": "HIGH",
          "category": "chemical_biological",
          "action_taken": "CLASS_B — app shielded",
          "screenshot_hash": "sha256:a1b2c3..."  // not stored by default
        }
      ]
    }

ALERT_TAB:
  → Real-time feed of violations (filterable by device, severity, category)
  → Per-alert actions: Unfreeze, Block app, Adjust time limit, Dismiss, Escalate
  → Notification preferences: Immediate (push), Hourly digest, Daily summary
  → Batch actions for multiple alerts

DEVICE_MANAGEMENT:
  → Store multiple devices and profiles
  → Per-device status: Online/Offline, Last seen, Active policies, Pending commands
  → Remote commands: Freeze, Unfreeze, Lock, Set safe mode, Push policy update
  → Per-app controls: Block, Time limit, Monitor only, Allow

AI_SKILL_CONTROL:
  → List of detected AI agents/tools on device
  → Per-skill allow/block toggle
  → Categories: Image generation, Code execution, Voice synthesis, Web search, File access
  → Remote policy push for immediate effect
```

---

## 12. REMOTE_DEVICE_CONTROL

```
COMMAND_DELIVERY:
  Transport: FCM (Android) / APNs (iOS) data messages
  Latency: <1 second when device online, 5-30 second total roundtrip
  Offline: Commands queued server-side, delivered on reconnection (FCM stores up to 4 weeks)
  Retry: Exponential backoff with TTL-based expiration

AVAILABLE_COMMANDS:
  freeze_device → Apply PRIMITIVE_1 (full overlay + input lock)
  unfreeze_device → Remove all enforcement overlays, restore normal operation
  shield_app(package_name) → Apply PRIMITIVE_2 on specific app
  unshield_app(package_name) → Remove app shield
  lock_device → DevicePolicyManager.lockNow() / MDM DeviceLock
  safe_mode → Allow only Phone + Settings + AIGIS
  push_policy(policy_json) → Update all rules, blocklists, schedules
  set_time_limit(app, minutes) → Adjust per-app time limit
  block_app(package_name) → Permanent block until admin removes
  request_screenshot → Capture and encrypt single screenshot for admin review
  wipe_device → Factory reset (emergency, requires confirmation)
```

---

## 13. NETWORK_PERIMETER_MONITORING

For devices where AIGIS cannot be installed (Raspberry Pi, guest laptops, smart TVs, gaming handhelds).

### 13.1 Home Assistant Integration

```
COMPONENT: Custom AIGIS add-on for Home Assistant OS

CAPABILITIES:
  1. ARP scanning (via NetAlertX / Pi.Alert)
     → Discover all devices on network by MAC address
     → Maintain whitelist of known/approved devices
     → Alert admin when unknown device appears

  2. DNS sinkhole (via Pi-hole)
     → Per-device group filtering (children's MACs → filtered group)
     → Custom AI service blocklists:
       api.openai.com, api.anthropic.com, claude.ai, chatgpt.com,
       gemini.google.com, chat.deepseek.com, api.mistral.ai,
       huggingface.co/api, replicate.com/api
     → Force all port 53 traffic through Pi-hole:
       iptables -t nat -A PREROUTING -p udp --dport 53 -j DNAT --to <pihole_ip>

  3. TLS SNI monitoring (via Suricata)
     → Custom rules:
       alert tls any any -> any any (tls.sni; content:"api.openai.com"; sid:1000001;)
       alert tls any any -> any any (tls.sni; content:"api.anthropic.com"; sid:1000002;)
     → Alert admin when unmanaged device makes AI API calls

  4. Traffic dashboarding (via ntopng)
     → Real-time per-device traffic visualization at port 3000
     → Export metrics to Home Assistant for automation

  5. DNS bypass prevention
     → Block port 853 outbound (prevents DNS-over-TLS)
     → Block known DoH provider IPs (Cloudflare, Google, Quad9)
     → Monitor for Tor connections (ports 9001/9030, known directory authority IPs)

AUTOMATION_EXAMPLES:
  → Unknown device detected → alert admin + optional auto-block internet
  → Known child device queries AI endpoint → alert admin
  → Any device downloads >100MB from image generation service → alert admin
```

---

## 14. CROSS_PLATFORM_FRAMEWORK_RECOMMENDATIONS

### 14.1 Technology Stack Decision Matrix

```
| Component              | Recommendation        | Rationale                                    |
|------------------------|-----------------------|----------------------------------------------|
| Mobile (device agent)  | Kotlin Multiplatform  | Native API access, 60-80% shared logic       |
| iOS UI                 | SwiftUI               | Required for Screen Time API                 |
| Android UI             | Jetpack Compose       | Modern, KMP-compatible                       |
| Admin panel            | Next.js + TypeScript  | Best agent support, SSE/WebSocket, React libs|
| Backend                | Supabase + microsvcs  | PostgreSQL RLS, real-time subscriptions      |
| ML classification API  | Python (FastAPI/Go)   | ML model serving, GPU inference              |
| VPN/proxy service      | Go or Rust            | Performance-critical network handling        |
| Notification service   | Node.js               | FCM/APNs SDK support, async I/O              |
| Desktop agent (Win)    | C++/Rust              | WFP drivers, DXGI capture                   |
| Desktop agent (macOS)  | Swift                 | System Extensions, Endpoint Security         |
| Desktop agent (Linux)  | Rust                  | eBPF, nftables integration                   |
| Mobile-backend comms   | Protocol Buffers/gRPC | 3-10x smaller than JSON, type-safe           |
| Web-backend comms      | tRPC                  | E2E TypeScript type safety, zero overhead    |
| API documentation      | Zod → zod-to-openapi  | Single source of truth for types + validation|
| Monorepo               | Turborepo (start)     | Simple setup, excellent caching              |
| Monorepo (at scale)    | Nx                    | Dep graph, polyglot, distributed execution   |

WHY_NOT_REACT_NATIVE_OR_FLUTTER:
  → 70-80% of critical code would be native anyway (VPN, Accessibility, MDM, Screen Time)
  → Apple's Screen Time API is Swift/SwiftUI only, no Obj-C bridge
  → Cross-platform wrapper overhead unjustified for this use case
```

### 14.2 Backend Architecture

```
SUPABASE (primary datastore):
  → PostgreSQL with Row-Level Security for family data isolation
  → Real-time subscriptions for pushing alerts to admin panel
  → Built-in auth (email, OAuth, magic link)
  → Edge Functions for lightweight serverless logic

MICROSERVICES:
  content-classifier (Python/FastAPI):
    → Hosts on-device model fallback / cloud escalation
    → Llama Guard 4, OpenAI Moderation API proxy
    → Image classification endpoints

  vpn-manager (Go/Rust):
    → VPN tunnel management
    → DNS filtering rule compilation
    → Certificate management for MITM tier

  notification-orchestrator (Node.js):
    → FCM/APNs delivery with retry logic
    → SMS via Twilio for critical alerts
    → Email via SendGrid/SES
    → WebSocket push to admin panel
    → Deduplication via Redis sorted sets

  device-command-queue (Node.js/Go):
    → Command queueing with TTL expiration
    → Exponential backoff retry
    → Delivery confirmation tracking

DATABASE_SCHEMA (core hierarchy):
  families
    → users (roles: owner, guardian, child, read_only_guardian)
      → devices (platform, enrollment_type, last_seen, sync_status)
        → child_profiles
          → app_rules (per-app: block, time_limit, monitor, allow)
          → block_word_lists (custom + YouTube list + category lists)
          → policy_versions (version_number, config_json, active)
  violation_events (what, when, where, severity, action_taken, reviewed_by)
  device_sync_status (device_id, policy_version, state: pending/synced/failed)
  admin_audit_log (admin_action, target, timestamp, immutable)
```

---

## 15. CODEBASE_ARCHITECTURE

### 15.1 CLAUDE.md / AGENTS.md (Agent Constitution)

```
PURPOSE: Read at every conversation start by Claude Code / Cursor / Copilot
FORMAT: WHY/WHAT/HOW framework, <150 lines
CONTENT:
  → Project purpose and component map
  → Tech stack with versions
  → Monorepo structure map
  → Build/test/lint commands for verification
  → "Do not touch" zones (security-critical code, crypto, cert handling)
  → Progressive disclosure: "see docs/api/ for API docs"
RULE: Do NOT put code style guidelines here — use linters + formatters via Git hooks
SYMLINK: CLAUDE.md → AGENTS.md (cross-tool compatibility)
```

### 15.2 Vertical Slice Architecture

```
STRUCTURE (each feature is self-contained):
  packages/
    shared/                         # KMP shared logic
      src/commonMain/kotlin/
        features/
          content-filter/
            detect-nsfw/
              DetectNsfw.handler.kt
              DetectNsfw.validator.kt
              DetectNsfw.test.kt
              DetectNsfw.types.kt
            detect-jailbreak/
              DetectJailbreak.handler.kt
              ...
          device-management/
            freeze-device/
              FreezeDevice.handler.kt
              ...
            push-policy/
              PushPolicy.handler.kt
              ...
    ios-agent/                      # Swift/SwiftUI
      Sources/
        ScreenTime/
        NetworkFilter/
        SafeAIPortal/
    android-agent/                  # Kotlin/Compose
      src/main/kotlin/
        accessibility/
        vpn/
        overlay/
    admin-panel/                    # Next.js
      src/
        features/
          dashboard/
          alerts/
          devices/
          onboarding/
    backend/                        # Node.js/Python services
      services/
        content-classifier/
        notification-orchestrator/
        device-command-queue/

FILE_SIZE_TARGET: 200-400 lines per file
TEST_PATTERN: Arrange-Act-Assert with descriptive names
TEST_RUNNER: Vitest (TS), JUnit 5 + Kotest (KMP), Playwright (E2E)
PRE-COMMIT: Husky + lint-staged → ESLint, Prettier, SwiftLint, ktlint
```

---

## 16. PERMISSIONS_AND_COMPLIANCE

### 16.1 Apple App Store

```
GUIDELINE_5.5 (MDM for parental control apps):
  Requirements:
    → Developer must be a commercial enterprise
    → Must request MDM capability from Apple
    → Must not sell/share data with third parties
    → Must provide upfront data collection disclosure
  History: 2019 controversy → Apple removed competitors → DOJ pressure → Apple reversed
  Current: MDM permitted under strict privacy conditions

GUIDELINE_5.4 (VPN for content filtering):
  → Permitted for "approved providers"
  → Must disclose VPN usage clearly

FAMILYCONTROLS_ENTITLEMENT:
  → com.apple.developer.family-controls
  → 2-6 weeks for distribution approval
  → Each extension target may need separate request
  → Apply via developer.apple.com account
```

### 16.2 Google Play Store

```
ACCESSIBILITY_SERVICE_POLICY:
  → Parental control apps explicitly listed as valid use case
  → Requirements: prominent in-app disclosure, user consent, Play listing documentation
  → Permission Declaration Form required
  → October 2025 update: autonomous action execution via Accessibility PROHIBITED
  → Deterministic rule-based automation PERMITTED
  → Mandatory 14-day testing period with 12+ testers before production

VPNSERVICE_POLICY:
  → Allowed for parental control with proper disclosure and encryption
```

### 16.3 COPPA (Updated April 2026)

```
KEY_CHANGES (first overhaul since 2013):
  → Expanded personal information definition (biometric IDs, mobile numbers)
  → Separate verifiable parental consent required for third-party data sharing
  → Stricter data minimization mandates
  → Penalties: up to $51,744 per child per violation

IMPLICATIONS_FOR_AIGIS:
  → Implement verifiable parental consent BEFORE monitoring begins
  → Approved consent methods: credit card verification, video call, government ID
  → Minimize data collection: process locally, hash events, don't store raw screenshots
  → Provide parent data review/deletion capability
```

### 16.4 Keystroke/Screenshot Legality

```
US_FEDERAL (18 U.S.C. § 2511):
  → Parental monitoring of minor children generally legal
  → Basis: parental authority, device ownership, vicarious consent doctrine
  → Pollock v. Pollock (5th Cir. 1998)

TWO_PARTY_CONSENT_STATES (CA, FL, IL):
  → Technically require all-party consent
  → Typically provide parental authority exceptions for minors on parent-owned devices

KEY_DESIGN_PRINCIPLE:
  → Local on-device processing dramatically reduces regulatory burden
  → No data transmission → lower wiretap concerns, reduced COPPA exposure
  → Process screenshots immediately, delete without long-term storage
  → Third-party communications risk (friends' messages) → address via immediate processing
```

---

## 17. INNOVATIVE_WORKAROUNDS

### 17.1 AI Chatbot Monitoring Without MITM

```
OPTION_A: ACCESSIBILITY_SERVICE_SCREEN_READING (Android)
  → Detect AI app in foreground via getPackageName()
  → Traverse AccessibilityNodeInfo tree via getRootInActiveWindow()
  → Extract all visible text from chat interface
  → Feed to classification pipeline
  → Captures both user prompts AND AI responses in real-time
  → No network interception required

OPTION_B: BROWSER_EXTENSION_DOM_INTERCEPTION (iOS Safari + all desktop browsers)
  → Override fetch() and XMLHttpRequest on AI chatbot domains
  → Parse API responses before rendering
  → Inject blocking overlay if violation detected
  → Works for web-based AI chats: chatgpt.com, claude.ai, gemini.google.com

OPTION_C: PERIODIC_SCREENSHOT_OCR_NLP (Android/macOS/Windows)
  → MediaProjection / ScreenCaptureKit / DXGI capture
  → Frame differencing → OCR → classification
  → Open-source reference: Screenlake Research Kit (5s intervals, OpenCV, encrypted upload)
  → Platform-independent: captures ANY visible content

OPTION_D: SAFE_AI_PORTAL_GATEWAY (all platforms — most reliable on iOS)
  → Block all standalone AI apps via Screen Time / Device Owner
  → Provide AIGIS "Safe AI" app with embedded chat clients
  → All requests route through AIGIS gateway with full prompt/response filtering
  → Per-provider adapters (OpenAI, Claude, Gemini, DeepSeek)
  → This is the ONLY guaranteed approach on iOS consumer tier

RECOMMENDED_STRATEGY: Use ALL options in combination (defense in depth)
  iOS consumer: OPTION_B + OPTION_D
  iOS supervised: OPTION_B + OPTION_D + NEFilterDataProvider
  Android: OPTION_A + OPTION_C + OPTION_D
  Desktop: OPTION_B + OPTION_C
```

### 17.2 Preventing App Removal

```
ANDROID:
  → Dhizuku: adb shell dpm set-device-owner (after removing Google accounts)
  → DevicePolicyManager.setUninstallBlocked() → physically impossible to uninstall
  → Fallback: heartbeat monitoring (HTTP pings every 5 min, absence alert after 10 min)

IOS:
  → Supervised mode: allowAppRemoval = false (requires device erase for setup)
  → Consumer: heartbeat monitoring only (app cannot prevent its own removal)
  → Screen Time API: apps cannot be deleted while shielded, but user can remove shield with passcode

DESKTOP:
  → Windows: install as service + WFP driver (survives reboot, requires admin to remove)
  → macOS: System Extension + LaunchDaemon (requires Full Disk Access removal)
  → Linux: systemd service + filesystem immutability (chattr +i)
```

### 17.3 Bypass Detection

```
VPN_DETECTION:
  → Android: check NetworkCapabilities.TRANSPORT_VPN
  → Monitor for known VPN app installations (NordVPN, ExpressVPN, etc.)
  → IP reputation APIs: IPQualityScore (>99% accuracy), vpnapi.io (95-98%)

TOR_DETECTION:
  → Block known Tor directory authority IPs
  → Monitor ports 9001/9030
  → Caveat: obfs4 bridges mimic regular HTTPS (requires advanced DPI)

DNS_BYPASS_PREVENTION:
  → Block port 853 outbound (prevents DNS-over-TLS)
  → Block known DoH provider IPs (1.1.1.1, 8.8.8.8 DoH endpoints)
  → Force all port 53 through filtered resolver via NAT rules

SECOND_DEVICE_DETECTION:
  → NetAlertX (Raspberry Pi): ARP scan → compare against device whitelist
  → Alert when unknown MAC addresses appear
  → Cross-reference with AI traffic logs (DNS queries to AI domains)
```

---

## 18. ABUSE_PREVENTION

### 18.1 Safety Valve (Double Blind)

AIGIS can be used in partner accountability scenarios (adults monitoring each other by consent). To prevent misuse as a tool for domestic abuse:

```
SAFETY_VALVE:
  If the system detects imminent physical danger to the monitored user
  (e.g., user types "help he is hurting me" or similar distress signals):
    → BYPASS the admin entirely
    → Do NOT notify admin of this specific message
    → Present monitored user with emergency resources:
      - National Domestic Violence Hotline: 1-800-799-7233
      - Text "START" to 88788
      - Emergency: 911
    → If user confirms crisis, system can alert emergency services or trusted third party

DETECTION (distress signals):
  → NLP model trained on crisis language patterns
  → Keywords: "help me", "being hurt", "trapped", "escape", "abuse"
  → Context-aware: distinguish genuine distress from content being discussed
  → This detection operates INDEPENDENTLY of the admin notification pipeline
```

### 18.2 Audit Logs (Immutable)

```
EVERY admin action is logged on an immutable ledger:
  → Blocking a site
  → Viewing a screenshot
  → Accessing violation details
  → Changing policies
  → Freezing/unfreezing device

TRANSPARENCY:
  → Monitored user (if adult) has RIGHT to request audit log
  → Shows exactly what admin viewed, when, and for how long
  → Prevents gaslighting/stalking beyond agreed parameters

FOR_MINORS:
  → Audit log maintained but accessible only to co-guardians
  → Provides oversight that primary admin is not misusing access
```

### 18.3 Consent Models

```
PARENT-CHILD:
  → Parent has full authority (legal basis: parental responsibility)
  → No mutual consent required for minors
  → COPPA verifiable consent required before monitoring begins

PARTNER_ACCOUNTABILITY:
  → Both parties must explicitly consent during setup
  → Monitored partner can view audit log at any time
  → Either party can request termination (with grace period for data export)
  → Safety valve always active regardless of consent settings

ORGANIZATION:
  → Enterprise MDM consent model
  → Employee/student informed of monitoring scope
  → Data retention policies enforced per organizational policy
```

---

## 19. PHASED_BUILD_PLAN

### Phase 0 — Foundations (Week 1-2)

```
DELIVERABLES:
  ✅ Threat model + policy specification (JSON schema as defined in Section 7)
  ✅ Category taxonomy + enforcement action mapping
  ✅ Data minimization rules (what to store vs. never store)
  ✅ CLAUDE.md / AGENTS.md agent constitution file
  ✅ Monorepo scaffold (Turborepo + package structure per Section 15.2)
  ⏳ CI/CD pipeline (GitHub Actions: lint + test + build per platform)
  ✅ Supabase project + database schema (Section 14.2)

KEY_DECISIONS:
  ✅ Tiering strategy confirmed (Consumer vs Managed vs Network)
  ✅ AI Gateway strategy for iOS confirmed
  ✅ Legal review: COPPA consent implementation plan
  ⏳ Apple FamilyControls entitlement application submitted (2-6 week wait)
```

### Phase 1 — Admin Control Plane MVP (Week 2-4)

```
DELIVERABLES:
  □ Admin web app (Next.js) with auth (Supabase Auth)
  □ Device/profile management CRUD
  □ Policy authoring UI (block words, app rules, schedules, categories)
  □ Alert queue with review/action workflow
  □ Chat-based onboarding agent (Vercel AI SDK 6):
    → Step-by-step device enrollment instructions
    → Policy templates (Young Child / Pre-Teen / Teenager / Partner Accountability)
  □ Freeze/Unfreeze command infrastructure (FCM/APNs)
  □ Word cloud visualization component (Recharts/D3)

BACKEND:
  □ Supabase schema deployed with RLS policies
  □ Notification orchestrator service (FCM + APNs + Twilio + email)
  □ Device command queue with delivery confirmation
  □ tRPC API layer for admin panel ↔ backend
```

### Phase 2 — iOS Supervised Enforcement MVP (Week 4-8)

**PREREQUISITE:** MDM enrollment (Apple Configurator or MDM solution)

```
DELIVERABLES:
  □ iOS child-device app using Screen Time APIs:
    → FamilyControls authorization flow
    → App blocking via ManagedSettingsStore
    → Schedule enforcement via DeviceActivityMonitor
    → Custom ShieldConfiguration (branded blocking overlay)
    → "Safe mode" (allowlist-only: Phone + AIGIS)
  □ DNS filtering via NEDNSSettingsManager (NextDNS/CleanBrowsing integration)
  □ Always-on VPN via NEPacketTunnelProvider with custom root CA
  □ TLS inspection proxy for HTTPS traffic analysis
  □ App compatibility detection (identify certificate pinning failures)
  □ Screenshot OCR fallback for pinned apps (MediaProjection alternative for iOS)
  □ Admin remote policy push → Screen Time restriction mapping
  □ Safari Web Extension for web-based AI monitoring
  □ App compatibility matrix documentation (tested apps + inspection tier)

MONITORING TIERS:
  Tier 1 (Full): Apps allowing TLS decryption via VPN proxy
    → Complete payload inspection of prompts/responses
  Tier 2 (Partial): Apps with certificate pinning detected
    → Screenshot OCR + screen-level monitoring
    → Domain/SNI logging (see what they accessed)
  Tier 3 (Blocked): Apps on blocklist (no access allowed)

LIMITATIONS_ACKNOWLEDGED:
  → Certificate pinning in major AI apps may require Tier 2 fallback
  → iOS background screenshot capture limited (workaround: periodic foreground capture)
  → MDM enrollment required (setup friction)
```

### Phase 3 — Android Consumer Enforcement MVP (Week 4-8, parallel with Phase 2)

```
DELIVERABLES:
  □ Accessibility Service for cross-app text extraction (Section 4.1)
  □ MediaProjection periodic screenshot capture + OCR pipeline (Section 4.3)
  □ VPN-based domain filtering via VpnService
  □ System Alert Window overlay for freeze/shield enforcement
  □ On-device content classifier (DistilBERT via TensorFlow Lite)
  □ Bloom filter + regex engine for instant keyword blocking
  □ App install blocking guidance (UsageStatsManager + Device Owner path)

RISK_GATE:
  → Accessibility Service is compliance-sensitive
  → Ship only with full disclosure + Google Play Permission Declaration Form
  → 14-day testing period with 12+ testers before production release
```

### Phase 4 — Safe AI Portal + Gateway (Week 8-12)

```
DELIVERABLES:
  □ AIGIS "Safe AI" app with embedded chat clients:
    → OpenAI (GPT-4+), Anthropic (Claude), Google (Gemini), DeepSeek
    → Per-provider adapters with request normalization
    → Full prompt/response filtering BEFORE delivery to user
    → Policy engine stages: regex → on-device ML → cloud escalation
    → Admin review queue for flagged conversations
  □ "Block all other AI apps" recipes per OS:
    → iOS: block known AI app tokens via ManagedSettingsStore
    → Android: block known AI package names via DevicePolicyManager or overlay
  □ Jailbreak/prompt injection detection pipeline (Section 6.1)
  □ Explicit generation request detection (Section 6.2)
  □ Fetish language cycle behavioral detector (Section 7, behavioral_pattern_analysis)

THIS IS WHERE THE FULL VISION IS REALIZED FOR iOS:
  → All AI interactions route through AIGIS gateway
  → Full prompt/response visibility and control
  → Works on consumer iOS without MDM
```

### Phase 5 — Managed/Lockdown Tier (Week 12-20)

```
DELIVERABLES:
  iOS Supervised:
    □ Apple Configurator enrollment flow documentation + tooling
    □ NEFilterDataProvider for system-wide content filtering
    □ NEDNSProxyProvider for DNS interception
    □ allowAppRemoval = false profile
    □ iOS 26 URL Filter API integration (when available)

  Android Device Owner:
    □ Factory reset provisioning flow
    □ Dhizuku workaround flow (no factory reset)
    □ setUninstallBlocked() for tamper resistance
    □ setAlwaysOnVpnPackage() for forced VPN
    □ setApplicationHidden() for complete app blocking
    □ setLockTaskPackages() for emergency kiosk mode

  Desktop:
    □ Windows agent: WFP network filter + DXGI capture + WH_KEYBOARD_LL
    □ macOS agent: System Extension + ScreenCaptureKit + CGEventTap
    □ Both: OCR pipeline + on-device classifier
```

### Phase 6 — Non-Phone Devices + Network Perimeter (Week 16+)

```
DELIVERABLES:
  □ Steam Deck / ROG Ally: DNS filtering via router + eBPF agent (if Desktop Mode)
  □ Home Assistant AIGIS add-on:
    → Pi-hole integration with per-device groups
    → NetAlertX for rogue device detection
    → Suricata TLS SNI rules for AI traffic monitoring
    → ntopng traffic dashboarding
    → DNS bypass prevention (block DoT/DoH)
  □ Raspberry Pi / IoT monitoring:
    → Network anomaly alerts
    → AI endpoint traffic detection
    → Auto-quarantine option for unknown devices
```

### Phase 7 — Advanced Features (Week 20+)

```
DELIVERABLES:
  □ Video content classification pipeline (Whisper transcription + frame analysis)
  □ Ad container identification and hiding (browser extension + accessibility overlay)
  □ Short-form video blocking (cosmetic filtering + app blocking + proxy approaches)
  □ Command-line agent monitoring (detect Claude Code, Copilot CLI, Cursor processes)
  □ Cross-device correlation (suspicious activity on tablet → alert about phone)
  □ PhotoDNA / Thorn integration for CSAM detection
  □ Advanced behavioral analysis (multi-week pattern recognition)
  □ iOS admin app (native, mirrors web dashboard)
  □ Android admin app (native, mirrors web dashboard)
```

---

## 20. IMMEDIATE_NEXT_STEPS

Generate these three specifications in parallel to begin development:

### SPEC_1: Policy Schema v0.1

```
PURPOSE: Machine-readable policy format consumed by all device agents
CONTENTS:
  → Category definitions with severity levels and enforcement actions
  → Trigger definitions (regex patterns, keyword lists, ML thresholds)
  → Schedule format (time windows, per-app, per-category)
  → Per-profile override structure
  → Event schema for violation logging
  → Command schema for admin → device communication
FORMAT: JSON Schema or Zod schema (generate both)
```

### SPEC_2: iOS MVP Architecture

```
PURPOSE: Technical spec for Phase 2 iOS app
CONTENTS:
  → Screen Time API restriction flow diagrams
  → FamilyControls authorization sequence
  → Admin policy → ManagedSettings mapping
  → Safari extension architecture for AI chat monitoring
  → DNS filtering configuration via NEDNSSettingsManager
  → VPN architecture via NEPacketTunnelProvider
  → Data flow: device → Supabase → admin panel
```

### SPEC_3: Safe AI Gateway MVP Architecture

```
PURPOSE: Technical spec for Phase 4 AI Gateway
CONTENTS:
  → Request normalization layer (provider-agnostic prompt format)
  → Policy filter pipeline stages (regex → ML → cloud)
  → Per-provider adapters (OpenAI, Anthropic, Google, DeepSeek)
  → Response filtering before client delivery
  → Conversation session management
  → Admin review queue integration
  → Latency budget per stage
```

---

## APPENDIX_A: KEY_URLS_AND_RESOURCES

```
APPLE:
  Screen Time API: developer.apple.com/documentation/familycontrols
  WWDC21 Screen Time: developer.apple.com/videos/play/wwdc2021/10123/
  WWDC22 Screen Time: developer.apple.com/videos/play/wwdc2022/110336/
  Network Extensions: developer.apple.com/videos/play/wwdc2025/234/
  MDM Content Filtering: support.apple.com/guide/deployment/filter-content-dep1129ff8d2
  App Store Guidelines 5.5: developer.apple.com/app-store/review/guidelines/

ANDROID:
  Device Policy: developer.android.com/work/dpc/device-management
  Accessibility Service: developer.android.com/reference/android/accessibilityservice
  MediaProjection: developer.android.com/media/grow/media-projection
  VpnService: developer.android.com/reference/android/net/VpnService
  Play Accessibility Policy: support.google.com/googleplay/android-developer/answer/10964491

ML_MODELS:
  Llama Guard: github.com/meta-llama/PurpleLlama
  LLM Guard: llm-guard.com
  GPT-OSS-Safeguard: huggingface.co (search "gpt-oss-safeguard")
  NudeNet: github.com/notAI-tech/NudeNet
  PaddleOCR: github.com/PaddlePaddle/PaddleOCR
  Detoxify: github.com/unitaryai/detoxify

NETWORK:
  Pi-hole: pi-hole.net
  NetAlertX: github.com/jokob-sk/NetAlertX
  Suricata: suricata.io
  ntopng: ntop.org

COMPLIANCE:
  COPPA FAQ: ftc.gov/business-guidance/resources/complying-coppa-frequently-asked-questions
  FTC 2025 COPPA update: ftc.gov/news-events/news/press-releases/2025/01/ftc-finalizes-changes-childrens-privacy-rule

REFERENCE_IMPLEMENTATIONS:
  Screenlake Research Kit: github.com/Screenlake/screenlake-research-kit
  Dhizuku (Device Owner without reset): github.com (search "Dhizuku")
```

---

**END_OF_ROADMAP**

**AGENT_DIRECTIVE:** Begin with Phase 0 deliverables. Generate the CLAUDE.md file, monorepo scaffold, and SPEC_1 (Policy Schema) first. These unblock all downstream work.
