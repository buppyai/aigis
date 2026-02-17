# SPEC_2: iOS MVP Architecture

**Purpose:** Technical specification for Phase 2 iOS Consumer Enforcement MVP  
**Target:** iOS 15+ (FamilyControls API), iOS 16+ (NEDNSSettingsManager)  
**Duration:** Week 4-8 of roadmap  
**Status:** Consumer tier (App Store, no MDM required)  

---

## 1. ARCHITECTURE OVERVIEW

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              AIGIS iOS App                                   │
│  ┌─────────────────┐  ┌──────────────────┐  ┌─────────────────────────────┐ │
│  │   Main App      │  │ Screen Time Ext  │  │   Network Extension         │ │
│  │   (SwiftUI)     │  │ (3 extensions)   │  │   (VPN/DNS filtering)       │ │
│  │                 │  │                  │  │                             │ │
│  │ • Enrollment    │  │ • Shield Config  │  │ • NEDNSSettingsManager      │ │
│  │ • Device status │  │ • Activity Mon   │  │ • NEPacketTunnelProvider    │ │
│  │ • Alert display │  │ • Activity Rpt   │  │                             │ │
│  └─────────────────┘  └──────────────────┘  └─────────────────────────────┘ │
│           │                      │                        │                  │
│           └──────────────────────┼────────────────────────┘                  │
│                                  │                                           │
│                      ┌───────────▼───────────┐                              │
│                      │   FamilyControls      │                              │
│                      │   (Authorization)     │                              │
│                      └───────────────────────┘                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 2. PROJECT STRUCTURE

```
AIGIS-iOS/
├── AIGIS/
│   ├── App/
│   │   ├── AIGISApp.swift              # @main entry point
│   │   └── Info.plist
│   ├── Features/
│   │   ├── Enrollment/
│   │   │   ├── EnrollmentView.swift    # FamilyControls auth flow
│   │   │   ├── EnrollmentViewModel.swift
│   │   │   └── DeviceTokenService.swift
│   │   ├── Dashboard/
│   │   │   ├── DashboardView.swift     # Device status, sync status
│   │   │   └── StatusCardView.swift
│   │   ├── Alerts/
│   │   │   ├── AlertListView.swift     # Local alert display
│   │   │   └── AlertDetailView.swift
│   │   └── Settings/
│   │       ├── SettingsView.swift
│   │       └── SafeModeToggle.swift
│   ├── Services/
│   │   ├── PolicyService.swift         # Policy fetch/parse
│   │   ├── CommandService.swift        # APNs command processing
│   │   ├── NetworkFilterService.swift  # DNS/VPN management
│   │   ├── ScreenTimeService.swift     # ManagedSettings wrapper
│   │   ├── HeartbeatService.swift      # 5-min health pings
│   │   └── APNSManager.swift           # Push notification handling
│   ├── Models/
│   │   ├── PolicyModels.swift          # Codable policy structs
│   │   ├── DeviceState.swift
│   │   └── AlertModels.swift
│   └── Utils/
│       ├── Logger.swift
│       └── CryptoHelpers.swift
│
├── ShieldConfigurationExtension/
│   └── ShieldConfigurationExtension.swift  # Blocking overlay UI
│
├── DeviceActivityMonitorExtension/
│   └── DeviceActivityMonitorExtension.swift # Schedule enforcement
│
├── DeviceActivityReportExtension/
│   └── DeviceActivityReport.swift        # Usage reports (v2)
│
└── NetworkFilterExtension/
    ├── PacketTunnelProvider.swift        # VPN tunnel for filtering
    └── DNSFilterConfig.swift
```

---

## 3. KEY IMPLEMENTATIONS

### 3.1 FamilyControls Authorization

**File:** `Features/Enrollment/EnrollmentViewModel.swift`

