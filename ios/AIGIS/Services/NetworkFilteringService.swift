//
//  NetworkFilteringService.swift
//  AIGIS
//
//  Complete DNS and VPN-based filtering service
//

import Foundation
import NetworkExtension

@MainActor
class NetworkFilteringService: ObservableObject {
    static let shared = NetworkFilteringService()
    
    @Published var dnsStatus: DNSFilterStatus = .disabled
    @Published var vpnStatus: VPNStatus = .disconnected
    @Published var isLoading = false
    @Published var lastError: NetworkFilterError?
    
    private var dnsManager: NEDNSSettingsManager?
    private var vpnManager: NETunnelProviderManager?
    
    private init() {
        Task {
            await loadCurrentStatus()
        }
    }
    
    // MARK: - Status Types
    
    enum DNSFilterStatus: String, CaseIterable {
        case enabled
        case disabled
        case error
        case loading
        
        var displayName: String {
            switch self {
            case .enabled: return "Active"
            case .disabled: return "Disabled"
            case .error: return "Error"
            case .loading: return "Loading..."
            }
        }
        
        var color: String {
            switch self {
            case .enabled: return "green"
            case .disabled: return "gray"
            case .error: return "red"
            case .loading: return "blue"
            }
        }
    }
    
    enum VPNStatus: String, CaseIterable {
        case connected
        case disconnected
        case connecting
        case disconnecting
        case error
        
        var displayName: String {
            switch self {
            case .connected: return "Connected"
            case .disconnected: return "Disconnected"
            case .connecting: return "Connecting..."
            case .disconnecting: return "Disconnecting..."
            case .error: return "Error"
            }
        }
    }
    
    enum NetworkFilterError: Error, LocalizedError {
        case vpnNotConfigured
        case dnsConfigurationFailed
        case permissionDenied
        case invalidConfiguration
        case systemError(Error)
        case alreadyEnabled
        case alreadyDisabled
        
        var errorDescription: String? {
            switch self {
            case .vpnNotConfigured:
                return "VPN is not configured. Please set up VPN filtering first."
            case .dnsConfigurationFailed:
                return "Failed to configure DNS filtering."
            case .permissionDenied:
                return "Permission denied. Please check your VPN/DNS settings."
            case .invalidConfiguration:
                return "Invalid configuration provided."
            case .systemError(let error):
                return "System error: \(error.localizedDescription)"
            case .alreadyEnabled:
                return "Filtering is already enabled."
            case .alreadyDisabled:
                return "Filtering is already disabled."
            }
        }
    }
    
    // MARK: - DNS Filtering
    
