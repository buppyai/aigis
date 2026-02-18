# Apple FamilyControls Entitlement Application
**AIGIS - AI-Guided Integrity System**
**Date:** February 17, 2026
**Developer:** AIGIS Project Team

---

## 1. Application Overview

### App Name
AIGIS - AI-Guided Integrity System

### Bundle Identifier
com.aigis.family.ios

### App Category
Utilities > Parental Controls

### Target Platform
iOS 15.0+, iPadOS 15.0+

---

## 2. Purpose and Use Case

### Primary Purpose
AIGIS is a parental/guardian control system designed for the AI era. It helps parents and guardians protect children from:
- Exposure to harmful AI-generated content
- AI chatbot interactions that could lead to inappropriate conversations
- Excessive screen time on AI and social media applications
- Access to unsafe AI services without supervision

### Why FamilyControls is Required
The FamilyControls framework is essential for AIGIS to function because:

1. **App Selection:** We need FamilyControls to allow parents to select which apps their children can access, specifically:
   - Block social media apps during school hours
   - Restrict AI chatbot applications (ChatGPT, Claude, etc.) to supervised usage
   - Limit gaming applications based on time schedules

2. **Shield Configuration:** We use ManagedSettingsStore to display a custom blocking overlay when restricted apps are launched, explaining why the app is blocked and offering an "Ask Parent" option.

3. **Device Activity Monitoring:** We track device usage patterns to enforce:
   - Daily time limits per app category
   - Scheduled downtime (e.g., bedtime restrictions)
   - Real-time policy updates from parent dashboard

4. **Web Domain Filtering:** We restrict access to AI service web interfaces that bypass app store controls.

### Core User Story
A parent installs AIGIS on their child's iPhone. Through the app:
1. Parent authorizes FamilyControls (required Apple permission)
2. Parent selects apps to block or limit (e.g., ChatGPT, TikTok)
3. Parent sets schedules (e.g., no social media during school hours)
4. When child tries to open blocked app, they see a friendly shield explaining the restriction
5. Child can request temporary access, which sends a notification to parent's device
6. Parent can approve/deny remotely via AIGIS admin dashboard

---

## 3. Detailed Feature Description

### Feature 1: App Blocking and Management
- Parents can view all installed apps on child's device
- Apps categorized by type (AI/Social/Games/Education)
- Toggle apps as: Allowed / Time-Limited / Blocked
- Blocked apps show custom shield overlay when launched

### Feature 2: Time Scheduling
- Set daily schedules for app categories
- Example: "AI chatbots allowed only 6-8 PM weekdays"
- Weekend vs weekday different schedules
- Homework mode: block distracting apps during set hours

### Feature 3: Real-Time Shield Configuration
- Custom blocking UI with AIGIS branding
- Child-friendly messaging explaining restrictions
- "Ask Parent" button for temporary access requests
- Emergency contact option for critical situations

### Feature 4: Activity Monitoring
- View daily/weekly app usage reports
- Track attempts to access blocked apps
- Monitor AI service usage patterns
- Alerts for concerning activity patterns

### Feature 5: Web Content Filtering
- Block known AI service domains at network level
- DNS-over-HTTPS filtering for privacy
- VPN-based domain filtering as fallback
- Safe AI Portal for supervised AI access

---

## 4. Technical Implementation

### Required Frameworks
```
FamilyControls        - App selection and authorization
ManagedSettings       - Shield applications and web domains
DeviceActivity        - Monitor usage and enforce schedules
NetworkExtension      - DNS and VPN filtering
```

### Code Usage Patterns

#### Authorization
```swift
import FamilyControls

// Request authorization from parent
let authorizationCenter = AuthorizationCenter.shared
try await authorizationCenter.requestAuthorization(for: .individual)
```

#### App Selection
```swift
import FamilyControls

// Present app picker for parent to select restricted apps
let picker = FamilyActivityPicker()
// User selects apps to block/monitor
```

#### Shield Configuration
```swift
import ManagedSettings

// Block selected apps with custom shield
let store = ManagedSettingsStore()
store.shield.applications = selectedApps.applicationTokens
store.shield.webDomains = blockedDomains.webDomainTokens
```

#### Device Activity Monitoring
```swift
import DeviceActivity

// Schedule monitoring for enforcement
let schedule = DeviceActivitySchedule(
    intervalStart: DateComponents(hour: 22, minute: 0),
    intervalEnd: DateComponents(hour: 7, minute: 0),
    repeats: true
)
```

---