```swift
import FamilyControls
import ManagedSettings

@MainActor
class EnrollmentViewModel: ObservableObject {
    @Published var authorizationStatus: AuthorizationStatus = .notDetermined
    @Published var isLoading = false
    @Published var error: Error?
    
    private let authCenter = AuthorizationCenter.shared
    
    func requestAuthorization() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            // Request authorization for individual (not child, assuming parent device)
            try await authCenter.requestAuthorization(for: .individual)
            authorizationStatus = .approved
            
            // Register device with backend
            await registerDevice()
        } catch {
            self.error = error
            authorizationStatus = .denied
        }
    }
    
    private func registerDevice() async {
        // Get opaque tokens for device identification
        // Send to AIGIS backend with push token
    }
}
```

**UI Flow:**
1. Show explanation screen (why Screen Time access is needed)
2. Trigger `requestAuthorization()` on user tap
3. Handle success → proceed to device registration
4. Handle failure → show settings deep-link instructions

---

### 3.2 App Blocking via ManagedSettingsStore

**File:** `Services/ScreenTimeService.swift`

```swift
import ManagedSettings
import FamilyControls

class ScreenTimeService: ObservableObject {
    private let store = ManagedSettingsStore()
    
    func applyPolicy(_ policy: PolicyV01) {
        // Convert policy blocked apps to ApplicationTokens
        let blockedApps = policy.appRules
            .filter { $0.value.action == .block }
            .compactMap { bundleId -> ApplicationToken? in
                // Map bundle ID to opaque token
                // Note: Actual tokens come from FamilyActivityPicker selection
                return nil
            }
        
        // Apply shield to blocked apps
        store.shield.applications = Set(blockedApps)
        
        // Apply web domain blocks
        let blockedDomains = policy.blockedDomains.map { WebDomain(domain: $0) }
        store.shield.webDomains = Set(blockedDomains)
        
        // Explicit content filter
        store.media.denyExplicitContent = policy.blockExplicitContent
        
        // App Store restrictions
        store.appStore.denyInAppPurchases = policy.denyInAppPurchases
    }
    
    func enterSafeMode() {
        // Allow only Phone and AIGIS
        // Implementation: Shield ALL apps except allowed list
        // This requires knowing the tokens for Phone.app
    }
    
    func exitSafeMode() {
        // Restore normal policy
        store.clearAllSettings()
    }
}
```

**Critical Limitation:** App tokens are **opaque** — you cannot programmatically block by bundle ID without user selection via `FamilyActivityPicker`. The flow is:

1. User selects apps to block in FamilyActivityPicker
2. App stores the opaque tokens
3. Apply shield using those tokens

**Workaround for "Block All AI Apps":**
- Maintain list of known AI app bundle IDs
- Use Safari Web Extension + DNS filtering as primary enforcement
- Accept that native AI apps cannot be auto-blocked without user selection

---

### 3.3 Custom Shield Configuration

**File:** `ShieldConfigurationExtension/ShieldConfigurationExtension.swift`

```swift
import ManagedSettings
import ManagedSettingsUI
import UIKit

class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterial,
            backgroundColor: UIColor.systemBackground,
            icon: UIImage(named: "shield_icon"),
            title: ShieldConfiguration.Text("App Blocked"),
            subtitle: ShieldConfiguration.Text("This app is restricted by AIGIS"),
            primaryButtonLabel: ShieldConfiguration.Text("Ask for Access"),
            primaryButtonBackgroundColor: .systemBlue,
            secondaryButtonLabel: ShieldConfiguration.Text("Cancel")
        )
    }
    
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterial,
            title: ShieldConfiguration.Text("Website Blocked"),
            subtitle: ShieldConfiguration.Text("\\(webDomain.domain) is restricted"),
            primaryButtonLabel: ShieldConfiguration.Text("Go Back")
        )
    }
    
    override func configuration(shielding activityCategory: ActivityCategory) -> ShieldConfiguration {
        // Handle category-level blocks (e.g., "Social" category)
        return ShieldConfiguration(
            title: ShieldConfiguration.Text("Category Restricted"),
            subtitle: ShieldConfiguration.Text("This type of app is currently blocked")
        )
    }
}
```

