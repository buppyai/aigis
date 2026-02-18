//
//  SupabaseService.swift
//  AIGIS
//
//  Supabase backend integration with real-time sync and offline queue
//

import Foundation
import Supabase
import Network

@MainActor
class SupabaseService: ObservableObject {
    static let shared = SupabaseService()
    
    // MARK: - Published Properties
    @Published var syncStatus: SyncStatus = .idle
    @Published var isAuthenticated = false
    @Published var currentDevice: DeviceRecord?
    @Published var currentPolicy: PolicyRecord?
    @Published var lastSyncTime: Date?
    @Published var pendingOperationsCount: Int = 0
    
    // MARK: - Configuration
    private let supabaseURL: URL
    private let supabaseAnonKey: String
    private var supabase: SupabaseClient?
    
    // MARK: - State
    private var deviceToken: String?
    private var accessToken: String?
    private var refreshToken: String?
    private var tokenExpiration: Date?
    private var realtimeChannel: RealtimeChannel?
    private var deviceRecordId: UUID?
    
    // MARK: - Offline Queue
    private var offlineQueue: [PendingOperation] = []
    private let maxRetries = 3
    private let retryDelay: TimeInterval = 5.0
    
    // MARK: - Network Monitoring
    private let networkMonitor = NWPathMonitor()
    private var isNetworkAvailable = true
    
    // MARK: - Persistence
    private let userDefaults = UserDefaults.standard
    private let queueKey = "supabase_offline_queue"
    private let deviceKey = "supabase_device_record"
    private let authKey = "supabase_auth_tokens"
    
    // MARK: - Initialization
    
    private init() {
        // Configuration - replace with your actual Supabase credentials
        // These should ideally come from environment or secure storage
        self.supabaseURL = URL(string: ProcessInfo.processInfo.environment["SUPABASE_URL"] 
            ?? "https://your-project.supabase.co")!
        self.supabaseAnonKey = ProcessInfo.processInfo.environment["SUPABASE_ANON_KEY"] 
            ?? "your-anon-key"
        
        setupNetworkMonitoring()
        loadOfflineQueue()
        loadCachedDevice()
        loadCachedAuth()
    }
    
    // MARK: - Setup
    
    func initialize() async throws {
        guard supabase == nil else { return }
        
        // Initialize Supabase client
        let client = SupabaseClient(
            supabaseURL: supabaseURL,
            supabaseKey: supabaseAnonKey
        )
        
        self.supabase = client
        
        // Check if we have cached auth and try to restore session
        if let _ = accessToken {
            try? await refreshSession()
        }
        
        // Start listening for connectivity changes
        startNetworkMonitoring()
    }
    
