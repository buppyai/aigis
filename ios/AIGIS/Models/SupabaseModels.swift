//
//  SupabaseModels.swift
//  AIGIS
//
//  Supabase-specific data models for database tables
//

import Foundation

// MARK: - Database Table Models

/// Device registration record in Supabase
struct DeviceRecord: Codable, Identifiable {
    let id: UUID
    let deviceId: String
    let deviceToken: String
    let deviceName: String
    let platform: String
    let osVersion: String
    let userId: UUID?
    let isActive: Bool
    let lastSeen: Date
    let createdAt: Date
    let updatedAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id
        case deviceId = "device_id"
        case deviceToken = "device_token"
        case deviceName = "device_name"
        case platform
        case osVersion = "os_version"
        case userId = "user_id"
        case isActive = "is_active"
        case lastSeen = "last_seen"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
    
    init(deviceId: String, deviceToken: String, deviceName: String, platform: String = "iOS", osVersion: String, userId: UUID? = nil) {
        self.id = UUID()
        self.deviceId = deviceId
        self.deviceToken = deviceToken
        self.deviceName = deviceName
        self.platform = platform
        self.osVersion = osVersion
        self.userId = userId
        self.isActive = true
        self.lastSeen = Date()
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}

/// Policy assignment linking devices to policies
struct DevicePolicyAssignment: Codable, Identifiable {
    let id: UUID
    let deviceId: String
    let policyId: UUID
    let assignedBy: UUID?
    let assignedAt: Date
    let isActive: Bool
    let expiresAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case id
        case deviceId = "device_id"
        case policyId = "policy_id"
        case assignedBy = "assigned_by"
        case assignedAt = "assigned_at"
        case isActive = "is_active"
        case expiresAt = "expires_at"
    }
}

/// Policy record stored in Supabase
struct PolicyRecord: Codable, Identifiable {
    let id: UUID
    let name: String
    let description: String?
    let createdBy: UUID?
    let organizationId: UUID?
    let isTemplate: Bool
    let isActive: Bool
    let createdAt: Date
    let updatedAt: Date
    
    // Policy configuration as JSONB
    let configuration: PolicyConfiguration
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case createdBy = "created_by"
        case organizationId = "organization_id"
        case isTemplate = "is_template"
        case isActive = "is_active"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case configuration
    }
}

/// Policy configuration stored as JSONB
struct PolicyConfiguration: Codable {
    let blockedApps: [String]
    let allowedAppsOnly: Bool
    let allowedApps: [String]
    let blockedDomains: [String]
    let allowedDomainsOnly: Bool
    let allowedDomains: [String]
    let schedule: ScheduleConfiguration?
    let blockAIApps: Bool
    let requireSafeAIPortal: Bool
    let enforcementLevel: String
    
    enum CodingKeys: String, CodingKey {
        case blockedApps = "blocked_apps"
        case allowedAppsOnly = "allowed_apps_only"
        case allowedApps = "allowed_apps"
        case blockedDomains = "blocked_domains"
        case allowedDomainsOnly = "allowed_domains_only"
        case allowedDomains = "allowed_domains"
        case schedule
        case blockAIApps = "block_ai_apps"
        case requireSafeAIPortal = "require_safe_ai_portal"
        case enforcementLevel = "enforcement_level"
    }
    
    init(from policy: AIGISPolicy) {
        self.blockedApps = policy.blockedApps
        self.allowedAppsOnly = policy.allowedAppsOnly
        self.allowedApps = policy.allowedApps
        self.blockedDomains = policy.blockedDomains
        self.allowedDomainsOnly = policy.allowedDomainsOnly
        self.allowedDomains = policy.allowedDomains
        self.schedule = policy.schedule.map { ScheduleConfiguration(from: $0) }
        self.blockAIApps = policy.blockAIApps
        self.requireSafeAIPortal = policy.requireSafeAIPortal
        self.enforcementLevel = policy.enforcementLevel.rawValue
    }
    