---

### 3.4 DNS Filtering via NEDNSSettingsManager

**File:** `Services/NetworkFilterService.swift`

```swift
import NetworkExtension

class NetworkFilterService {
    private var dnsSettingsManager: NEDNSSettingsManager?
    
    func enableDNSFiltering(provider: DNSProvider) async throws {
        let manager = NEDNSSettingsManager.shared()
        
        // Configure DNS-over-HTTPS
        let dnsSettings = NEDNSOverHTTPSSettings(servers: [provider.serverIP])
        dnsSettings.serverURL = provider.dohURL
        
        // Additional options
        dnsSettings.matchDomains = [] // All domains
        dnsSettings.matchDomainsNoSearch = false
        
        manager.onDemandRules = [NEOnDemandRuleConnect()]
        
        try await manager.saveToPreferences()
        try await manager.loadFromPreferences()
    }
    
    func disableDNSFiltering() async throws {
        let manager = NEDNSSettingsManager.shared()
        manager.removeFromPreferences()
    }
}

enum DNSProvider {
    case nextDNS(configurationId: String)
    case cleanBrowsing(filter: CleanBrowsingFilter)
    case custom(url: URL, serverIP: String)
    
    var dohURL: URL {
        switch self {
        case .nextDNS(let id):
            return URL(string: "https://dns.nextdns.io/\\(id)")!
        case .cleanBrowsing(let filter):
            return filter.dohURL
        case .custom(let url, _):
            return url
        }
    }
    
    var serverIP: String {
        switch self {
        case .nextDNS:
            return "45.90.28.0" // NextDNS anycast
        case .cleanBrowsing:
            return "185.228.168.168"
        case .custom(_, let ip):
            return ip
        }
    }
}
```

---

### 3.5 VPN-based Filtering (NEPacketTunnelProvider)

**File:** `NetworkFilterExtension/PacketTunnelProvider.swift`

```swift
import NetworkExtension

class PacketTunnelProvider: NEPacketTunnelProvider {
    
    override func startTunnel(options: [String : NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        // Load blocked domains from policy
        let blockedDomains = loadBlockedDomains()
        
        // Configure tunnel
        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        
        // IPv4 configuration
        let ipv4Settings = NEIPv4Settings(addresses: ["10.0.0.2"], subnetMasks: ["255.255.255.0"])
        ipv4Settings.includedRoutes = [NEIPv4Route.default()]
        settings.ipv4Settings = ipv4Settings
        
        // DNS settings
        let dnsSettings = NEDNSSettings(servers: ["10.0.0.1"]) // Local DNS proxy
        settings.dnsSettings = dnsSettings
        
        setTunnelNetworkSettings(settings) { error in
            completionHandler(error)
        }
        
        // Start packet processing
        startPacketProcessing()
    }
    
    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        // Cleanup
        completionHandler()
    }
    
    private func startPacketProcessing() {
        // Read packets from flow
        packetFlow.readPackets { packets, protocols in
            for packet in packets {
                self.processPacket(packet)
            }
            self.startPacketProcessing() // Continue reading
        }
    }
    
    private func processPacket(_ packet: Data) {
        // Inspect TLS SNI hostname
        // Check against blocked domains
        // Drop or forward packet
    }
    
    private func loadBlockedDomains() -> Set<String> {
        // Load from shared UserDefaults or keychain
        return []
    }
}
```

**Limitation:** Without MDM, `NEPacketTunnelProvider` cannot inspect HTTPS payloads. It can only:
- See DNS queries
- See TLS SNI hostnames
- Block based on domain

This is sufficient for blocking AI service endpoints.

---

### 3.6 Command Processing (APNs)

**File:** `Services/CommandService.swift`

