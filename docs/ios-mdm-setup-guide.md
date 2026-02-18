# AIGIS iOS MDM Setup Guide

## Overview

This guide walks you through setting up Mobile Device Management (MDM) for AIGIS on iOS devices. MDM enables supervised mode, which allows for enhanced parental controls including TLS inspection for AI app monitoring.

## Prerequisites

### Hardware Requirements
- Mac computer running macOS 12+ (Monterey or later)
- USB cable for device connection
- Target iOS device (iPhone or iPad)

### Software Requirements
- Apple Configurator 2 (free from Mac App Store)
- OpenSSL (pre-installed on macOS)
- AIGIS CA certificate files

### Account Requirements
- Apple ID with two-factor authentication
- Apple Business Manager account (for enterprise deployment)
- GitHub account with access to AIGIS repository

## Step 1: Certificate Authority Setup

### Generate Root CA Certificate

Open Terminal on your Mac and run:

```bash
# Navigate to AIGIS certificates directory
cd ~/projects/aigis/ios/Certs

# Run the CA generation script
./generate_ca.sh
```

This creates:
- `aigis-ca.key` - Private key (keep secure!)
- `aigis-ca.crt` - Root certificate
- `aigis-ca.pem` - Certificate in PEM format

### Install CA on Your Mac

1. Double-click `aigis-ca.crt` in Finder
2. Keychain Access opens
3. Select "System" keychain
4. Click "Always Trust" for the certificate
5. Enter your Mac admin password

## Step 2: Prepare MDM Profile

### Create Configuration Profile

The MDM profile is located at:
`~/projects/aigis/ios/MDM/AIGIS_MDM_Configuration.mobileconfig`

This profile includes:
- VPN configuration for traffic routing
- Certificate trust settings
- Supervision identity
- Restrictions payload

### Customize the Profile

Edit the profile with your organization details:

```xml
<key>PayloadOrganization</key>
<string>Your Family Name</string>
<key>PayloadUUID</key>
<string>Generate new UUID with: uuidgen</string>
```

Generate a new UUID in Terminal:
```bash
uuidgen
```

## Step 3: Device Supervision with Apple Configurator

### Prepare the Device

1. **Backup the device** (Settings > [Your Name] > iCloud > iCloud Backup)
2. **Disable Find My** (Settings > [Your Name] > Find My > Find My iPhone)
3. **Erase all content** (if already set up) or use new device

### Supervise with Configurator

1. **Open Apple Configurator 2** on your Mac
2. **Connect the device** via USB
3. **Select the device** in Configurator
4. Click **"Prepare"** button
5. Choose **"Manual Configuration"**
6. Select **"Supervise devices"**
7. Choose **"Do not enroll in MDM"** (for now)
8. Create or select an **organization**
   - Name: Your family name
   - Department: Parental Controls
   - Email: Your email
   - Phone: Your phone
9. **Skip iCloud sign-in** during setup
10. **Complete device setup**

### Verify Supervision

On the device:
1. Open **Settings**
2. Go to **General** > **VPN & Device Management**
3. You should see **"This device is supervised"**

## Step 4: Install AIGIS Profile

### Method A: Direct Installation

1. **AirDrop the profile** to the device:
   ```bash
   # From your Mac
   airdrop ~/projects/aigis/ios/MDM/AIGIS_MDM_Configuration.mobileconfig
   ```

2. **On the device**, tap the profile in AirDrop
3. Tap **"Install"**
4. Enter device passcode
5. Tap **"Install"** again
6. Tap **"Trust"** for remote management

### Method B: Via Configurator

1. **In Apple Configurator**, select the device
2. Click **"Add"** > **"Profiles"**
3. Select `AIGIS_MDM_Configuration.mobileconfig`
4. Click **"Add"**

## Step 5: Install CA Certificate

### Send Certificate to Device