## 5. Privacy and Data Handling

### Data Collection Policy
- **NO screenshot capture** (consumer tier)
- **NO keystroke logging**
- **NO message content access**
- Only metadata: app names, usage durations, block attempts

### Data Storage
- All policy data stored encrypted on device
- Sync via parent's iCloud account (optional)
- No third-party analytics or advertising
- COPPA compliant (verifiable parental consent required)

### Required Disclosures
The app will display clear disclosures:
- Parent setup explains all monitoring capabilities
- Child sees shield with explanation when apps blocked
- Privacy policy details all data handling
- Easy opt-out/uninstall for parent

---

## 6. Parental Consent Flow

### Step 1: Identity Verification
- Parent authenticates with Apple ID
- Credit card verification for COPPA compliance
- OR - Document upload for manual verification

### Step 2: Child Device Setup
- Physical access to child's device required
- QR code pairing between parent and child devices
- Child cannot remove app without parent authorization

### Step 3: Policy Configuration
- Age-appropriate templates (Young Child/Pre-Teen/Teen)
- Granular controls for app categories
- Schedule setup wizard

### Step 4: Ongoing Management
- Parent dashboard for remote management
- Real-time policy updates
- Usage reports and alerts

---

## 7. App Store Information

### App Description
AIGIS helps families navigate the AI era safely. As AI becomes part of daily life, parents need tools to ensure their children use AI responsibly. AIGIS provides:

✓ Control which AI apps your child can access
✓ Set time limits on social media and games
✓ Block distracting apps during homework time
✓ Monitor usage without invasive surveillance
✓ Safe AI Portal for supervised learning

**Privacy First:** AIGIS never captures screenshots, keystrokes, or message content. We only track app usage times and enforce your chosen boundaries.

**For Parents:** Easy setup with templates for different age groups. Remote management from your own device.

**For Kids:** Friendly blocking screens with "Ask Parent" option. No surprise lockouts—clear schedules they can see.

### Keywords
parental controls, screen time, family safety, AI safety, app blocker, child monitoring, digital wellbeing, family controls

### Support URL
https://aigis.family/support

### Marketing URL
https://aigis.family

---

## 8. Compliance Statements

### COPPA Compliance
- Verifiable parental consent obtained before monitoring
- No data collection from children under 13 without consent
- Data minimization: only necessary metadata collected
- Secure data handling with encryption
- Parent right to review and delete child's data

### App Store Guidelines 5.5
- App is designed for parental control of child's device
- Clear disclosure of all monitoring capabilities
- No surreptitious monitoring—all restrictions visible to child
- No circumvention of iOS security features

### FamilyControls Best Practices
- Authorization requested only once during setup
- Graceful handling if authorization revoked
- Clear UI indicating when monitoring is active
- Regular reminders to review and update policies

---

## 9. Supporting Materials

### Screenshots Included
1. Parent dashboard showing device status
2. App selection screen with categories
3. Schedule configuration interface
4. Child's shield screen when app blocked
5. Usage reports and statistics
6. Settings and privacy controls

### Video Demo
3-minute walkthrough of setup and usage included in App Store submission.

### Documentation
- Complete privacy policy
- Parent setup guide
- FAQ for common questions
- Technical support documentation

---

## 10. Contact Information

**Developer Name:** AIGIS Project Team
**Developer Account:** [Apple Developer Account]
**Contact Email:** entitlements@aigis.family
**Phone:** [Developer Phone]

**Technical Questions:**
For any questions about implementation or entitlement requirements, please contact us at the email above. We're committed to following Apple's guidelines and best practices for FamilyControls usage.

---

## 11. Additional Notes

### Why AIGIS is Different
Unlike traditional screen time apps, AIGIS is specifically designed for the AI era. We recognize that:
- AI chatbots present unique risks (jailbreaks, inappropriate content generation)
- Children need guidance using AI tools safely
- Parents need visibility into AI usage patterns
- Blocking alone isn't enough—education and safe alternatives matter

### Roadmap for Reviewers
- Phase 1: App blocking and scheduling (this submission)
- Phase 2: Safe AI Portal for supervised AI access
- Phase 3: Advanced content filtering (supervised mode)

### Commitment to Safety
We take child safety seriously. AIGIS includes:
- Distress signal detection (routes to emergency resources)
- Over-blocking prevention (easy parent override)
- Regular policy review reminders
- Abuse reporting mechanisms

---

**End of Application**

*Submitted for Apple FamilyControls Entitlement Review*
*Date: February 17, 2026*