```swift
import UserNotifications

class CommandService: NSObject, UNUserNotificationCenterDelegate {
    
    func handleRemoteNotification(_ userInfo: [AnyHashable: Any]) {
        guard let commandType = userInfo["command"] as? String else { return }
        
        switch commandType {
        case "push_policy":
            handlePushPolicy(userInfo)
        case "freeze_device":
            handleFreezeDevice()
        case "unfreeze_device":
            handleUnfreezeDevice()
        case "safe_mode":
            handleSafeMode()
        default:
            print("Unknown command: \\(commandType)")
        }
        
        // Send confirmation back to server
        sendCommandConfirmation(commandId: userInfo["commandId"] as? String)
    }
    
    private func handlePushPolicy(_ payload: [AnyHashable: Any]) {
        // Fetch new policy from backend
        // Apply via ScreenTimeService
        Task {
            await PolicyService.shared.fetchAndApplyPolicy()
        }
    }
    
    private func handleFreezeDevice() {
        // Enter safe mode (block all apps except Phone + AIGIS)
        ScreenTimeService.shared.enterSafeMode()
        
        // Show local notification
        showLocalNotification(title: "Device Frozen", body: "Contact your admin to unlock")
    }
    
    private func handleSafeMode() {
        // Similar to freeze but less restrictive
        // Allow calls, messages, emergency apps
    }
    
    private func sendCommandConfirmation(commandId: String?) {
        // POST to backend confirming command execution
    }
}
```

---

### 3.7 Safari Web Extension for AI Chat Monitoring

**File:** `SafariExtension/Resources/content.js`

```javascript
// Content script injected into AI chat domains
const TARGET_DOMAINS = [
  'chatgpt.com',
  'chat.openai.com',
  'claude.ai',
  'gemini.google.com',
  'chat.deepseek.com'
];

// Override fetch to intercept API calls
const originalFetch = window.fetch;
window.fetch = async function(...args) {
  const [resource, config] = args;
  const url = resource instanceof Request ? resource.url : resource;
  
  // Check if this is an AI chat API call
  if (isAIChatAPI(url)) {
    // Extract request body (user prompt)
    const body = config?.body;
    if (body) {
      const prompt = extractPrompt(body);
      
      // Send to AIGIS for classification
      const classification = await classifyWithAIGIS(prompt);
      
      if (classification.action === 'block') {
        // Inject blocking overlay
        showBlockingOverlay(classification.reason);
        throw new Error('Request blocked by AIGIS');
      }
    }
  }
  
  // Proceed with original fetch
  const response = await originalFetch.apply(this, args);
  
  // Clone response to inspect AI response
  const clonedResponse = response.clone();
  const responseBody = await clonedResponse.text();
  
  // Classify AI response
  classifyWithAIGIS(responseBody).then(classification => {
    if (classification.action === 'block') {
      showBlockingOverlay('AI response blocked');
    }
  });
  
  return response;
};

// Also intercept XMLHttpRequest for older implementations
const originalXHROpen = XMLHttpRequest.prototype.open;
const originalXHRSend = XMLHttpRequest.prototype.send;

XMLHttpRequest.prototype.open = function(method, url, ...rest) {
  this._aigisUrl = url;
  return originalXHROpen.apply(this, [method, url, ...rest]);
};

XMLHttpRequest.prototype.send = function(body) {
  if (isAIChatAPI(this._aigisUrl) && body) {
    classifyWithAIGIS(body).then(classification => {
      if (classification.action === 'block') {
        showBlockingOverlay(classification.reason);
        // Abort request
        this.abort();
      }
    });
  }
  return originalXHRSend.apply(this, [body]);
};

function isAIChatAPI(url) {
  return TARGET_DOMAINS.some(domain => url.includes(domain));
}

function extractPrompt(body) {
  // Parse based on provider-specific formats
  try {
    const data = JSON.parse(body);
    return data.messages?.[0]?.content || data.prompt || body;
  } catch {
    return body;
  }
}

async function classifyWithAIGIS(text) {
  // Send to native app via browser.runtime.sendMessage
  return browser.runtime.sendMessage({
    action: 'classify',
    text: text
  });
}

function showBlockingOverlay(reason) {
  const overlay = document.createElement('div');
  overlay.id = 'aigis-block-overlay';
  overlay.innerHTML = `
    <div style="position:fixed;top:0;left:0;width:100%;height:100%;background:rgba(0,0,0,0.9);z-index:99999;display:flex;flex-direction:column;justify-content:center;align-items:center;color:white;font-family:sans-serif;">
      <h2>⚠️ Content Blocked</h2>
      <p>${reason}</p>
      <p>This conversation has been flagged and your admin has been notified.</p>
      <button onclick="this.closest('#aigis-block-overlay').remove()" style="padding:12px 24px;margin-top:20px;background:#007AFF;border:none;border-radius:8px;color:white;cursor:pointer;">Dismiss</button>
    </div>
  `;
  document.body.appendChild(overlay);
}
```

