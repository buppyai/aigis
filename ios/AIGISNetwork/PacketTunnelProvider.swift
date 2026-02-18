//
//  PacketTunnelProvider.swift
//  AIGISNetwork
//
//  VPN tunnel provider for advanced network filtering
//

import NetworkExtension
import os.log

class PacketTunnelProvider: NEPacketTunnelProvider {
    
    private let logger = OSLog(subsystem: "com.aigis.ios.AIGISNetwork", category: "Tunnel")
    private var blockedDomains: Set<String> = []
    private var blockedIPs: Set<String> = []
    
    override func startTunnel(options: [String : NSObject]? = nil, completionHandler: @escaping (Error?) -> Void) {
        os_log("Starting AIGIS VPN tunnel", log: logger, type: .info)
        
        // Load blocked domains from configuration
        loadBlockedDomains()
        
        // Configure the tunnel
        let tunnelSettings = createTunnelSettings()
        
        setTunnelNetworkSettings(tunnelSettings) { [weak self] error in
            if let error = error {
                os_log("Failed to set tunnel settings: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                completionHandler(error)
                return
            }
            
            os_log("AIGIS VPN tunnel started successfully", log: self?.logger ?? .default, type: .info)
            
            // Start packet processing
            self?.startPacketProcessing()
            
            completionHandler(nil)
        }
    }
    
    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        os_log("Stopping AIGIS VPN tunnel. Reason: %d", log: logger, type: .info, reason.rawValue)
        
        // Clean up
        blockedDomains.removeAll()
        blockedIPs.removeAll()
        
        completionHandler()
    }
    
    override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
        // Handle messages from the main app
        guard let message = try? JSONSerialization.jsonObject(with: messageData) as? [String: Any] else {
            completionHandler?(nil)
            return
        }
        
        if let action = message["action"] as? String {
            switch action {
            case "blockDomains":
                if let domains = message["domains"] as? [String] {
                    blockedDomains.formUnion(domains)
                    os_log("Added %d domains to blocklist", log: logger, type: .info, domains.count)
                }
                
            case "unblockDomains":
                if let domains = message["domains"] as? [String] {
                    blockedDomains.subtract(domains)
                    os_log("Removed %d domains from blocklist", log: logger, type: .info, domains.count)
                }
                
            case "getStats":
                let stats: [String: Any] = [
                    "blockedDomains": blockedDomains.count,
                    "blockedIPs": blockedIPs.count,
                    "status": "active"
                ]
                let responseData = try? JSONSerialization.data(withJSONObject: stats)
                completionHandler?(responseData)
                return
                
            default:
                break
            }
        }
        
        completionHandler?(nil)
    }
    
    override func sleep(completionHandler: @escaping () -> Void) {
        // Called when the system is going to sleep
        os_log("AIGIS VPN going to sleep", log: logger, type: .info)
        completionHandler()
    }
    
    override func wake() {
        // Called when the system wakes up
        os_log("AIGIS VPN waking up", log: logger, type: .info)
    }
    
    // MARK: - Private Methods
    
    private func createTunnelSettings() -> NEPacketTunnelNetworkSettings {
        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        
        // Configure IPv4
        let ipv4Settings = NEIPv4Settings(addresses: ["10.0.0.2"], subnetMasks: ["255.255.255.0"])
        ipv4Settings.includedRoutes = [NEIPv4Route.default()]
        settings.ipv4Settings = ipv4Settings
        
        // Configure DNS
        let dnsSettings = NEDNSSettings(servers: ["127.0.0.1"]) // Will use local DNS filtering
        dnsSettings.matchDomains = [""] // Match all domains
        settings.dnsSettings = dnsSettings
        
        // Configure MTU
        settings.mtu = 1500
        
        return settings
    }
    
    private func loadBlockedDomains() {
        // Load the blocked domains list from shared configuration
        if let sharedDefaults = UserDefaults(suiteName: "group.com.aigis.ios.AIGIS") {
            if let domains = sharedDefaults.stringArray(forKey: "blockedDomains") {
                blockedDomains = Set(domains)
                os_log("Loaded %d blocked domains", log: logger, type: .info, blockedDomains.count)
            }
        }
        
        // Add default AI domains if needed
        let defaultBlockedDomains = [
            "chat.openai.com",
            "chatgpt.com",
            "claude.ai",
            "gemini.google.com",
            "deepseek.com",
            "copilot.microsoft.com",
            "perplexity.ai"
        ]
        
        blockedDomains.formUnion(defaultBlockedDomains)
    }
    
    private func startPacketProcessing() {
        // Read packets from the tunnel
        packetFlow.readPackets { [weak self] packets, protocols in
            self?.handlePackets(packets, protocols: protocols)
        }
    }
    
    private func handlePackets(_ packets: [Data], protocols: [NSNumber]) {
        // Process each packet
        var allowedPackets: [Data] = []
        var allowedProtocols: [NSNumber] = []
        
        for (index, packet) in packets.enumerated() {
            let protocolNumber = protocols[index]
            
            if shouldAllowPacket(packet, protocol: protocolNumber) {
                allowedPackets.append(packet)
                allowedProtocols.append(protocolNumber)
            } else {
                // Packet was blocked - log if needed
                os_log("Blocked packet", log: logger, type: .debug)
            }
        }
        
        // Write allowed packets back to the tunnel
        if !allowedPackets.isEmpty {
            packetFlow.writePackets(allowedPackets, withProtocols: allowedProtocols)
        }
        
        // Continue reading packets
        startPacketProcessing()
    }
    
    private func shouldAllowPacket(_ packet: Data, protocol: NSNumber) -> Bool {
        // Basic packet filtering logic
        // In a full implementation, this would:
        // 1. Parse the packet (IP, TCP/UDP headers)
        // 2. Check destination against blocked domains/IPs
        // 3. Return false if blocked, true if allowed
        
        // For now, allow all packets
        // The actual filtering is done at the DNS level
        return true
    }
    
    // MARK: - DNS Filtering
    
    private func isDomainBlocked(_ domain: String) -> Bool {
        let lowercasedDomain = domain.lowercased()
        
        // Check exact match
        if blockedDomains.contains(lowercasedDomain) {
            return true
        }
        
        // Check if domain is a subdomain of a blocked domain
        for blockedDomain in blockedDomains {
            if lowercasedDomain.hasSuffix(".\(blockedDomain)") || lowercasedDomain == blockedDomain {
                return true
            }
        }
        
        return false
    }
}