    func toAIGISPolicy(id: UUID, name: String, description: String?, createdAt: Date, updatedAt: Date) -> AIGISPolicy {
        AIGISPolicy(
            id: id.uuidString,
            name: name,
            description: description,
            createdAt: createdAt,
            updatedAt: updatedAt,
            blockedApps: blockedApps,
            allowedAppsOnly: allowedAppsOnly,
            allowedApps: allowedApps,
            blockedDomains: blockedDomains,
            allowedDomainsOnly: allowedDomainsOnly,
            allowedDomains: allowedDomains,
            schedule: schedule?.toSchedulePolicy(),
            blockAIApps: blockAIApps,
            requireSafeAIPortal: requireSafeAIPortal,
            enforcementLevel: EnforcementLevel(rawValue: enforcementLevel) ?? .standard
        )
    }
}

/// Schedule configuration for JSONB storage
struct ScheduleConfiguration: Codable {
    let enabled: Bool
    let timeWindows: [TimeWindowConfiguration]
    let daysOfWeek: [Int]
    
    enum CodingKeys: String, CodingKey {
        case enabled
        case timeWindows = "time_windows"
        case daysOfWeek = "days_of_week"
    }
    
    init(from schedule: SchedulePolicy) {
        self.enabled = schedule.enabled
        self.timeWindows = schedule.timeWindows.map { TimeWindowConfiguration(from: $0) }
        self.daysOfWeek = schedule.daysOfWeek
    }
    
    func toSchedulePolicy() -> SchedulePolicy {
        SchedulePolicy(
            enabled: enabled,
            timeWindows: timeWindows.map { $0.toTimeWindow() },
            daysOfWeek: daysOfWeek
        )
    }
}

/// Time window configuration for JSONB
struct TimeWindowConfiguration: Codable {
    let startHour: Int
    let startMinute: Int
    let endHour: Int
    let endMinute: Int
    
    enum CodingKeys: String, CodingKey {
        case startHour = "start_hour"
        case startMinute = "start_minute"
        case endHour = "end_hour"
        case endMinute = "end_minute"
    }
    
    init(from window: TimeWindow) {
        self.startHour = window.startHour
        self.startMinute = window.startMinute
        self.endHour = window.endHour
        self.endMinute = window.endMinute
    }
    
    func toTimeWindow() -> TimeWindow {
        TimeWindow(
            startHour: startHour,
            startMinute: startMinute,
            endHour: endHour,
            endMinute: endMinute
        )
    }
}

/// Alert/event log entry
struct AlertRecord: Codable, Identifiable {
    let id: UUID
    let deviceId: String
    let deviceRecordId: UUID?
    let policyId: UUID?
    let timestamp: Date
    let type: String
    let severity: String
    let details: String?
    let appBundleId: String?
    let url: String?
    let metadata: AlertMetadata?
    let createdAt: Date
    let syncedAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case id
        case deviceId = "device_id"
        case deviceRecordId = "device_record_id"
        case policyId = "policy_id"
        case timestamp
        case type
        case severity
        case details
        case appBundleId = "app_bundle_id"
        case url
        case metadata
        case createdAt = "created_at"
        case syncedAt = "synced_at"
    }
    
    init(from event: ViolationEvent, deviceRecordId: UUID? = nil, policyId: UUID? = nil) {
        self.id = UUID()
        self.deviceId = event.deviceId
        self.deviceRecordId = deviceRecordId
        self.policyId = policyId
        self.timestamp = event.timestamp
        self.type = event.type.rawValue
        self.severity = event.severity.rawValue
        self.details = event.details
        self.appBundleId = event.appBundleId
        self.url = event.url
        self.metadata = nil
        self.createdAt = Date()
        self.syncedAt = nil
    }
}

/// Additional alert metadata
struct AlertMetadata: Codable {
    let screenshotPath: String?
    let userAction: String?
    let resolvedAt: Date?
    let resolvedBy: UUID?
    let notes: String?
    
    enum CodingKeys: String, CodingKey {
        case screenshotPath = "screenshot_path"
        case userAction = "user_action"
        case resolvedAt = "resolved_at"
        case resolvedBy = "resolved_by"
        case notes
    }
}

