//
//  WebFilteringView.swift
//  AIGIS
//
//  Web and DNS filtering management
//

import SwiftUI

struct WebFilteringView: View {
    @EnvironmentObject var networkService: NetworkFilteringService
    @State private var customDomain = ""
    @State private var blockedDomains: [String] = []
    
    var body: some View {
        NavigationView {
            List {
                // DNS Status Section
                Section(header: Text("DNS Filtering")) {
                    HStack {
                        Text("Status")
                        Spacer()
                        StatusBadge(status: networkService.dnsStatus)
                    }
                    
                    if networkService.dnsStatus == .disabled {
                        Button("Enable DNS Protection") {
                            Task {
                                try? await networkService.enableDNSFiltering()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.indigo)
                    } else if networkService.dnsStatus == .enabled {
                        Button("Disable DNS Protection") {
                            Task {
                                try? await networkService.disableDNSFiltering()
                            }
                        }
                        .foregroundStyle(.red)
                    }
                }
                
                // DNS Provider Selection
                Section(header: Text("DNS Provider")) {
                    NavigationLink("Select DNS Provider") {
                        DNSProviderView()
                    }
                }
                
                // VPN Status
                Section(header: Text("VPN Filtering")) {
                    HStack {
                        Text("VPN Status")
                        Spacer()
                        Text(networkService.vpnStatus.displayName)
                            .foregroundStyle(vpnStatusColor)
                    }
                    
                    if networkService.vpnStatus == .disconnected {
                        Button("Connect VPN") {
                            Task {
                                try? await networkService.setupVPNFiltering()
                                try? await networkService.startVPN()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.indigo)
                    } else if networkService.vpnStatus == .connected {
                        Button("Disconnect VPN") {
                            networkService.stopVPN()
                        }
                        .foregroundStyle(.red)
                    }
                }
                
                // Blocked Domains
                Section(header: Text("Blocked Websites")) {
                    ForEach(blockedDomains, id: \.self) { domain in
                        HStack {
                            Text(domain)
                            Spacer()
                            Image(systemName: "shield.fill")
                                .foregroundStyle(.red)
                        }
                    }
                    .onDelete(perform: removeDomain)
                    
                    HStack {
                        TextField("Enter domain to block", text: $customDomain)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                        
                        Button("Add") {
                            addDomain()
                        }
                        .disabled(customDomain.isEmpty)
                    }
                }
                
                // AI Domain Blocking
                Section(header: Text("AI Services")) {
                    Toggle("Block AI Chat Websites", isOn: .constant(true))
                    
                    ForEach(AIAappDefinitions.aiWebDomains, id: \.self) { domain in
                        HStack {
                            Text(domain)
                                .font(.caption)
                            Spacer()
                            Image(systemName: "shield.fill")
                                .foregroundStyle(.red)
                        }
                    }
                }
                
                // Protection Level
                Section(header: Text("Protection Level"), footer: Text("Higher protection may impact browsing speed")) {
                    Picker("Level", selection: .constant(1)) {
                        Text("Standard").tag(0)
                        Text("Strict").tag(1)
                        Text("Maximum").tag(2)
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle("Web Filtering")
        }
    }
    
    private var vpnStatusColor: Color {
        switch networkService.vpnStatus {
        case .connected:
            return .green
        case .connecting, .disconnecting:
            return .orange
        case .disconnected:
            return .gray
        case .error:
            return .red
        }
    }
    
    private func addDomain() {
        guard !customDomain.isEmpty else { return }
        blockedDomains.append(customDomain)
        networkService.blockDomains([customDomain])
        customDomain = ""
    }
    
    private func removeDomain(at offsets: IndexSet) {
        let removed = offsets.map { blockedDomains[$0] }
        blockedDomains.remove(atOffsets: offsets)
        networkService.unblockDomains(removed)
    }
}

// MARK: - Status Badge

struct StatusBadge: View {
    let status: NetworkFilteringService.DNSFilterStatus
    
    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            Text(status.displayName)
                .font(.subheadline)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(statusColor.opacity(0.15))
        .cornerRadius(12)
    }
    
    private var statusColor: Color {
        switch status {
        case .enabled:
            return .green
        case .disabled:
            return .gray
        case .error:
            return .red
        case .loading:
            return .blue
        }
    }
}

// MARK: - DNS Provider View

struct DNSProviderView: View {
    @EnvironmentObject var networkService: NetworkFilteringService
    @State private var selectedProvider: DNSProvider = .cleanBrowsingFamily
    
    var body: some View {
        List {
            Section(header: Text("Family-Friendly DNS")) {
                ProviderRow(
                    provider: .cleanBrowsingFamily,
                    isSelected: selectedProvider == .cleanBrowsingFamily
                ) {
                    selectProvider(.cleanBrowsingFamily)
                }
                
                ProviderRow(
                    provider: .cloudflareFamily,
                    isSelected: selectedProvider == .cloudflareFamily
                ) {
                    selectProvider(.cloudflareFamily)
                }
                
                ProviderRow(
                    provider: .openDNSFamily,
                    isSelected: selectedProvider == .openDNSFamily
                ) {
                    selectProvider(.openDNSFamily)
                }
            }
            
            Section(header: Text("Security-Focused DNS")) {
                ProviderRow(
                    provider: .cloudflareSecurity,
                    isSelected: selectedProvider == .cloudflareSecurity
                ) {
                    selectProvider(.cloudflareSecurity)
                }
            }
        }
        .navigationTitle("DNS Provider")
    }
    
    private func selectProvider(_ provider: DNSProvider) {
        selectedProvider = provider
        Task {
            try? await networkService.enableDNSFiltering(provider: provider)
        }
    }
}

struct ProviderRow: View {
    let provider: DNSProvider
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(provider.displayName)
                        .font(.headline)
                    Text(provider.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.indigo)
                }
            }
        }
    }
}

#Preview {
    WebFilteringView()
        .environmentObject(NetworkFilteringService.shared)
}