# AIGIS Tier Capability Matrix

**Purpose:** Cross-platform comparison of enforcement capabilities across all deployment tiers.  
**Version:** 1.0  
**Last Updated:** 2026-02-16

---

## Matrix Overview

| Capability | iOS Consumer | iOS Supervised | Android Consumer | Android Managed | Desktop (Win/mac) | Perimeter (Network) |
|------------|:----------:|:------------:|:--------------:|:-------------:|:---------------:|:-----------------:|
| **App Blocking** | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ |
| **Time Limits** | ✅ | ✅ | ⚠️ | ✅ | ⚠️ | ❌ |
| **Network Filter (DNS)** | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| **Network Filter (Payload)** | ❌ | ⚠️ | ❌ | ❌ | ⚠️ | ❌ |
| **Cross-App Text Read** | ❌ | ❌ | ⚠️ | ⚠️ | ✅ | ❌ |
| **AI Payload Read** | ❌ | ❌ | ❌ | ❌ | ⚠️ | ❌ |
| **Freeze/Safe Mode** | ✅ | ✅ | ✅ | ✅ | ✅ | ⚠️ |
| **Screenshot OCR** | ❌ | ❌ | ✅ | ✅ | ✅ | ❌ |
| **Ad Hiding** | ⚠️ | ⚠️ | ⚠️ | ⚠️ | ⚠️ | ✅ |
| **Removal Prevention** | ❌ | ✅ | ❌ | ✅ | ⚠️ | N/A |
| **Always-On VPN** | ❌ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **On-Device AI Monitor** | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |

**Legend:** ✅ Full support | ⚠️ Partial/Limited | ❌ Not available

---

## Detailed Capability Breakdown

### 1. App Blocking

| Tier | Implementation | Limitations |
|------|---------------|-------------|
| **iOS Consumer** | `ManagedSettingsStore.shield.applications` | Requires user selection via `FamilyActivityPicker`; opaque tokens only |
| **iOS Supervised** | Same + MDM `blacklistedAppBundleIDs` | Can block by bundle ID silently |
| **Android Consumer** | `DevicePolicyManager.setApplicationHidden()` | Requires Device Owner for full blocking; otherwise usage-based |
| **Android Managed** | `setApplicationHidden()` + `setUninstallBlocked()` | Complete block, survives reboot |
| **Desktop** | OS-specific (Windows GPO, macOS MDM) | Platform dependent |
| **Perimeter** | N/A | Cannot block apps, only network access |

**Workarounds for missing app block:**
- iOS Consumer: DNS block app domains + Safari Extension for web versions
- Android Consumer: VPN-based domain filtering + Accessibility overlay on launch

---

### 2. Time Limits

| Tier | Implementation | Precision |
|------|---------------|-----------|
| **iOS Consumer** | `DeviceActivityMonitor` + `Application` tokens | Per-app, per-category, scheduled windows |
| **iOS Supervised** | Same + MDM enforced | Same, cannot be bypassed |
| **Android Consumer** | `UsageStatsManager` + local enforcement | Requires AccessibilityService for real-time cutoffs |
| **Android Managed** | `DevicePolicyManager` + `setMaximumTimeToLock()` | System-enforced, cannot bypass |
| **Desktop** | OS parental controls | Platform dependent |
| **Perimeter** | N/A | No time limit capability |

---

### 3. Network Filtering (DNS)

| Tier | Implementation | Coverage |
|------|---------------|----------|
| **iOS Consumer** | `NEDNSSettingsManager` (DoH/DoT) | System-wide, all apps |
| **iOS Supervised** | Same + `NEDNSProxyProvider` | Same, more config options |
| **Android Consumer** | `VpnService` with TUN interface | System-wide, all apps |
| **Android Managed** | Same + `setAlwaysOnVpnPackage()` | Forced, cannot disable |
| **Desktop** | OS DNS settings / hosts file | User can override |
| **Perimeter** | Pi-hole / AdGuard Home | Network-wide, all devices |

---

### 4. Network Filter (Payload Inspection)

| Tier | Implementation | HTTPS Payload |
|------|---------------|---------------|
| **iOS Consumer** | ❌ Not possible | Cannot decrypt HTTPS |
| **iOS Supervised** | `NEFilterDataProvider` | Can filter flows, not decrypt payload |
| **Android Consumer** | ❌ Not possible | Cannot decrypt HTTPS |
| **Android Managed** | ❌ Not possible | Cannot decrypt HTTPS without MITM cert |
| **Desktop** | WFP / System Extension | Can filter, decrypt requires cert install |
| **Perimeter** | Suricata / DPI | SNI inspection only, not payload |