1. **AirDrop** `aigis-ca.crt` to the device
2. **Open** the certificate file
3. Tap **"Install"**
4. Go to **Settings** > **General** > **VPN & Device Management**
5. Find **AIGIS CA** under "Configuration Profile"
6. Tap **"Install"**
7. Go to **Settings** > **General** > **About** > **Certificate Trust Settings**
8. **Enable full trust** for AIGIS CA

## Step 6: Install AIGIS App

### Build and Install

1. **Open Xcode** on your Mac
2. **Open** `~/projects/aigis/ios/AIGIS.xcodeproj`
3. **Select target device** (the supervised iPhone/iPad)
4. **Build and run** (Cmd+R)

### Configure App

1. **Launch AIGIS** on device
2. **Grant permissions**:
   - VPN permission
   - Local network access
   - Notification permission
3. **Complete onboarding** in the app
4. **Link parent device** via QR code

## Step 7: Verification

### Test VPN Connection

1. Open **Settings** > **VPN**
2. Ensure **AIGIS VPN** is connected
3. Check **status indicator** shows green

### Test Certificate Pinning Detection

1. **Open AIGIS app** on supervised device
2. **Open an AI app** (ChatGPT, Claude)
3. **Check AIGIS dashboard** on parent device
4. Verify **app compatibility tier** is detected

### Test Content Filtering

1. **Try accessing** a blocked domain
2. **Verify** the AIGIS blocking page appears
3. **Check** parent notification is received

## Troubleshooting

### "Profile Installation Failed"

**Cause:** Certificate not trusted
**Solution:**
1. Ensure AIGIS CA is installed and trusted
2. Re-install profile after CA trust is enabled

### "VPN Not Connecting"

**Cause:** Network extension permission denied
**Solution:**
1. Settings > General > VPN & Device Management
2. Tap AIGIS profile
3. Ensure "VPN" is enabled

### "Supervision Not Showing"

**Cause:** Device not properly supervised
**Solution:**
1. Erase device again
2. Re-supervise with Configurator
3. Ensure "Supervise devices" was checked

### "Certificate Pinning Not Detected"

**Cause:** App using certificate pinning
**Solution:**
1. This is expected for some apps (ChatGPT, Claude)
2. AIGIS will use Tier 2 monitoring (screenshot OCR)
3. Check app compatibility matrix in dashboard

### "Can't Install CA Certificate"

**Cause:** Supervision required for trust
**Solution:**
1. Ensure device is supervised
2. Install profile before CA certificate
3. Enable trust in Certificate Trust Settings

## Security Best Practices

### Keep Private Keys Secure

- **Never share** `aigis-ca.key`
- **Store offline** in encrypted backup
- **Rotate annually** or if compromised

### Monitor Certificate Expiration

- CA certificates expire after 10 years
- Set calendar reminder for renewal
- Plan migration before expiration

### Regular Backups

- Backup Configurator organization settings
- Export profiles before modifications
- Document any custom configurations

## Next Steps

1. **Configure policies** in AIGIS admin dashboard
2. **Set up content filtering** rules
3. **Enable monitoring** for specific apps
4. **Test emergency override** features
5. **Review weekly reports** on parent device

## Support

For issues not covered in this guide:
- Check AIGIS documentation: `~/projects/aigis/docs/`
- Review ROADMAP.md for known limitations
- Submit issues to GitHub: https://github.com/buppyai/aigis/issues

## Quick Reference

### File Locations

```
~/projects/aigis/ios/Certs/           # CA certificates
~/projects/aigis/ios/MDM/             # MDM profiles
~/projects/aigis/ios/AIGIS/           # Main app code
~/projects/aigis/docs/                # Documentation
```

### Useful Commands

```bash
# Generate new UUID
uuidgen

# Check certificate validity
openssl x509 -in aigis-ca.crt -text -noout

# View device supervision status
# (On device: Settings > General > VPN & Device Management)
```

### Emergency Override

If device becomes unusable:
1. Connect to Mac with Configurator
2. Select device
3. Actions > Advanced > Erase All Content and Settings
4. Re-supervise and re-install

---

**Last Updated:** February 17, 2026  
**AIGIS Version:** Phase 2  
**iOS Support:** 15.0+