    private func setupNetworkMonitoring() {
        networkMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                let wasOffline = !(self?.isNetworkAvailable ?? true)
                self?.isNetworkAvailable = path.status == .satisfied
                
                // If we came back online, process offline queue
                if wasOffline && path.status == .satisfied {
                    self?.syncStatus = .idle
                    await self?.processOfflineQueue()
                } else if path.status != .satisfied {
                    self?.syncStatus = .offline
                }
            }
        }
    }
    
    private func startNetworkMonitoring() {
        networkMonitor.start(queue: DispatchQueue.global(qos: .utility))
    }
    
    // MARK: - Device Registration & Authentication
    
    /// Register a new device or authenticate an existing one
    func registerDevice(deviceId: String, deviceName: String, osVersion: String) async throws -> DeviceRecord {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        guard isNetworkAvailable else {
            // Queue for later
            let operation = try PendingOperation(
                type: .registerDevice,
                payload: DeviceRegistrationPayload(
                    deviceId: deviceId,
                    deviceName: deviceName,
                    osVersion: osVersion
                ),
                priority: 10
            )
            offlineQueue.append(operation)
            saveOfflineQueue()
            throw SupabaseError.offline
        }
        
        syncStatus = .syncing
        
        do {
            // Check if device already exists
            let existingDevice: DeviceRecord? = try await client
                .from("devices")
                .select()
                .eq("device_id", value: deviceId)
                .single()
                .execute()
                .value
            
            let device: DeviceRecord
            
            if var existing = existingDevice {
                // Update existing device
                existing = DeviceRecord(
                    id: existing.id,
                    deviceId: deviceId,
                    deviceToken: deviceToken ?? "",
                    deviceName: deviceName,
                    platform: "iOS",
                    osVersion: osVersion,
                    userId: existing.userId,
                    isActive: true,
                    lastSeen: Date(),
                    createdAt: existing.createdAt,
                    updatedAt: Date()
                )
                
                device = try await client
                    .from("devices")
                    .update(existing)
                    .eq("id", value: existing.id)
                    .single()
                    .execute()
                    .value
            } else {
                // Create new device
                let newDevice = DeviceRecord(
                    deviceId: deviceId,
                    deviceToken: deviceToken ?? "",
                    deviceName: deviceName,
                    osVersion: osVersion
                )
                
                device = try await client
                    .from("devices")
                    .insert(newDevice)
                    .select()
                    .single()
                    .execute()
                    .value
            }
            
            self.currentDevice = device
            self.deviceRecordId = device.id
            self.isAuthenticated = true
            
            // Cache device info
            cacheDevice(device)
            
            // Subscribe to real-time updates for this device
            try await subscribeToPolicyUpdates(deviceId: deviceId)
            
            // Fetch current policy assignment
            try await fetchCurrentPolicy(for: deviceId)
            
            syncStatus = .idle
            lastSyncTime = Date()
            
            return device
            
        } catch {
            syncStatus = .error(.authenticationFailed)
            throw SupabaseError.authenticationFailed
        }
    }
    
    /// Authenticate device using stored credentials
    func authenticateDevice(deviceId: String) async throws -> DeviceRecord {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        let device: DeviceRecord = try await client
            .from("devices")
            .select()
            .eq("device_id", value: deviceId)
            .single()
            .execute()
            .value
        
        self.currentDevice = device
        self.deviceRecordId = device.id
        self.isAuthenticated = true
        
        cacheDevice(device)
        
        // Subscribe to real-time updates
        try await subscribeToPolicyUpdates(deviceId: deviceId)
        
        return device
    }
    
    /// Update device token (e.g., for push notifications)
    func updateDeviceToken(_ token: String) async throws {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        guard let deviceId = deviceRecordId else {
            throw SupabaseError.notFound
        }
        
        self.deviceToken = token
        
        guard isNetworkAvailable else {
            let operation = try PendingOperation(
                type: .syncDevice,
                payload: ["device_token": token],
                priority: 5
            )
            offlineQueue.append(operation)
            saveOfflineQueue()
            return
        }
        
        try await client
            .from("devices")
            .update(["device_token": token, "updated_at": ISO8601DateFormatter().string(from: Date())])
            .eq("id", value: deviceId)
            .execute()
    }
    
    /// Refresh authentication session
    private func refreshSession() async throws {
        // Implementation depends on your auth strategy
        // Could use refresh tokens or re-authenticate with device credentials
        guard let token = refreshToken else {
            throw SupabaseError.authenticationFailed
        }
        
        // Token refresh logic here
        // This is a placeholder - implement based on your auth flow
    }
    
    // MARK: - Policy CRUD Operations
    
    /// Fetch the currently assigned policy for this device
    func fetchCurrentPolicy(for deviceId: String) async throws -> AIGISPolicy? {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        guard isNetworkAvailable else {
            // Return cached policy if available
            if let cached = currentPolicy {
                return cached.configuration.toAIGISPolicy(
                    id: cached.id,
                    name: cached.name,
                    description: cached.description,
                    createdAt: cached.createdAt,
                    updatedAt: cached.updatedAt
                )
            }
            throw SupabaseError.offline
        }
        
        syncStatus = .syncing
        
        do {
            // Get active policy assignment
            let assignment: DevicePolicyAssignment? = try await client
                .from("device_policies")
                .select("*, policies(*)")
                .eq("device_id", value: deviceId)
                .eq("is_active", value: true)
                .maybeSingle()
                .execute()
                .value
            
            guard let policyAssignment = assignment else {
                syncStatus = .idle
                return nil
            }
            
            // Fetch full policy details
            let policy: PolicyRecord = try await client
                .from("policies")
                .select()
                .eq("id", value: policyAssignment.policyId)
                .single()
                .execute()
                .value
            
            self.currentPolicy = policy
            syncStatus = .idle
            lastSyncTime = Date()
            
            return policy.configuration.toAIGISPolicy(
                id: policy.id,
                name: policy.name,
                description: policy.description,
                createdAt: policy.createdAt,
                updatedAt: policy.updatedAt
            )
            
        } catch {
            syncStatus = .error(.decodingError(error))
            throw error
        }
    }
    
    /// Fetch all available policies for the device
    func fetchAvailablePolicies(for deviceId: String) async throws -> [PolicyRecord] {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        let policies: [PolicyRecord] = try await client
            .from("policies")
            .select()
            .eq("is_active", value: true)
            .execute()
            .value
        
        return policies
    }
    
    /// Update policy on server (for admin/parent devices)
    func updatePolicy(_ policy: PolicyRecord) async throws -> PolicyRecord {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        let updated: PolicyRecord = try await client
            .from("policies")
            .update(policy)
            .eq("id", value: policy.id)
            .select()
            .single()
            .execute()
            .value
        
        return updated
    }
    
    // MARK: - Alert/Event Logging
    
    /// Report a violation/alert to Supabase
    func reportAlert(_ event: ViolationEvent) async throws {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        let alert = AlertRecord(
            from: event,
            deviceRecordId: deviceRecordId,
            policyId: currentPolicy?.id
        )
        
        guard isNetworkAvailable else {
            // Queue for later sync
            let operation = try PendingOperation(
                type: .reportAlert,
                payload: alert,
                priority: 8 // High priority for alerts
            )
            offlineQueue.append(operation)
            saveOfflineQueue()
            return
        }
        
        do {
            try await client
                .from("alerts")
                .insert(alert)
                .execute()
        } catch {
            // Queue for retry if server error
            let operation = try PendingOperation(
                type: .reportAlert,
                payload: alert,
                priority: 8
            )
            offlineQueue.append(operation)
            saveOfflineQueue()
            throw SupabaseError.networkError(error)
        }
    }
    
    /// Batch report multiple alerts
    func reportAlerts(_ events: [ViolationEvent]) async throws {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        let alerts = events.map { AlertRecord(from: $0, deviceRecordId: deviceRecordId, policyId: currentPolicy?.id) }
        
        guard isNetworkAvailable else {
            // Queue all for later
            for alert in alerts {
                let operation = try PendingOperation(
                    type: .reportAlert,
                    payload: alert,
                    priority: 8
                )
                offlineQueue.append(operation)
            }
            saveOfflineQueue()
            return
        }
        
        try await client
            .from("alerts")
            .insert(alerts)
            .execute()
    }
    
    /// Fetch alert history for device
    func fetchAlertHistory(for deviceId: String, limit: Int = 100, offset: Int = 0) async throws -> [AlertRecord] {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        let alerts: [AlertRecord] = try await client
            .from("alerts")
            .select()
            .eq("device_id", value: deviceId)
            .order("created_at", ascending: false)
            .limit(limit)
            .range(from: offset, to: offset + limit - 1)
            .execute()
            .value
        
        return alerts
    }
    
    // MARK: - Device Status Sync
    
    /// Sync device status to server
    func syncDeviceStatus(_ status: DeviceStatus) async throws {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        guard let deviceId = currentDevice?.deviceId else {
            throw SupabaseError.notFound
        }
        
        let statusRecord = DeviceStatusRecord(
            deviceId: deviceId,
            deviceRecordId: deviceRecordId,
            status: status
        )
        
        guard isNetworkAvailable else {
            let operation = try PendingOperation(
                type: .updateStatus,
                payload: statusRecord,
                priority: 3
            )
            offlineQueue.append(operation)
            saveOfflineQueue()
            return
        }
        
        // Insert status record
        try await client
            .from("device_status")
            .insert(statusRecord)
            .execute()
        
        // Update device's last_seen
        if let recordId = deviceRecordId {
            try await client
                .from("devices")
                .update(["last_seen": ISO8601DateFormatter().string(from: Date())])
                .eq("id", value: recordId)
                .execute()
        }
    }
    
    // MARK: - Real-time Policy Updates
    
    /// Subscribe to real-time policy updates for this device
    private func subscribeToPolicyUpdates(deviceId: String) async throws {
        guard let client = supabase else {
            throw SupabaseError.notConfigured
        }
        
        // Leave existing channel if any
        if let channel = realtimeChannel {
            await client.realtime.removeChannel(channel)
        }
        
        // Create new channel for device-specific updates
        let channel = client.realtime.channel("device:\(deviceId)")
        
        // Subscribe to policy changes
        let _ = channel.postgresChange(
            InsertAction.self,
            table: "device_policies"
        ) { [weak self] action in
            Task { @MainActor in
                await self?.handlePolicyChange(action: action)
            }
        }
        
        let _ = channel.postgresChange(
            UpdateAction.self,
            table: "device_policies"
        ) { [weak self] action in
            Task { @MainActor in
                await self?.handlePolicyUpdate(action: action)
            }
        }
        
        try await channel.subscribe()
        self.realtimeChannel = channel
    }
    
    private func handlePolicyChange(action: InsertAction) async {
        // New policy assigned - fetch and apply
        do {
            if let deviceId = currentDevice?.deviceId {
                if let policy = try await fetchCurrentPolicy(for: deviceId) {
                    await MainActor.run {
                        NotificationCenter.default.post(
                            name: .policyUpdated,
                            object: nil,
                            userInfo: ["policy": policy]
                        )
                    }
                }
            }
        } catch {
            print("Failed to fetch updated policy: \(error)")
        }
    }
    
    private func handlePolicyUpdate(action: UpdateAction) async {
        // Policy updated - fetch and apply
        await handlePolicyChange(action: InsertAction(schema: "", table: "", commitTimestamp: Date(), errors: nil, record: [:], oldRecord: [:]))
    }
    
    /// Unsubscribe from real-time updates
    func unsubscribeFromUpdates() async {
        guard let client = supabase, let channel = realtimeChannel else { return }
        await client.realtime.removeChannel(channel)
        realtimeChannel = nil
    }
    
    // MARK: - Offline Queue Management
    
    /// Process all pending offline operations
    func processOfflineQueue() async {
        guard isNetworkAvailable, !offlineQueue.isEmpty else { return }
        
        syncStatus = .syncing
        var completed = 0
        var failed = 0
        var remaining: [PendingOperation] = []
        
        // Sort by priority (higher first)
        let sortedQueue = offlineQueue.sorted { $0.priority > $1.priority }
        
        for operation in sortedQueue {
            do {
                try await processOperation(operation)
                completed += 1
            } catch {
                var updatedOperation = operation
                // Increment retry count
                let newRetryCount = operation.retryCount + 1
                
                if newRetryCount < maxRetries {
                    // Keep in queue for retry
                    let encoder = JSONEncoder()
                    let decoder = JSONDecoder()
                    
                    if let data = try? encoder.encode(operation),
                       var dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        dict["retry_count"] = newRetryCount
                        dict["last_error"] = error.localizedDescription
                        
                        if let newData = try? JSONSerialization.data(withJSONObject: dict),
                           let newOp = try? decoder.decode(PendingOperation.self, from: newData) {
                            remaining.append(newOp)
                        }
                    }
                } else {
                    failed += 1
                    // Log permanent failure
                    print("Operation \(operation.id) failed after \(maxRetries) retries: \(error)")
                }
            }
        }
        
        offlineQueue = remaining
        pendingOperationsCount = remaining.count
        saveOfflineQueue()
        
        syncStatus = remaining.isEmpty ? .idle : .error(.maxRetriesExceeded)
        
        if completed > 0 || failed > 0 {
            print("Offline sync completed: \(completed) succeeded, \(failed) failed, \(remaining.count) pending")
        }
    }
    
    private func processOperation(_ operation: PendingOperation) async throws {
        switch operation.type {
        case .registerDevice:
            let payload = try operation.decodedPayload(DeviceRegistrationPayload.self)
            _ = try await registerDevice(
                deviceId: payload.deviceId,
                deviceName: payload.deviceName,
                osVersion: payload.osVersion
            )
            
        case .updatePolicy:
            // Handle policy updates
            break
            
        case .reportAlert:
            let alert = try operation.decodedPayload(AlertRecord.self)
            guard let client = supabase else { throw SupabaseError.notConfigured }
            try await client.from("alerts").insert(alert).execute()
            
        case .updateStatus:
            let status = try operation.decodedPayload(DeviceStatusRecord.self)
            guard let client = supabase else { throw SupabaseError.notConfigured }
            try await client.from("device_status").insert(status).execute()
            
        case .syncDevice:
            guard let client = supabase, let deviceId = deviceRecordId else {
                throw SupabaseError.notConfigured
            }
            if let updates = try? JSONSerialization.jsonObject(with: operation.payload) as? [String: Any] {
                try await client.from("devices").update(updates).eq("id", value: deviceId).execute()
            }
        }
    }
    
    /// Clear the offline queue (use with caution)
    func clearOfflineQueue() {
        offlineQueue.removeAll()
        pendingOperationsCount = 0
        saveOfflineQueue()
    }
    
    // MARK: - Persistence Helpers
    
    private func saveOfflineQueue() {
        if let data = try? JSONEncoder().encode(offlineQueue) {
            userDefaults.set(data, forKey: queueKey)
        }
        pendingOperationsCount = offlineQueue.count
    }
    
    private func loadOfflineQueue() {
        guard let data = userDefaults.data(forKey: queueKey) else { return }
        if let queue = try? JSONDecoder().decode([PendingOperation].self, from: data) {
            offlineQueue = queue
            pendingOperationsCount = queue.count
        }
    }
    
    private func cacheDevice(_ device: DeviceRecord) {
        if let data = try? JSONEncoder().encode(device) {
            userDefaults.set(data, forKey: deviceKey)
        }
    }
    
    private func loadCachedDevice() {
        guard let data = userDefaults.data(forKey: deviceKey) else { return }
        if let device = try? JSONDecoder().decode(DeviceRecord.self, from: data) {
            currentDevice = device
            deviceRecordId = device.id
        }
    }
    
    private func saveAuthTokens(access: String, refresh: String, expiresAt: Date) {
        let tokens: [String: Any] = [
            "access_token": access,
            "refresh_token": refresh,
            "expires_at": expiresAt.timeIntervalSince1970
        ]
        userDefaults.set(tokens, forKey: authKey)
    }
    
    private func loadCachedAuth() {
        guard let tokens = userDefaults.dictionary(forKey: authKey) else { return }
        
        if let access = tokens["access_token"] as? String,
           let refresh = tokens["refresh_token"] as? String,
           let expires = tokens["expires_at"] as? TimeInterval {
            self.accessToken = access
            self.refreshToken = refresh
            self.tokenExpiration = Date(timeIntervalSince1970: expires)
        }
    }
    
    // MARK: - Cleanup
    
    func signOut() async {
        await unsubscribeFromUpdates()
        
        currentDevice = nil
        currentPolicy = nil
        isAuthenticated = false
        deviceRecordId = nil
        accessToken = nil
        refreshToken = nil
        
        userDefaults.removeObject(forKey: deviceKey)
        userDefaults.removeObject(forKey: authKey)
    }
}

// MARK: - Supporting Types

struct DeviceRegistrationPayload: Codable {
    let deviceId: String
    let deviceName: String
    let osVersion: String
}

// MARK: - Notifications

extension Notification.Name {
    static let policyUpdated = Notification.Name("com.aigis.policyUpdated")
    static let deviceAuthenticated = Notification.Name("com.aigis.deviceAuthenticated")
    static let syncCompleted = Notification.Name("com.aigis.syncCompleted")
}