**Important:** HTTPS payload inspection requires:
- iOS: Supervised + MDM + custom root cert (rarely justified)
- Android: MITM cert + app cooperation (certificate pinning breaks this)
- Desktop: User-installed root cert

---

### 5. Cross-App Text Reading

| Tier | Implementation | Coverage |
|------|---------------|----------|
| **iOS Consumer** | ❌ Not possible | Sandboxed apps, no AccessibilityService equivalent |
| **iOS Supervised** | ❌ Not possible | Same limitation |
| **Android Consumer** | `AccessibilityService` | All visible text in foreground app; requires Play Store disclosure |
| **Android Managed** | Same | Same, more reliable |
| **Desktop (Win)** | `SetWindowsHookEx` + UI Automation | System-wide keystrokes + window text |
| **Desktop (mac)** | `CGEventTap` + Accessibility APIs | System-wide with TCC permissions |
| **Perimeter** | N/A | Cannot read device text |

**Compliance Note (Android):**
- Google Play requires persistent notification + clear disclosure
- Cannot read passwords (system blocks in password fields)
- 14-day testing period with 12+ testers required

---

### 6. AI Payload Reading

| Tier | Implementation | Feasibility |
|------|---------------|-------------|
| **iOS Consumer** | ❌ Not possible | Native apps use encrypted APIs |
| **iOS Supervised** | ❌ Not possible | Same limitation |
| **Android Consumer** | ❌ Not possible | Certificate pinning in AI apps |
| **Android Managed** | ❌ Not possible | Same limitation |
| **Desktop** | Browser extension / proxy | Only for web-based AI |
| **Perimeter** | ❌ Not possible | TLS encryption prevents payload reading |

**Solution:** Safe AI Portal (Option C)
- Force AI usage through controlled gateway
- Full prompt/response visibility
- Works on all tiers

---

### 7. Freeze / Safe Mode

| Tier | Implementation | Strength |
|------|---------------|----------|
| **iOS Consumer** | `ManagedSettingsStore.shield.applications` | Allowlist-only mode (Phone + AIGIS) |
| **iOS Supervised** | Same + MDM `DeviceLock` | Cannot be bypassed |
| **Android Consumer** | System Alert Window overlay | User can force-stop app |
| **Android Managed** | `DevicePolicyManager.lockNow()` | System lock, requires passcode |
| **Desktop** | Full-screen overlay + input hooks | App-dependent |
| **Perimeter** | DNS blackhole | Blocks internet, not device |

**Freeze States:**
- `SAFE_MODE_ALLOWLIST_ONLY`: Phone, Messages, Emergency apps only
- `BLOCK_AI_EXCEPT_PORTAL`: All AI apps blocked except Safe AI Portal
- `LOCKDOWN_TIMER(10m)`: Temporary freeze with auto-release

---

### 8. Screenshot OCR

| Tier | Implementation | Frequency |
|------|---------------|-----------|
| **iOS Consumer** | ❌ Not possible | Background capture blocked |
| **iOS Supervised** | ❌ Not possible | Same limitation |
| **Android Consumer** | `MediaProjection` + `AccessibilityService.takeScreenshot()` | 5-15s intervals, requires consent |
| **Android Managed** | Same | Same, consent persists |
| **Desktop** | `ScreenCaptureKit` (mac) / `DXGI` (Win) | Real-time, 5-30 FPS |
| **Perimeter** | N/A | Cannot capture device screens |

**Privacy Note:** Screenshots processed immediately, only hashes + classification stored. Raw images deleted within 1 second.

---

### 9. Ad Hiding

| Tier | Implementation | Effectiveness |
|------|---------------|-------------|
| **iOS Consumer** | Safari Web Extension | Web only |
| **iOS Supervised** | Same | Web only |
| **Android Consumer** | Accessibility overlay | Limited (can draw over, not remove) |
| **Android Managed** | Same | Limited |
| **Desktop** | Browser extension | Web only |
| **Perimeter** | Pi-hole / DNS filter | Network-level blocking, most effective |

---

### 10. Removal Prevention

