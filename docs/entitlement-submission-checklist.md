# Apple FamilyControls Entitlement - Submission Checklist

**Application Status:** READY FOR SUBMISSION
**Date Prepared:** February 17, 2026

---

## Pre-Submission Requirements

### 1. Apple Developer Account
- [ ] Active Apple Developer Program membership ($99/year)
- [ ] Account in good standing (no violations)
- [ ] Legal entity information up to date
- [ ] Tax and banking information complete

### 2. App ID Configuration
- [ ] Create App ID in Developer Portal: `com.aigis.family.ios`
- [ ] Enable "Family Controls" capability (once entitlement approved)
- [ ] Enable "Network Extensions" capability
- [ ] Enable "Push Notifications" capability
- [ ] Enable "App Groups" capability
- [ ] Enable "iCloud" capability (optional, for sync)

### 3. Required Documents (Prepare These)
- [ ] Completed entitlement application (see `apple-familycontrols-entitlement-application.md`)
- [ ] Privacy policy (`privacy-policy.md`)
- [ ] App Store description (included in application)
- [ ] Screenshots of app UI (parent + child views)
- [ ] 3-minute demo video walkthrough

---

## Submission Steps

### Step 1: Visit Apple Developer Contact Page
```
URL: https://developer.apple.com/contact/request/family-controls-entitlement/
```

### Step 2: Complete Web Form
Required fields typically include:
- **Developer Name:** [Your Name/Company]
- **Apple ID:** [Developer Apple ID]
- **Team ID:** [From Developer Portal]
- **App Name:** AIGIS - AI-Guided Integrity System
- **Bundle ID:** com.aigis.family.ios
- **App Description:** [See application document Section 2]

### Step 3: Upload Supporting Documents
Upload these files:
1. `apple-familycontrols-entitlement-application.md`
2. `privacy-policy.md`
3. App screenshots (6 required)
4. Demo video (mp4, max 500MB)

### Step 4: Submit and Wait
- Submit the form
- Note the reference number provided
- Expected response time: 2-6 weeks
- Check email (including spam folder) for questions from Apple

---

## Post-Submission Checklist

### While Waiting for Approval
- [ ] Continue iOS development with simulator testing
- [ ] Note: FamilyControls won't work on device without entitlement
- [ ] Prepare other App Store materials (icons, metadata)
- [ ] Complete TestFlight internal testing setup

### Upon Approval
- [ ] Log into Apple Developer Portal
- [ ] Add FamilyControls entitlement to App ID
- [ ] Regenerate provisioning profiles
- [ ] Update Xcode project with new profiles
- [ ] Test on physical device
- [ ] Submit to App Store for review

### If Rejected
- [ ] Read Apple's feedback carefully
- [ ] Address any concerns about use case
- [ ] Clarify any misunderstandings
- [ ] Resubmit with additional documentation if needed
- [ ] Consider appealing if rejection seems incorrect

---

## Common Rejection Reasons (Avoid These)

### 1. Insufficient Use Case
- **Avoid:** Generic parental control description
- **Do:** Explain specific AI-era safety features

### 2. Privacy Concerns
- **Avoid:** Vague privacy policy
- **Do:** Clearly state what is/isn't monitored (see our privacy policy)

### 3. Misleading Marketing
- **Avoid:** Claims about tracking messages/screenshots
- **Do:** Accurate description of metadata-only monitoring

### 4. Missing Disclosures
- **Avoid:** Hidden monitoring features
- **Do:** Clear child-visible indicators when restrictions active

---

## Reference Numbers

### Application Details
- **Bundle ID:** com.aigis.family.ios
- **Primary Category:** Utilities > Parental Controls
- **Target iOS:** 15.0+
- **Key Frameworks:** FamilyControls, ManagedSettings, DeviceActivity, NetworkExtension

### Contact Information
- **Developer Website:** https://aigis.family
- **Support Email:** entitlements@aigis.family
- **Privacy Email:** privacy@aigis.family

---

## Timeline

| Phase | Duration | Status |
|-------|----------|--------|
| Document Preparation | 1 day | ✅ Complete |
| Apple Submission | 1 day | ⏳ Ready to Submit |
| Apple Review | 2-6 weeks | ⏳ Pending |
| Post-Approval Setup | 2 days | ⏳ Pending |
| App Store Submission | 1-2 weeks | ⏳ Pending |

**Critical Path:** Entitlement approval is blocking for:
- Physical device testing of Screen Time features
- App Store submission
- Public beta via TestFlight

---

## Next Actions

1. **TODAY:** Submit entitlement application to Apple
2. **This Week:** Continue iOS development (simulator-compatible features)
3. **After Approval:** Device testing → TestFlight → App Store

---

## Related Documents

- `apple-familycontrols-entitlement-application.md` - Full application text
- `privacy-policy.md` - Privacy policy for submission
- `AIGIS.entitlements` - Entitlements configuration file
- `ios/AIGIS/README.md` - iOS project documentation

---

**Submission Prepared By:** Zoomie (AIGIS Lead Developer)
**Date:** February 17, 2026
