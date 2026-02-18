//
//  SettingsView.swift
//  AIGIS
//
//  App settings and configuration
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var authManager: AuthorizationManager
    @EnvironmentObject var policyStore: PolicyStore
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true
    @AppStorage("emergencyOverrideEnabled") private var emergencyOverrideEnabled = true
    @State private var showingResetConfirmation = false
    @State private var showingAuthDetails = false
    
    var body: some View {
        NavigationView {
            List {
                // Protection Status
                Section(header: Text("Protection Status")) {
                    HStack {
                        Image(systemName: policyStore.enforcementStatus == .active ? "shield.checkered" : "shield.slash")
                            .font(.title2)
                            .foregroundStyle(policyStore.enforcementStatus == .active ? .green : .gray)
                        
                        VStack(alignment: .leading) {
                            Text("AIGIS Protection")
                                .font(.headline)
                            Text(policyStore.enforcementStatus.displayName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        
                        Spacer()
                    }
                    
                    if policyStore.enforcementStatus == .active || policyStore.enforcementStatus == .scheduled {
                        Button("Pause Protection") {
                            policyStore.pauseEnforcement(duration: 300) // 5 minutes
                        }
                        .foregroundStyle(.orange)
                    } else if policyStore.enforcementStatus == .paused {
                        Button("Resume Protection") {
                            Task {
                                await policyStore.resumeEnforcement()
                            }
                        }
                        .foregroundStyle(.green)
                    }
                }
                
                // Authorization
                Section(header: Text("Screen Time Authorization")) {
                    HStack {
                        Text("Status")
                        Spacer()
                        AuthorizationStatusBadge(status: authManager.authorizationState)
                    }
                    
                    if authManager.authorizationState != .authorized {
                        Button("Request Authorization") {
                            Task {
                                try? await authManager.requestAuthorization()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.indigo)
                    }
                    
                    Button("View Authorization Details") {
                        showingAuthDetails = true
                    }
                }
                
                // Notifications
                Section(header: Text("Notifications")) {
                    Toggle("Enable Notifications", isOn: $notificationsEnabled)
                    
                    if notificationsEnabled {
                        NavigationLink("Configure Alerts") {
                            NotificationSettingsView()
                        }
                    }
                }
                
                // Emergency Override
                Section(header: Text("Emergency"), footer: Text("Emergency override allows temporary access during urgent situations")) {
                    Toggle("Enable Emergency Override", isOn: $emergencyOverrideEnabled)
                    
                    if emergencyOverrideEnabled {
                        Button("Trigger Emergency Override") {
                            triggerEmergencyOverride()
                        }
                        .foregroundStyle(.red)
                    }
                }
                
                // Policies
                Section(header: Text("Policies")) {
                    NavigationLink("Active Policy") {
                        PolicyDetailsView()
                    }
                    
                    Button("Apply Child Safe Policy") {
                        Task {
                            await policyStore.applyPolicy(PolicyStore.childSafePolicy)
                        }
                    }
                    
                    Button("Apply Teen Policy") {
                        Task {
                            await policyStore.applyPolicy(PolicyStore.teenPolicy)
                        }
                    }
                    
                    Button("Apply Minimal Policy") {
                        Task {
                            await policyStore.applyPolicy(PolicyStore.minimalPolicy)
                        }
                    }
                }
                
                // Sync
                Section(header: Text("Device Management")) {
                    Button("Sync with Server") {
                        Task {
                            await policyStore.fetchPolicyFromServer()
                        }
                    }
                    
                    NavigationLink("Device Information") {
                        DeviceInfoView()
                    }
                }
                
                // Reset
                Section {
                    Button("Remove All Restrictions", role: .destructive) {
                        showingResetConfirmation = true
                    }
                }
                
                // About
                Section(header: Text("About")) {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0 (MVP)")
                            .foregroundStyle(.secondary)
                    }
                    
                    HStack {
                        Text("Build")
                        Spacer()
                        Text("2026.02.17")
                            .foregroundStyle(.secondary)
                    }
                    
                    Link("Privacy Policy", destination: URL(string: "https://aigis.io/privacy")!)
                    Link("Terms of Service", destination: URL(string: "https://aigis.io/terms")!)
                    Link("Help & Support", destination: URL(string: "https://aigis.io/support")!)
                }
            }
            .navigationTitle("Settings")
            .alert("Remove All Restrictions?", isPresented: $showingResetConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Remove", role: .destructive) {
                    policyStore.removeAllRestrictions()
                }
            } message: {
                Text("This will remove all active restrictions and policies from this device.")
            }
            .sheet(isPresented: $showingAuthDetails) {
                AuthorizationDetailsView()
            }
        }
    }
    
    private func triggerEmergencyOverride() {
        // Implement emergency override logic
        // This might require a PIN or biometric verification
        policyStore.pauseEnforcement(duration: 1800) // 30 minutes
    }
}