    /// Enables DNS-over-HTTPS filtering with the specified provider
    func enableDNSFiltering(provider: DNSProvider = .cleanBrowsingFamily) async throws {
        guard dnsStatus != .enabled else {
            throw NetworkFilterError.alreadyEnabled
        }
        
        await MainActor.run {
            dnsStatus = .loading
            isLoading = true
            lastError = nil
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        do {
            let manager = NEDNSSettingsManager.shared()
            try await manager.loadFromPreferences()
            
            // Configure DNS-over-HTTPS
            let dnsSettings = NEDNSOverHTTPSSettings(servers: provider.servers)
            
            guard let serverURL = URL(string: provider.dohURL) else {
                throw NetworkFilterError.invalidConfiguration
            }
            
            dnsSettings.serverURL = serverURL
            dnsSettings.matchDomains = [""] // Match all domains
            
            manager.dnsSettings = dnsSettings
            
            // Enable on-demand to ensure DNS is always active
            let onDemandRule = NEOnDemandRuleConnect()
            onDemandRule.interfaceTypeMatch = .any
            manager.onDemandRules = [onDemandRule]
            
            try await manager.saveToPreferences()
            try await manager.loadFromPreferences()
            
            await MainActor.run {
                dnsStatus = .enabled
            }
            
        } catch {
            await MainActor.run {
                dnsStatus = .error
                lastError = .systemError(error)
            }
            throw NetworkFilterError.dnsConfigurationFailed
        }
    }
    
    /// Disables DNS filtering
    func disableDNSFiltering() async throws {
        guard dnsStatus != .disabled else {
            throw NetworkFilterError.alreadyDisabled
        }
        
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        do {
            let manager = NEDNSSettingsManager.shared()
            try await manager.loadFromPreferences()
            
            manager.dnsSettings = nil
            manager.onDemandRules = []
            
            try await manager.saveToPreferences()
            
            await MainActor.run {
                dnsStatus = .disabled
            }
            
        } catch {
            await MainActor.run {
                lastError = .systemError(error)
            }
            throw NetworkFilterError.dnsConfigurationFailed
        }
    }
    
    // MARK: - VPN Filtering
    
    /// Sets up the VPN tunnel for advanced filtering
    func setupVPNFiltering() async throws {
        await MainActor.run {
            isLoading = true
            lastError = nil
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        do {
            // Check if we already have a manager
            let managers = try await NETunnelProviderManager.loadAllFromPreferences()
            
            if let existing = managers.first(where: { $0.localizedDescription == "AIGIS Protection" }) {
                vpnManager = existing
                await MainActor.run {
                    updateVPNStatus(from: existing.connection.status)
                }
            } else {
                // Create new VPN configuration
                let newManager = NETunnelProviderManager()
                newManager.localizedDescription = "AIGIS Protection"
                
                let proto = NETunnelProviderProtocol()
                proto.providerBundleIdentifier = "com.aigis.ios.AIGISNetwork"
                proto.serverAddress = "127.0.0.1" // Local tunnel
                proto.includeAllNetworks = false
                proto.excludeLocalNetworks = true
                
                newManager.protocolConfiguration = proto
                newManager.isEnabled = true
                
                // Set on-demand rules
                let onDemandRule = NEOnDemandRuleConnect()
                onDemandRule.interfaceTypeMatch = .any
                newManager.onDemandRules = [onDemandRule]
                
                try await newManager.saveToPreferences()
                vpnManager = newManager
                
                await MainActor.run {
                    vpnStatus = .disconnected
                }
            }
        } catch {
            await MainActor.run {
                lastError = .systemError(error)
                vpnStatus = .error
            }
            throw NetworkFilterError.vpnNotConfigured
        }
    }
    
    /// Starts the VPN tunnel
    func startVPN() async throws {
        guard let manager = vpnManager else {
            throw NetworkFilterError.vpnNotConfigured
        }
        
        await MainActor.run {
            vpnStatus = .connecting
        }
        
        do {
            try await manager.connection.startVPNTunnel()
            await MainActor.run {
                vpnStatus = .connected
            }
        } catch {
            await MainActor.run {
                vpnStatus = .error
                lastError = .systemError(error)
            }
            throw NetworkFilterError.systemError(error)
        }
    }
    
    /// Stops the VPN tunnel
    func stopVPN() {
        vpnManager?.connection.stopVPNTunnel()
        vpnStatus = .disconnected
    }
    
    /// Removes VPN configuration
    func removeVPNConfiguration() async throws {
        guard let manager = vpnManager else {
            throw NetworkFilterError.vpnNotConfigured
        }
        
        stopVPN()
        
        do {
            try await manager.removeFromPreferences()
            vpnManager = nil
            vpnStatus = .disconnected
        } catch {
            throw NetworkFilterError.systemError(error)
        }
    }
    
    // MARK: - Combined Filtering
    
    /// Enables both DNS and VPN filtering for maximum protection
    func enableFullFiltering(dnsProvider: DNSProvider = .cleanBrowsingFamily) async throws {
        try await enableDNSFiltering(provider: dnsProvider)
        try await setupVPNFiltering()
        try await startVPN()
    }
    
    /// Disables all filtering
    func disableAllFiltering() async throws {
        stopVPN()
        try await disableDNSFiltering()
    }
    
    // MARK: - Status Monitoring
    
    private func loadCurrentStatus() async {
        // Check DNS status
        do {
            let manager = NEDNSSettingsManager.shared()
            try await manager.loadFromPreferences()
            
            await MainActor.run {
                if manager.dnsSettings != nil {
                    dnsStatus = .enabled
                } else {
                    dnsStatus = .disabled
                }
            }
        } catch {
            await MainActor.run {
                dnsStatus = .error
            }
        }
        
        // Check VPN status
        do {
            let managers = try await NETunnelProviderManager.loadAllFromPreferences()
            if let manager = managers.first(where: { $0.localizedDescription == "AIGIS Protection" }) {
                vpnManager = manager
                await MainActor.run {
                    updateVPNStatus(from: manager.connection.status)
                }
            }
        } catch {
            // VPN not configured
        }
    }
    
    private func updateVPNStatus(from neStatus: NEVPNStatus) {
        switch neStatus {
        case .connected:
            vpnStatus = .connected
        case .connecting:
            vpnStatus = .connecting
        case .disconnected:
            vpnStatus = .disconnected
        case .disconnecting:
            vpnStatus = .disconnecting
        case .reasserting:
            vpnStatus = .connecting
        case .invalid:
            vpnStatus = .error
        @unknown default:
            vpnStatus = .error
        }
    }
    
    // MARK: - Domain Lists
    
    func blockDomains(_ domains: [String]) {
        // In a full implementation, this would update the VPN tunnel's
        // domain blocklist via the packet provider
        print("Blocking domains: \(domains)")
    }
    
    func unblockDomains(_ domains: [String]) {
        print("Unblocking domains: \(domains)")
    }
}

// MARK: - DNS Provider Configuration

enum DNSProvider {
    case cleanBrowsingFamily    // Family filter - blocks adult content
    case cleanBrowsingAdult     // Adult filter - blocks explicit content
    case cloudflareFamily       // Cloudflare family filter
    case cloudflareSecurity     // Cloudflare security filter
    case openDNSFamily          // OpenDNS family shield
    case custom(url: String, servers: [String])
    
    var dohURL: String {
        switch self {
        case .cleanBrowsingFamily:
            return "https://doh.cleanbrowsing.org/doh/family-filter/"
        case .cleanBrowsingAdult:
            return "https://doh.cleanbrowsing.org/doh/adult-filter/"
        case .cloudflareFamily:
            return "https://family.cloudflare-dns.com/dns-query"
        case .cloudflareSecurity:
            return "https://security.cloudflare-dns.com/dns-query"
        case .openDNSFamily:
            return "https://doh.opendns.com/dns-query"
        case .custom(let url, _):
            return url
        }
    }
    
    var servers: [String] {
        switch self {
        case .cleanBrowsingFamily, .cleanBrowsingAdult:
            return ["185.228.168.168", "185.228.169.168"]
        case .cloudflareFamily:
            return ["1.1.1.3", "1.0.0.3"]
        case .cloudflareSecurity:
            return ["1.1.1.2", "1.0.0.2"]
        case .openDNSFamily:
            return ["208.67.222.222", "208.67.220.220"]
        case .custom(_, let servers):
            return servers
        }
    }
    
    var displayName: String {
        switch self {
        case .cleanBrowsingFamily:
            return "CleanBrowsing Family"
        case .cleanBrowsingAdult:
            return "CleanBrowsing Adult Filter"
        case .cloudflareFamily:
            return "Cloudflare Family"
        case .cloudflareSecurity:
            return "Cloudflare Security"
        case .openDNSFamily:
            return "OpenDNS Family Shield"
        case .custom:
            return "Custom DNS"
        }
    }
    
    var description: String {
        switch self {
        case .cleanBrowsingFamily:
            return "Blocks adult content, malicious sites, and mixed content"
        case .cleanBrowsingAdult:
            return "Blocks adult content only"
        case .cloudflareFamily:
            return "Blocks malware and adult content"
        case .cloudflareSecurity:
            return "Blocks malware and phishing sites"
        case .openDNSFamily:
            return "Pre-configured family protection"
        case .custom:
            return "Custom DNS-over-HTTPS configuration"
        }
    }
}