| Tier | Implementation | Tamper Resistance |
|------|---------------|-------------------|
| **iOS Consumer** | ❌ Not possible | User can delete any app |
| **iOS Supervised** | MDM `allowAppRemoval = false` | Physically impossible to delete |
| **Android Consumer** | ❌ Not possible | User can uninstall |
| **Android Managed** | `setUninstallBlocked()` | System-enforced block |
| **Desktop** | Service/Daemon + registry/launchd | Can be disabled by admin user |
| **Perimeter** | N/A | Not applicable |

**Fallback for Consumer tiers:**
- Heartbeat monitoring (device pings every 5 min)
- Absence alert after 10 min silence
- Parent notified of potential removal

---

### 11. Always-On VPN

| Tier | Implementation | Enforceability |
|------|---------------|----------------|
| **iOS Consumer** | ❌ Not possible | User can disable VPN |
| **iOS Supervised** | MDM `setAlwaysOnVpnEnabled` | Cannot disable |
| **Android Consumer** | Manual VPN | User can disconnect |
| **Android Managed** | `setAlwaysOnVpnPackage()` | Forced, survives reboot |
| **Desktop** | OS VPN profiles | User can disconnect |
| **Perimeter** | Router-level | Applies to all network traffic |

---

### 12. On-Device AI Monitoring

| Tier | Implementation | Feasibility |
|------|---------------|-------------|
| **All Tiers** | ❌ Not possible | Apple Intelligence, Gemini Nano process locally without network traffic |

**Detection Methods:**
- Process monitoring (detect on-device AI apps running)
- Screenshot OCR (if user interface visible)
- Behavioral patterns (unusual app usage)

**Cannot reliably monitor:**
- Content of local AI processing
- Siri requests (on-device)
- Apple Intelligence suggestions

---

## Recommended Tier Strategy

### Option A — Consumer Tier (Fastest Ship)
**Components:** iOS Consumer + Android Consumer + Safe AI Portal

**What Works:**
- App blocking (manual selection)
- Time limits & schedules
- DNS filtering
- Safe AI Portal (guaranteed AI monitoring)
- Basic freeze/safe mode

**Limitations:**
- No cross-app text reading on iOS
- No removal prevention
- Relies on user cooperation for AI safety

**Best For:** Parents seeking immediate protection with low friction.

---

### Option B — Managed Tier (Maximum Control)
**Components:** iOS Supervised + Android Device Owner

**What Works:**
- Everything in Consumer tier
- Removal prevention
- Always-on VPN
- Stronger network filtering (iOS)
- Kiosk/lock task modes

**Setup Friction:**
- iOS: Requires Apple Configurator or MDM enrollment
- Android: Factory reset or Dhizuku workaround

**Best For:** Schools, high-risk environments, partner accountability.

---

### Option C — Gateway-First (AI Safety Guaranteed)
**Components:** Safe AI Portal + Consumer Tier app blocking

**What Works:**
- Full AI prompt/response inspection
- Jailbreak detection
- Explicit generation blocking
- Works on consumer iOS without MDM

**Requirements:**
- Block standalone AI apps via Screen Time
- Route all AI through Safe AI Portal

**Best For:** Fulfilling "AI-era protection" promise without invasive monitoring.

---

### Option D — Perimeter Tier (Unmanaged Devices)
**Components:** Home Assistant + Pi-hole + Suricata

**What Works:**
- Detect unknown devices
- Block AI endpoints network-wide
- Alert on suspicious traffic

**Limitations:**
- No device-level enforcement
- Encrypted payloads invisible

**Best For:** Covering gaps (guest laptops, Raspberry Pi, IoT).

---

### Option E — Hybrid (Recommended)
**Components:** Consumer Tier + Safe AI Portal + Perimeter + Optional Managed upgrade

**Architecture:**
1. Ship Consumer + Portal immediately
2. Offer Managed upgrade for families needing lockdown
3. Add Perimeter for household coverage

**Why This Works:**
- Immediate value (Consumer tier)
- Guaranteed AI safety (Portal)
- Coverage gaps filled (Perimeter)
- Upgrade path for strict needs (Managed)

---

## Implementation Priority

**Phase 1:** Consumer tier (iOS + Android) + Safe AI Portal
**Phase 2:** Perimeter tier (Home Assistant add-on)
**Phase 3:** Managed tier upgrades (Supervised iOS, Device Owner Android)
**Phase 4:** Desktop agents (Windows, macOS)

This prioritizes shipping value quickly while building toward full coverage.
