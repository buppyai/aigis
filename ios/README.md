# AIGIS iOS Consumer Tier

> SwiftUI-based iOS parental control app using Screen Time APIs

## Overview

This is the iOS Consumer Tier implementation of AIGIS (AI-Guided Integrity System). It uses Apple's Screen Time APIs (FamilyControls, ManagedSettings, DeviceActivity) to provide app blocking, scheduling, and restrictions on consumer iOS devices without requiring MDM/supervision.

## Architecture

```
AIGIS iOS App
├── AIGISApp (Main App)
├── AIGISCore (Shared Framework)
│   ├── Models (Policy, Device, Profile)
│   ├── Services (ScreenTime, Network, Sync)
│   └── Utilities
├── AIGISScreenTime (Screen Time Extension)
│   ├── DeviceActivityMonitor
│   └── ShieldConfiguration
├── AIGISNetwork (Network Extension)
│   └── PacketTunnelProvider
├── AIGISSafari (Safari Extension)
│   └── ContentBlocker
└── AIGISTests
```

## Requirements

- iOS 15.0+
- Xcode 15.0+
- Swift 5.9+
- Apple Developer Account (for FamilyControls entitlement)

## Setup

### 1. Clone and Open

```bash
cd ~/projects/aigis/ios
open AIGIS.xcodeproj
```

### 2. Configure Signing

- Select the project in Xcode
- Choose each target
- Set your Team and Bundle Identifier
- **Important:** The bundle identifier must be unique to your Apple Developer account

### 3. Request FamilyControls Entitlement

Before publishing to App Store:
1. Visit https://developer.apple.com/contact/request/family-controls-entitlement/
2. Submit request with app description
3. Wait 2-6 weeks for approval
4. Add entitlement to App ID in Developer Portal

## Features

### Phase 2 MVP

- [ ] FamilyControls authorization flow
- [ ] App blocking via ManagedSettingsStore
- [ ] Schedule enforcement via DeviceActivityMonitor
- [ ] Custom ShieldConfiguration (branded blocking overlay)
- [ ] DNS filtering via NEDNSSettingsManager
- [ ] VPN-based domain filtering via NEPacketTunnelProvider
- [ ] Admin remote policy push
- [ ] Safari Web Extension for AI chatbot monitoring

## Project Structure

```
ios/
├── AIGIS.xcodeproj/           # Xcode project
├── AIGIS/                     # Main app source
│   ├── App/
│   │   ├── AIGISApp.swift
│   │   └── AppDelegate.swift
│   ├── Views/
│   │   ├── ContentView.swift
│   │   ├── Onboarding/
│   │   ├── Dashboard/
│   │   ├── Settings/
│   │   └── Components/
│   ├── ViewModels/
│   ├── Models/
│   ├── Services/
│   └── Resources/
├── AIGISCore/                 # Shared framework
├── AIGISScreenTime/           # Screen Time extension
├── AIGISNetwork/              # Network extension
├── AIGISSafari/               # Safari extension
└── AIGISTests/                # Unit and UI tests
```

## Dependencies

- **FamilyControls** - Screen Time authorization and app selection
- **ManagedSettings** - Shield applications and web domains
- **DeviceActivity** - Monitor device usage and schedules
- **NetworkExtension** - VPN and DNS filtering

## License

Private - AIGIS Project
