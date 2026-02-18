//
//  DeviceSyncService.swift
//  AIGIS
//
//  Handles communication with AIGIS backend via Supabase
//

import Foundation
import UIKit

actor DeviceSyncService {
    static let shared = DeviceSyncService()
    
    // MARK: - Dependencies
    private let supabaseService = SupabaseService.shared
    private var deviceIdentifier: String?
    
    // MARK: - Configuration
    private var isSupabaseEnabled = true
    
    private init() {
        // Check if Supabase credentials are configured
        let supabaseURL = ProcessInfo.processInfo.environment["SUPABASE_URL"]
        let supabaseKey = ProcessInfo.processInfo.environment["SUPABASE_ANON_KEY"]
        isSupabaseEnabled = (supabaseURL != nil && supabaseKey != nil)
    }
    
    // MARK: - Device Registration
    
    /// Initialize the sync service and authenticate with Supabase
    func initialize() async throws {
        guard isSupabaseEnabled else {
            print("Supabase not configured, using local-only mode")
            return
        }
        
        try await supabaseService.initialize()
        
        // Get or create device identifier
        let deviceId = await getDeviceIdentifier()
        self.deviceIdentifier = deviceId
        
        // Try to authenticate existing device or register new one
        do {
            _ = try await supabaseService.authenticateDevice(deviceId: deviceId)
            print("Device authenticated with Supabase")
        } catch {
            // Device not found, will register when token is available
            print("Device not yet registered with Supabase")
        }
    }
    
    /// Register device token (called when APNs token is received)
    func registerDeviceToken(_ token: String) {
        Task {
            do {
                try await registerDeviceWithToken(token)
            } catch {
                print("Failed to register device token: \(error)")
            }
        }
    }
    
    private func registerDeviceWithToken(_ token: String) async throws {
        guard isSupabaseEnabled else { return }
        
        let deviceId = await getDeviceIdentifier()
        let deviceName = UIDevice.current.name
        let osVersion = UIDevice.current.systemVersion
        
        // Register or update device in Supabase
        _ = try await supabaseService.registerDevice(
            deviceId: deviceId,
            deviceName: deviceName,
            osVersion: osVersion
        )
        
        // Update device token
        try await supabaseService.updateDeviceToken(token)
        
        await MainActor.run {
            NotificationCenter.default.post(name: .deviceAuthenticated, object: nil)
        }
    }
    
    // MARK: - Policy Operations
    
    /// Fetch the current policy for this device
    func fetchCurrentPolicy() async throws -> AIGISPolicy {
        // Always try Supabase first if enabled
        if isSupabaseEnabled {
            do {
                let deviceId = await getDeviceIdentifier()
                
                // Ensure we're initialized
                if supabaseService.currentDevice == nil {
                    try? await initialize()
                }
                
                // Fetch from Supabase
                if let policy = try await supabaseService.fetchCurrentPolicy(for: deviceId) {
                    // Cache locally
                    await cachePolicyLocally(policy)
                    return policy
                }
            } catch SupabaseError.offline {
                print("Offline mode - using cached policy")
            } catch {
                print("Failed to fetch policy from Supabase: \(error)")
            }
        }
        
        // Fallback to local cache or default policy
        if let cached = await loadCachedPolicy() {
            return cached
        }
        
        // Return default policy
        return PolicyStore.childSafePolicy
    }
    
    /// Sync policy from server (force refresh)
    func syncPolicyFromServer() async throws -> AIGISPolicy {
        guard isSupabaseEnabled else {
            throw SupabaseError.notConfigured
        }
        
        let deviceId = await getDeviceIdentifier()
        
        guard let policy = try await supabaseService.fetchCurrentPolicy(for: deviceId) else {
            throw SupabaseError.notFound
        }
        
        await cachePolicyLocally(policy)
        return policy
    }
    
    /// Apply a policy update received via real-time
    func applyPolicyUpdate(_ policy: AIGISPolicy) async {
        await cachePolicyLocally(policy)
        
        // Notify PolicyStore to apply the new policy
        await MainActor.run {
            NotificationCenter.default.post(
                name: .policyUpdated,
                object: nil,
                userInfo: ["policy": policy]
            )
        }
    }
    
    // MARK: - Alert/Event Reporting
    
    /// Report a violation event to the backend
    func reportViolation(_ event: ViolationEvent) async throws {
        // Always log locally first
        await logEventLocally(event)
        
        // Report to Supabase if enabled
        if isSupabaseEnabled {
            do {
                try await supabaseService.reportAlert(event)
            } catch SupabaseError.offline {
                // Event is already queued by SupabaseService
                print("Violation queued for sync: \(event.id)")
            } catch {
                print("Failed to report violation: \(error)")
                // Don't throw - we don't want to interrupt UX for logging failures
            }
        }
    }
    
    /// Batch report multiple violations
    func reportViolations(_ events: [ViolationEvent]) async throws {
        guard isSupabaseEnabled else { return }
        
        do {
            try await supabaseService.reportAlerts(events)
        } catch {
            print("Failed to batch report violations: \(error)")
        }
    }
    
    /// Fetch violation history for this device
    func fetchViolationHistory(limit: Int = 100) async throws -> [ViolationEvent] {
        guard isSupabaseEnabled else {
            return []
        }
        
        let deviceId = await getDeviceIdentifier()
        let alerts = try await supabaseService.fetchAlertHistory(for: deviceId, limit: limit)
        
        return alerts.map { alert in
            ViolationEvent(
                id: alert.id.uuidString,
                deviceId: alert.deviceId,
                timestamp: alert.timestamp,
                type: ViolationType(rawValue: alert.type) ?? .blockedAppOpened,
                severity: ViolationSeverity(rawValue: alert.severity) ?? .medium,
                details: alert.details,
                appBundleId: alert.appBundleId,
                url: alert.url
            )
        }
    }
    
    // MARK: - Device Status Sync
    
    /// Sync device status to backend
    func syncDeviceStatus() async throws -> DeviceStatus {
        let status = DeviceStatus(
            isOnline: true,
            lastSeen: Date(),
            batteryLevel: UIDevice.current.batteryLevel,
            osVersion: UIDevice.current.systemVersion
        )
        
        if isSupabaseEnabled {
            do {
                try await supabaseService.syncDeviceStatus(status)
            } catch SupabaseError.offline {
                // Status queued for sync
            } catch {
                print("Failed to sync device status: \(error)")
            }
        }
        
        return status
    }
    
    /// Periodic status heartbeat
    func sendStatusHeartbeat() async {
        _ = try? await syncDeviceStatus()
    }
    
    // MARK: - Offline Queue Management
    
    /// Process any pending sync operations
    func processPendingSync() async {
        guard isSupabaseEnabled else { return }
        await supabaseService.processOfflineQueue()
    }
    
    /// Check if there are pending operations
    func hasPendingSyncOperations() -> Bool {
        supabaseService.pendingOperationsCount > 0
    }
    
    /// Get count of pending operations
    func pendingSyncCount() -> Int {
        supabaseService.pendingOperationsCount
    }
    
    // MARK: - Real-time Subscriptions
    
    /// Subscribe to real-time policy updates
    func subscribeToPolicyUpdates() async throws {
        guard isSupabaseEnabled else { return }
        
        // Already subscribed during registration
        // This method can be called to ensure subscription
    }
    
    /// Unsubscribe from real-time updates
    func unsubscribeFromUpdates() async {
        guard isSupabaseEnabled else { return }
        await supabaseService.unsubscribeFromUpdates()
    }
    
    // MARK: - Private Helpers
    
    private func getDeviceIdentifier() async -> String {
        if let cached = deviceIdentifier {
            return cached
        }
        
        // Use identifierForVendor as stable device ID
        let id = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
        deviceIdentifier = id
        return id
    }
    
    private func cachePolicyLocally(_ policy: AIGISPolicy) async {
        await MainActor.run {
            if let data = try? JSONEncoder().encode(policy) {
                UserDefaults.standard.set(data, forKey: "cached_aigis_policy")
            }
        }
    }
    
    private func loadCachedPolicy() async -> AIGISPolicy? {
        await MainActor.run {
            guard let data = UserDefaults.standard.data(forKey: "cached_aigis_policy") else {
                return nil
            }
            return try? JSONDecoder().decode(AIGISPolicy.self, from: data)
        }
    }
    
    private func logEventLocally(_ event: ViolationEvent) async {
        // Store in local log for debugging/crash recovery
        await MainActor.run {
            var localLog = UserDefaults.standard.array(forKey: "local_violation_log") as? [[String: Any]] ?? []
            
            let entry: [String: Any] = [
                "id": event.id,
                "timestamp": ISO8601DateFormatter().string(from: event.timestamp),
                "type": event.type.rawValue,
                "severity": event.severity.rawValue,
                "details": event.details ?? "",
                "appBundleId": event.appBundleId ?? "",
                "url": event.url ?? ""
            ]
            
            localLog.append(entry)
            
            // Keep only last 1000 entries
            if localLog.count > 1000 {
                localLog.removeFirst(localLog.count - 1000)
            }
            
            UserDefaults.standard.set(localLog, forKey: "local_violation_log")
        }
    }
    
    // MARK: - Sign Out
    
    func signOut() async {
        await unsubscribeFromUpdates()
        await supabaseService.signOut()
        deviceIdentifier = nil
    }
}

// MARK: - Supporting Types

struct DeviceRegistration: Codable {
    let deviceId: String
    let deviceToken: String
    let deviceName: String
    let platform: String
    let osVersion: String
}

struct DeviceStatus: Codable {
    let isOnline: Bool
    let lastSeen: Date
    let batteryLevel: Float
    let osVersion: String
}
