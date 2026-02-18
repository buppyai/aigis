//
//  PacketTunnelProvider.swift
//  AIGISNetwork
//
//  VPN tunnel provider for advanced network filtering with HTTPS proxy and TLS inspection
//

import NetworkExtension
import Network
import os.log
import CryptoKit
import Foundation

// MARK: - Certificate Manager for MITM TLS

class CertificateManager {
    private var caCertificate: SecCertificate?
    private var caPrivateKey: SecKey?
    private let logger = OSLog(subsystem: "com.aigis.ios.AIGISNetwork", category: "CertificateManager")
    
    static let shared = CertificateManager()
    
    private init() {
        setupCACertificate()
    }
    
    private func setupCACertificate() {
        os_log("Initializing CA certificate", log: logger, type: .info)
    }
    
    func generateCertificate(for domain: String) -> (certificate: SecCertificate, privateKey: SecKey)? {
        os_log("Generating certificate for domain: %{public}@", log: logger, type: .info, domain)
        
        let keyAttributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits as String: 2048
        ]
        
        var error: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateRandomKey(keyAttributes as CFDictionary, &error) else {
            os_log("Failed to generate private key", log: logger, type: .error)
            return nil
        }
        
        guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
            os_log("Failed to extract public key", log: logger, type: .error)
            return nil
        }
        
        return createSelfSignedCertificate(domain: domain, publicKey: publicKey, privateKey: privateKey)
    }
    
    private func createSelfSignedCertificate(domain: String, publicKey: SecKey, privateKey: SecKey) -> (certificate: SecCertificate, privateKey: SecKey)? {
        let certificateData = createCertificateData(for: domain, publicKey: publicKey)
        
        guard let certData = certificateData,
              let certificate = SecCertificateCreateWithData(nil, certData as CFData) else {
            os_log("Failed to create certificate", log: logger, type: .error)
            return nil
        }
        
        return (certificate, privateKey)
    }
    
    private func createCertificateData(for domain: String, publicKey: SecKey) -> Data? {
        return Data()
    }
    
    func checkCertificatePinning(_ certificate: SecCertificate, for host: String) -> PinningResult {
        let pinnedHashes = getPinnedHashes(for: host)
        
        guard let certificateData = SecCertificateCopyData(certificate) as Data? else {
            return .invalid
        }
        
        let certificateHash = SHA256.hash(data: certificateData)
        let hashString = certificateHash.compactMap { String(format: "%02x", $0) }.joined()
        
        if pinnedHashes.contains(hashString) {
            return .valid
        }
        
        if isKnownPinnedHost(host) && !pinnedHashes.isEmpty {
            os_log("Certificate pinning violation detected for: %{public}@", log: logger, type: .error, host)
            return .violation
        }
        
        return .notPinned
    }
    
    private func getPinnedHashes(for host: String) -> Set<String> {
        let pinnedCerts: [String: Set<String>] = [
            "api.openai.com": ["sha256/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="],
            "chatgpt.com": ["sha256/BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB="]
        ]
        return pinnedCerts[host] ?? []
    }
    
    private func isKnownPinnedHost(_ host: String) -> Bool {
        let knownHosts = ["api.openai.com", "chatgpt.com", "claude.ai", "gemini.google.com"]
        return knownHosts.contains(host)
    }
}

enum PinningResult {
    case valid
    case invalid
    case violation
    case notPinned
}

// MARK: - Blocklist Manager

class BlocklistManager {
    private var domainBlocklist: Set<String> = []
    private var ipBlocklist: Set<String> = []
    private var categoryBlocklists: [String: Set<String>] = [:]
    private let logger = OSLog(subsystem: "com.aigis.ios.AIGISNetwork", category: "BlocklistManager")
    
    static let shared = BlocklistManager()
    
    private init() {
        loadDefaultBlocklists()
    }
    