// MARK: - Authorization Status Badge

struct AuthorizationStatusBadge: View {
    let status: AuthorizationManager.AuthorizationState
    
    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            Text(statusText)
                .font(.subheadline)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(statusColor.opacity(0.15))
        .cornerRadius(12)
    }
    
    private var statusColor: Color {
        switch status {
        case .authorized:
            return .green
        case .notDetermined:
            return .orange
        case .denied:
            return .red
        }
    }
    
    private var statusText: String {
        switch status {
        case .authorized:
            return "Authorized"
        case .notDetermined:
            return "Required"
        case .denied:
            return "Denied"
        }
    }
}

// MARK: - Supporting Views

struct NotificationSettingsView: View {
    @AppStorage("alertViolations") private var alertViolations = true
    @AppStorage("alertTimeLimits") private var alertTimeLimits = true
    @AppStorage("alertScheduleChanges") private var alertScheduleChanges = true
    
    var body: some View {
        Form {
            Section(header: Text("Alert Types")) {
                Toggle("Violation Alerts", isOn: $alertViolations)
                Toggle("Time Limit Warnings", isOn: $alertTimeLimits)
                Toggle("Schedule Changes", isOn: $alertScheduleChanges)
            }
        }
        .navigationTitle("Notifications")
    }
}

struct PolicyDetailsView: View {
    @EnvironmentObject var policyStore: PolicyStore
    
    var body: some View {
        Form {
            if let policy = policyStore.currentPolicy {
                Section(header: Text("Policy Information")) {
                    LabeledContent("Name", value: policy.name)
                    LabeledContent("ID", value: policy.id)
                    if let description = policy.description {
                        LabeledContent("Description", value: description)
                    }
                    LabeledContent("Enforcement", value: policy.enforcementLevel.rawValue)
                }
                
                Section(header: Text("Restrictions")) {
                    Toggle("Block AI Apps", isOn: .constant(policy.blockAIApps))
                    Toggle("Require Safe Portal", isOn: .constant(policy.requireSafeAIPortal))
                }
                
                Section(header: Text("Statistics")) {
                    LabeledContent("Blocked Apps", value: "\(policy.blockedApps.count)")
                    LabeledContent("Blocked Domains", value: "\(policy.blockedDomains.count)")
                }
            } else {
                Text("No active policy")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Policy Details")
    }
}

struct DeviceInfoView: View {
    var body: some View {
        Form {
            Section(header: Text("Device")) {
                LabeledContent("Name", value: UIDevice.current.name)
                LabeledContent("Model", value: UIDevice.current.model)
                LabeledContent("System", value: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
            }
            
            Section(header: Text("AIGIS")) {
                LabeledContent("Device ID", value: getDeviceIdentifier())
                LabeledContent("Last Sync", value: "Never")
            }
        }
        .navigationTitle("Device Information")
    }
    
    private func getDeviceIdentifier() -> String {
        // In production, this would return the actual device identifier
        return "AIGIS-\(UUID().uuidString.prefix(8))"
    }
}

struct AuthorizationDetailsView: View {
    @EnvironmentObject var authManager: AuthorizationManager
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Authorization State")) {
                    HStack {
                        Text("Current Status")
                        Spacer()
                        Text(authManager.authorizationState.rawValue.capitalized)
                            .foregroundStyle(.secondary)
                    }
                    
                    if let error = authManager.lastError {
                        HStack {
                            Text("Last Error")
                            Spacer()
                            Text(error.localizedDescription)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                }
                
                Section(header: Text("Actions")) {
                    Button("Refresh Authorization Status") {
                        Task {
                            await authManager.verifyAuthorizationStatus()
                        }
                    }
                    
                    Button("Open Settings") {
                        authManager.openSettings()
                    }
                    
                    Button("Reset Authorization") {
                        authManager.resetAuthorizationState()
                    }
                    .foregroundStyle(.orange)
                }
                
                Section(header: Text("Information")) {
                    Text("AIGIS uses Apple's Screen Time APIs to protect this device. Authorization is required to block apps and websites.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Authorization")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(AuthorizationManager.shared)
        .environmentObject(PolicyStore.shared)
}