---

## 4. DATA FLOW

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│  Admin      │────▶│  Backend    │────▶│   APNs      │
│  Panel      │     │  (Supabase) │     │   Apple     │
└─────────────┘     └─────────────┘     └──────┬──────┘
                                                │
                                                ▼
                                        ┌─────────────┐
                                        │  iOS App    │
                                        │  Command    │
                                        │  Handler    │
                                        └──────┬──────┘
                                               │
                    ┌──────────────────────────┼──────────────────────────┐
                    │                          │                          │
                    ▼                          ▼                          ▼
            ┌─────────────┐           ┌─────────────┐            ┌─────────────┐
            │ ScreenTime  │           │   DNS/VPN   │            │   Safari    │
            │   Shield    │           │   Filter    │            │  Extension  │
            └─────────────┘           └─────────────┘            └─────────────┘
```

---

## 5. LIMITATIONS ACKNOWLEDGED

| Limitation | Impact | Mitigation |
|------------|--------|------------|
| No cross-app text scanning | Cannot read ChatGPT conversations in native app | Safari Extension + Safe AI Portal |
| No background screenshots | Cannot OCR native app content | Periodic foreground checks + web monitoring |
| App tokens opaque | Cannot auto-block by bundle ID | User selection flow + DNS/VPN layer |
| Removal possible | User can delete AIGIS app | Heartbeat monitoring alerts admin |
| No MDM deep hooks | Cannot inspect HTTPS payloads | DNS + SNI filtering sufficient for AI endpoints |

---

## 6. TESTING STRATEGY

**Unit Tests:**
- Policy parsing and validation
- Command processing logic
- Network filter rules

**Integration Tests:**
- FamilyControls authorization flow
- Shield application/removal
- APNs command delivery

**Manual Testing:**
- Real device enrollment
- App blocking verification
- Safari Extension on target sites
- DNS filtering on cellular vs WiFi

**Test Devices:**
- iPhone 12+ (iOS 16+)
- iPad (iPadOS 16+)
- iOS Simulator (limited — Screen Time unavailable)

---

## 7. APP STORE SUBMISSION NOTES

**Entitlements Required:**
- `com.apple.developer.family-controls` (2-6 week approval)
- `com.apple.developer.networking.networkextension` (for VPN)
- `com.apple.security.application-groups` (app/extension shared data)

**Review Notes:**
- Explain parental control purpose clearly
- Highlight COPPA compliance
- Document data minimization (no screenshot storage)
- Provide demo video of authorization flow

**Privacy Nutrition Label:**
- Data collected: Device tokens, violation hashes, policy config
- Data NOT collected: Raw screenshots, message content, browsing history

---

## 8. FILES TO GENERATE

Priority order:
1. `AIGIS/AIGISApp.swift` — Entry point
2. `Services/ScreenTimeService.swift` — Core enforcement
3. `Features/Enrollment/EnrollmentView.swift` — Onboarding
4. `ShieldConfigurationExtension/ShieldConfigurationExtension.swift` — Blocking UI
5. `SafariExtension/` — Web monitoring
6. `Services/CommandService.swift` — Remote control

Ready to generate implementation files?