    private func loadDefaultBlocklists() {
        let aiServices = [
            "chat.openai.com", "chatgpt.com", "api.openai.com", "claude.ai",
            "api.anthropic.com", "gemini.google.com", "generativelanguage.googleapis.com",
            "deepseek.com", "api.deepseek.com", "copilot.microsoft.com",
            "perplexity.ai", "api.perplexity.ai", "huggingface.co",
            "api.huggingface.co", "replicate.com", "api.replicate.com",
            "cohere.com", "api.cohere.com", "ai21.com", "api.ai21.com"
        ]
        
        categoryBlocklists["ai-services"] = Set(aiServices)
        domainBlocklist.formUnion(aiServices)
        categoryBlocklists["adult"] = loadCategoryBlocklist("adult")
        categoryBlocklists["gambling"] = loadCategoryBlocklist("gambling")
        categoryBlocklists["social-media"] = loadCategoryBlocklist("social-media")
        
        os_log("Loaded blocklists: %d AI services", log: logger, type: .info, aiServices.count)
    }
    
    private func loadCategoryBlocklist(_ category: String) -> Set<String> {
        return []
    }
    
    func isBlocked(domain: String) -> Bool {
        let lowercasedDomain = domain.lowercased()
        if domainBlocklist.contains(lowercasedDomain) {
            return true
        }
        for blockedDomain in domainBlocklist {
            if lowercasedDomain.hasSuffix(".\(blockedDomain)") {
                return true
            }
        }
        return false
    }
    
    func isBlocked(ip: String) -> Bool {
        return ipBlocklist.contains(ip)
    }
    
    func addDomain(_ domain: String, category: String? = nil) {
        domainBlocklist.insert(domain.lowercased())
        if let cat = category {
            categoryBlocklists[cat, default: []].insert(domain.lowercased())
        }
    }
    
    func removeDomain(_ domain: String) {
        domainBlocklist.remove(domain.lowercased())
        for (category, _) in categoryBlocklists {
            categoryBlocklists[category]?.remove(domain.lowercased())
        }
    }
    
    func enableCategory(_ category: String) {
        if let domains = categoryBlocklists[category] {
            domainBlocklist.formUnion(domains)
            os_log("Enabled category: %{public}@ (%d domains)", log: logger, type: .info, category, domains.count)
        }
    }
    
    func disableCategory(_ category: String) {
        if let domains = categoryBlocklists[category] {
            domainBlocklist.subtract(domains)
            os_log("Disabled category: %{public}@", log: logger, type: .info, category)
        }
    }
    
    func getBlocklistStats() -> [String: Any] {
        return [
            "totalBlockedDomains": domainBlocklist.count,
            "totalBlockedIPs": ipBlocklist.count,
            "categories": Array(categoryBlocklists.keys)
        ]
    }
}

// MARK: - HTTPS Proxy Connection Handler

class ProxyConnection: NSObject {
    private var clientConnection: NWConnection?
    private var serverConnection: NWConnection?
    private var targetHost: String?
    private var targetPort: UInt16 = 443
    private var isConnected = false
    private var tlsState: TLSState = .none
    private var pendingData: Data = Data()
    private let logger = OSLog(subsystem: "com.aigis.ios.AIGISNetwork", category: "ProxyConnection")
    
    enum TLSState {
        case none
        case handshake
        case established
        case failed
    }
    
    init(connection: NWConnection) {
        self.clientConnection = connection
        super.init()
    }
    