/// Device status history for analytics
struct DeviceStatusRecord: Codable, Identifiable {
    let id: UUID
    let deviceId: String
    let deviceRecordId: UUID?
    let timestamp: Date
    let isOnline: Bool
    let batteryLevel: Float?
    let osVersion: String?
    let freeStorage: Int64?
    let networkType: String?
    let createdAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id
        case deviceId = "device_id"
        case deviceRecordId = "device_record_id"
        case timestamp
        case isOnline = "is_online"
        case batteryLevel = "battery_level"
        case osVersion = "os_version"
        case freeStorage = "free_storage"
        case networkType = "network_type"
        case createdAt = "created_at"
    }
    
    init(deviceId: String, deviceRecordId: UUID? = nil, status: DeviceStatus) {
        self.id = UUID()
        self.deviceId = deviceId
        self.deviceRecordId = deviceRecordId
        self.timestamp = status.lastSeen
        self.isOnline = status.isOnline
        self.batteryLevel = status.batteryLevel
        self.osVersion = status.osVersion
        self.freeStorage = nil
        self.networkType = nil
        self.createdAt = Date()
    }
}

// MARK: - Offline Queue Models

/// Operation types for offline queue
enum OfflineOperationType: String, Codable {
    case registerDevice
    case updatePolicy
    case reportAlert
    case updateStatus
    case syncDevice
}

/// Pending operation for offline sync queue
struct PendingOperation: Codable, Identifiable {
    let id: UUID
    let type: OfflineOperationType
    let payload: Data
    let createdAt: Date
    let retryCount: Int
    let lastError: String?
    let priority: Int
    
    enum CodingKeys: String, CodingKey {
        case id
        case type
        case payload
        case createdAt = "created_at"
        case retryCount = "retry_count"
        case lastError = "last_error"
        case priority
    }
    
    init<T: Codable>(type: OfflineOperationType, payload: T, priority: Int = 0) throws {
        self.id = UUID()
        self.type = type
        self.payload = try JSONEncoder().encode(payload)
        self.createdAt = Date()
        self.retryCount = 0
        self.lastError = nil
        self.priority = priority
    }
    
    func decodedPayload<T: Codable>(_ type: T.Type) throws -> T {
        try JSONDecoder().decode(T.self, from: payload)
    }
}

// MARK: - Real-time Update Models

/// Real-time policy update payload
struct PolicyUpdatePayload: Codable {
    let policyId: UUID
    let deviceId: String
    let action: PolicyUpdateAction
    let timestamp: Date
    let policy: PolicyRecord?
    
    enum CodingKeys: String, CodingKey {
        case policyId = "policy_id"
        case deviceId = "device_id"
        case action
        case timestamp
        case policy
    }
}

enum PolicyUpdateAction: String, Codable {
    case assigned
    case updated
    case revoked
    case expired
}

/// Device authentication response
struct DeviceAuthResponse: Codable {
    let device: DeviceRecord
    let accessToken: String
    let refreshToken: String
    let expiresAt: Date
    let policy: PolicyRecord?
    
    enum CodingKeys: String, CodingKey {
        case device
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresAt = "expires_at"
        case policy
    }
}

/// Sync result for batch operations
struct SyncResult {
    let success: Bool
    let operationsCompleted: Int
    let operationsFailed: Int
    let errors: [SupabaseError]
    let timestamp: Date
}

// MARK: - Error Types

enum SupabaseError: Error, LocalizedError {
    case notConfigured
    case authenticationFailed
    case networkError(Error)
    case decodingError(Error)
    case serverError(String)
    case notFound
    case unauthorized
    case rateLimited
    case conflict(String)
    case offline
    case maxRetriesExceeded
    
    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Supabase is not configured. Please check your configuration."
        case .authenticationFailed:
            return "Failed to authenticate with Supabase."
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        case .serverError(let message):
            return "Server error: \(message)"
        case .notFound:
            return "The requested resource was not found."
        case .unauthorized:
            return "Unauthorized access. Please check your credentials."
        case .rateLimited:
            return "Rate limit exceeded. Please try again later."
        case .conflict(let message):
            return "Conflict: \(message)"
        case .offline:
            return "Device is offline. Operation queued for later sync."
        case .maxRetriesExceeded:
            return "Maximum retry attempts exceeded."
        }
    }
}

enum SyncStatus {
    case idle
    case syncing
    case offline
    case error(SupabaseError)
}

// MARK: - Extensions

extension AIGISPolicy {
    func toPolicyRecord() -> PolicyRecord {
        PolicyRecord(
            id: UUID(uuidString: id) ?? UUID(),
            name: name,
            description: description,
            createdBy: nil,
            organizationId: nil,
            isTemplate: false,
            isActive: true,
            createdAt: createdAt,
            updatedAt: updatedAt,
            configuration: PolicyConfiguration(from: self)
        )
    }
}