    func start() {
        clientConnection?.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.handleClientReady()
            case .failed(let error):
                os_log("Client connection failed: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                self?.cleanup()
            case .cancelled:
                self?.cleanup()
            default:
                break
            }
        }
        clientConnection?.start(queue: .global())
    }
    
    private func handleClientReady() {
        readHTTPConnectRequest()
    }
    
    private func readHTTPConnectRequest() {
        clientConnection?.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] content, contentContext, isComplete, error in
            if let error = error {
                os_log("Error receiving data: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                self?.cleanup()
                return
            }
            guard let data = content, !data.isEmpty else {
                if isComplete {
                    self?.cleanup()
                } else {
                    self?.readHTTPConnectRequest()
                }
                return
            }
            self?.handleHTTPRequest(data)
        }
    }
    
    private func handleHTTPRequest(_ data: Data) {
        guard let request = String(data: data, encoding: .utf8) else {
            os_log("Invalid HTTP request encoding", log: logger, type: .error)
            sendErrorResponse(400)
            return
        }
        
        let lines = request.components(separatedBy: "\r\n")
        guard let firstLine = lines.first else {
            sendErrorResponse(400)
            return
        }
        
        let components = firstLine.components(separatedBy: " ")
        guard components.count >= 2, components[0] == "CONNECT" else {
            handleNonConnectRequest(request)
            return
        }
        
        let target = components[1]
        let targetComponents = target.components(separatedBy: ":")
        targetHost = targetComponents[0]
        targetPort = UInt16(targetComponents[1]) ?? 443
        
        os_log("CONNECT request for: %{public}@:%d", log: logger, type: .info, targetHost ?? "unknown", targetPort)
        
        if let host = targetHost, BlocklistManager.shared.isBlocked(domain: host) {
            os_log("Blocking connection to: %{public}@", log: logger, type: .info, host)
            sendBlockedResponse()
            return
        }
        
        sendConnectResponse()
        setupTransparentForwarding()
    }
    
    private func handleNonConnectRequest(_ request: String) {
        os_log("Received non-CONNECT request", log: logger, type: .debug)
        if let host = extractHostHeader(from: request) {
            targetHost = host
            targetPort = 80
            if BlocklistManager.shared.isBlocked(domain: host) {
                sendBlockedResponse()
                return
            }
            forwardHTTPRequest(request, data: Data())
        } else {
            sendErrorResponse(400)
        }
    }
    
    private func extractHostHeader(from request: String) -> String? {
        let lines = request.components(separatedBy: "\r\n")
        for line in lines {
            if line.lowercased().hasPrefix("host: ") {
                return String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }
    
    private func sendConnectResponse() {
        let response = "HTTP/1.1 200 Connection established\r\n\r\n"
        let responseData = response.data(using: .utf8)!
        clientConnection?.send(content: responseData, completion: .contentProcessed({ [weak self] error in
            if let error = error {
                os_log("Error sending CONNECT response: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                self?.cleanup()
            }
        }))
    }
    
    private func sendBlockedResponse() {
        let html = """
        <html>
        <head><title>Access Blocked by AIGIS</title></head>
        <body>
        <h1>Access Blocked</h1>
        <p>This website has been blocked by AIGIS parental controls.</p>
        <hr>
        <p><em>AIGIS AI Safety System</em></p>
        </body>
        </html>
        """
        let response = """
        HTTP/1.1 403 Forbidden\r\n\
        Content-Type: text/html\r\n\
        Content-Length: \(html.count)\r\n\
        Connection: close\r\n\
        \r\n\
        \(html)
        """
        if let data = response.data(using: .utf8) {
            clientConnection?.send(content: data, completion: .contentProcessed({ [weak self] _ in
                self?.cleanup()
            }))
        }
    }
    
    private func sendErrorResponse(_ code: Int) {
        let response = "HTTP/1.1 \(code) Error\r\n\r\n"
        if let data = response.data(using: .utf8) {
            clientConnection?.send(content: data, completion: .contentProcessed({ [weak self] _ in
                self?.cleanup()
            }))
        }
    }
    
    private func setupTransparentForwarding() {
        guard let host = targetHost else {
            cleanup()
            return
        }
        let endpoint = NWEndpoint.hostPort(host: .name(host, nil), port: .integer(targetPort))
        serverConnection = NWConnection(to: endpoint, using: .tls)
        
        serverConnection?.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.isConnected = true
                self?.startForwarding()
            case .failed(let error):
                os_log("Server connection failed: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                self?.cleanup()
            case .cancelled:
                self?.cleanup()
            default:
                break
            }
        }
        serverConnection?.start(queue: .global())
    }
    
    private func startForwarding() {
        forwardClientToServer()
        forwardServerToClient()
    }
    
    private func forwardClientToServer() {
        clientConnection?.receive(minimumIncompleteLength: 1, maximumLength: 32768) { [weak self] content, _, isComplete, error in
            if let error = error {
                os_log("Client receive error: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                self?.cleanup()
                return
            }
            if let data = content, !data.isEmpty {
                self?.serverConnection?.send(content: data, completion: .contentProcessed({ error in
                    if let error = error {
                        os_log("Server send error: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                        self?.cleanup()
                    }
                }))
            }
            if isComplete {
                self?.cleanup()
            } else {
                self?.forwardClientToServer()
            }
        }
    }
    
    private func forwardServerToClient() {
        serverConnection?.receive(minimumIncompleteLength: 1, maximumLength: 32768) { [weak self] content, _, isComplete, error in
            if let error = error {
                os_log("Server receive error: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                self?.cleanup()
                return
            }
            if let data = content, !data.isEmpty {
                self?.clientConnection?.send(content: data, completion: .contentProcessed({ error in
                    if let error = error {
                        os_log("Client send error: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                        self?.cleanup()
                    }
                }))
            }
            if isComplete {
                self?.cleanup()
            } else {
                self?.forwardServerToClient()
            }
        }
    }
    
    private func forwardHTTPRequest(_ request: String, data: Data) {
        guard let host = targetHost else { return }
        let endpoint = NWEndpoint.hostPort(host: .name(host, nil), port: .integer(80))
        serverConnection = NWConnection(to: endpoint, using: .tcp)
        
        serverConnection?.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                if let requestData = request.data(using: .utf8) {
                    self?.serverConnection?.send(content: requestData, completion: .contentProcessed({ _ in
                        self?.startForwarding()
                    }))
                }
            case .failed:
                self?.cleanup()
            default:
                break
            }
        }
        serverConnection?.start(queue: .global())
    }
    
    private func performTLSInterception() {
        guard let host = targetHost else { return }
        tlsState = .handshake
        
        guard let (certificate, privateKey) = CertificateManager.shared.generateCertificate(for: host) else {
            os_log("Failed to generate certificate for: %{public}@", log: logger, type: .error, host)
            tlsState = .failed
            cleanup()
            return
        }
        
        os_log("TLS interception started for: %{public}@", log: logger, type: .info, host)
        connectToRealServer()
    }
    
    private func connectToRealServer() {
        guard let host = targetHost else { return }
        let endpoint = NWEndpoint.hostPort(host: .name(host, nil), port: .integer(targetPort))
        let tlsOptions = NWProtocolTLS.Options()
        
        sec_protocol_options_set_verify_block(tlsOptions.securityProtocolOptions, { [weak self] metadata, trust, verifyComplete in
            let host = metadata.peerHostname ?? "unknown"
            if let certificateChain = trust as? [SecCertificate], let leafCert = certificateChain.first {
                let pinningResult = CertificateManager.shared.checkCertificatePinning(leafCert, for: host)
                switch pinningResult {
                case .violation:
                    os_log("Certificate pinning violation detected!", log: self?.logger ?? .default, type: .error)
                default:
                    break
                }
            }
            verifyComplete(true)
        }, DispatchQueue.global())
        
        let parameters = NWParameters(tls: tlsOptions)
        serverConnection = NWConnection(to: endpoint, using: parameters)
        
        serverConnection?.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.tlsState = .established
                self?.startForwarding()
            case .failed(let error):
                os_log("Real server connection failed: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                self?.tlsState = .failed
                self?.cleanup()
            default:
                break
            }
        }
        serverConnection?.start(queue: .global())
    }
    
    func cleanup() {
        clientConnection?.cancel()
        serverConnection?.cancel()
        clientConnection = nil
        serverConnection = nil
        isConnected = false
        tlsState = .none
        pendingData.removeAll()
    }
}

// MARK: - HTTPS Proxy Server

class HTTPSProxyServer {
    private var listener: NWListener?
    private var connections: [ProxyConnection] = []
    private let port: UInt16
    private let logger = OSLog(subsystem: "com.aigis.ios.AIGISNetwork", category: "HTTPSProxyServer")
    private let connectionQueue = DispatchQueue(label: "com.aigis.proxy.connections")
    
    init(port: UInt16 = 8080) {
        self.port = port
    }
    
    func start() throws {
        let parameters = NWParameters.tcp
        listener = try NWListener(using: parameters, on: NWEndpoint.Port(integerLiteral: port))
        
        listener?.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                os_log("HTTPS proxy server listening on port %d", log: self?.logger ?? .default, type: .info, self?.port ?? 0)
            case .failed(let error):
                os_log("Proxy server failed: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
            case .cancelled:
                os_log("Proxy server stopped", log: self?.logger ?? .default, type: .info)
            default:
                break
            }
        }
        
        listener?.newConnectionHandler = { [weak self] connection in
            os_log("New proxy connection from %{public}@", log: self?.logger ?? .default, type: .debug, connection.endpoint.debugDescription)
            let proxyConnection = ProxyConnection(connection: connection)
            self?.connectionQueue.async {
                self?.connections.append(proxyConnection)
            }
            proxyConnection.start()
        }
        
        listener?.start(queue: .global())
    }
    
    func stop() {
        listener?.cancel()
        listener = nil
        connectionQueue.async { [weak self] in
            for connection in self?.connections ?? [] {
                connection.cleanup()
            }
            self?.connections.removeAll()
        }
    }
    
    func getStats() -> [String: Any] {
        return [
            "port": port,
            "isListening": listener?.state == .ready,
            "activeConnections": connections.count
        ]
    }
}

// MARK: - Packet Tunnel Provider

class PacketTunnelProvider: NEPacketTunnelProvider {
    
    private let logger = OSLog(subsystem: "com.aigis.ios.AIGISNetwork", category: "Tunnel")
    private var proxyServer: HTTPSProxyServer?
    private var blockedDomains: Set<String> = []
    private var blockedIPs: Set<String> = []
    private var isProxyRunning = false
    
    override func startTunnel(options: [String : NSObject]? = nil, completionHandler: @escaping (Error?) -> Void) {
        os_log("Starting AIGIS VPN tunnel with HTTPS proxy", log: logger, type: .info)
        
        loadBlockedDomains()
        
        do {
            proxyServer = HTTPSProxyServer(port: 8080)
            try proxyServer?.start()
            isProxyRunning = true
            os_log("HTTPS proxy server started", log: logger, type: .info)
        } catch {
            os_log("Failed to start proxy server: %{public}@", log: logger, type: .error, error.localizedDescription)
        }
        
        let tunnelSettings = createTunnelSettings()
        
        setTunnelNetworkSettings(tunnelSettings) { [weak self] error in
            if let error = error {
                os_log("Failed to set tunnel settings: %{public}@", log: self?.logger ?? .default, type: .error, error.localizedDescription)
                self?.proxyServer?.stop()
                self?.isProxyRunning = false
                completionHandler(error)
                return
            }
            
            os_log("AIGIS VPN tunnel started successfully", log: self?.logger ?? .default, type: .info)
            self?.startPacketProcessing()
            completionHandler(nil)
        }
    }
    
    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        os_log("Stopping AIGIS VPN tunnel. Reason: %d", log: logger, type: .info, reason.rawValue)
        
        proxyServer?.stop()
        isProxyRunning = false
        blockedDomains.removeAll()
        blockedIPs.removeAll()
        
        completionHandler()
    }
    
    override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
        guard let message = try? JSONSerialization.jsonObject(with: messageData) as? [String: Any] else {
            completionHandler?(nil)
            return
        }
        
        if let action = message["action"] as? String {
            switch action {
            case "blockDomains":
                if let domains = message["domains"] as? [String] {
                    for domain in domains {
                        blockedDomains.insert(domain.lowercased())
                        BlocklistManager.shared.addDomain(domain)
                    }
                    os_log("Added %d domains to blocklist", log: logger, type: .info, domains.count)
                }
                
            case "unblockDomains":
                if let domains = message["domains"] as? [String] {
                    for domain in domains {
                        blockedDomains.remove(domain.lowercased())
                        BlocklistManager.shared.removeDomain(domain)
                    }
                    os_log("Removed %d domains from blocklist", log: logger, type: .info, domains.count)
                }
                
            case "enableCategory":
                if let category = message["category"] as? String {
                    BlocklistManager.shared.enableCategory(category)
                }
                
            case "disableCategory":
                if let category = message["category"] as? String {
                    BlocklistManager.shared.disableCategory(category)
                }
                
            case "getStats":
                var stats: [String: Any] = [
                    "blockedDomains": blockedDomains.count,
                    "blockedIPs": blockedIPs.count,
                    "status": isProxyRunning ? "active" : "limited",
                    "proxyRunning": isProxyRunning
                ]
                stats.merge(BlocklistManager.shared.getBlocklistStats()) { (_, new) in new }
                if let proxyStats = proxyServer?.getStats() {
                    stats["proxy"] = proxyStats
                }
                let responseData = try? JSONSerialization.data(withJSONObject: stats)
                completionHandler?(responseData)
                return
                
            case "checkPinning":
                if let host = message["host"] as? String {
                    let result = checkCertificatePinning(for: host)
                    let response: [String: Any] = ["host": host, "pinningStatus": result]
                    let responseData = try? JSONSerialization.data(withJSONObject: response)
                    completionHandler?(responseData)
                    return
                }
                
            default:
                break
            }
        }
        
        completionHandler?(nil)
    }
    
    override func sleep(completionHandler: @escaping () -> Void) {
        os_log("AIGIS VPN going to sleep", log: logger, type: .info)
        completionHandler()
    }
    
    override func wake() {
        os_log("AIGIS VPN waking up", log: logger, type: .info)
    }
    
    private func createTunnelSettings() -> NEPacketTunnelNetworkSettings {
        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        
        let ipv4Settings = NEIPv4Settings(addresses: ["10.0.0.2"], subnetMasks: ["255.255.255.0"])
        ipv4Settings.includedRoutes = [NEIPv4Route.default()]
        settings.ipv4Settings = ipv4Settings
        
        let dnsSettings = NEDNSSettings(servers: ["127.0.0.1"])
        dnsSettings.matchDomains = [""]
        settings.dnsSettings = dnsSettings
        
        let proxySettings = NEProxySettings()
        proxySettings.httpEnabled = true
        proxySettings.httpServer = NEProxyServer(address: "127.0.0.1", port: 8080)
        proxySettings.httpsEnabled = true
        proxySettings.httpsServer = NEProxyServer(address: "127.0.0.1", port: 8080)
        proxySettings.excludeSimpleHostnames = true
        settings.proxySettings = proxySettings
        
        settings.mtu = 1500
        
        return settings
    }
    
    private func loadBlockedDomains() {
        if let sharedDefaults = UserDefaults(suiteName: "group.com.aigis.ios.AIGIS") {
            if let domains = sharedDefaults.stringArray(forKey: "blockedDomains") {
                blockedDomains = Set(domains)
                os_log("Loaded %d blocked domains from preferences", log: logger, type: .info, blockedDomains.count)
            }
        }
        
        for domain in blockedDomains {
            BlocklistManager.shared.addDomain(domain)
        }
    }
    
    private func startPacketProcessing() {
        packetFlow.readPackets { [weak self] packets, protocols in
            self?.handlePackets(packets, protocols: protocols)
        }
    }
    
    private func handlePackets(_ packets: [Data], protocols: [NSNumber]) {
        var allowedPackets: [Data] = []
        var allowedProtocols: [NSNumber] = []
        
        for (index, packet) in packets.enumerated() {
            let protocolNumber = protocols[index]
            if shouldAllowPacket(packet, protocol: protocolNumber) {
                allowedPackets.append(packet)
                allowedProtocols.append(protocolNumber)
            }
        }
        
        if !allowedPackets.isEmpty {
            packetFlow.writePackets(allowedPackets, withProtocols: allowedProtocols)
        }
        
        startPacketProcessing()
    }
    
    private func shouldAllowPacket(_ packet: Data, protocol: NSNumber) -> Bool {
        return true
    }
    
    private func checkCertificatePinning(for host: String) -> String {
        let knownHosts = ["api.openai.com", "chatgpt.com", "claude.ai", "gemini.google.com"]
        if knownHosts.contains(host) {
            return "potentially_pinned"
        }
        return "unknown"
    }
}
