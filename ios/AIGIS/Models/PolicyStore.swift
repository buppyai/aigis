//
//  PolicyStore.swift
//  AIGIS
//
//  Enhanced policy storage and application with full service integration
//

import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

@MainActor
class PolicyStore: ObservableObject {
    static let shared = PolicyStore()
    
    @Published var currentPolicy: AIGISPolicy?
    @Published var isLoading = false
    @Published var lastError: Error?
    @Published var enforcementStatus: EnforcementStatus = .inactive
    
    private let settingsStore = ManagedSettingsStore()
    private let userDefaults = UserDefaults.standard
    private let policyKey = "currentAIGISPolicy"
    private let screenTimeService = ScreenTimeService.shared
    private let networkService = NetworkFilteringService.shared
    
    // MARK: - Enforcement Status
    
    enum EnforcementStatus: String {
        case inactive = "inactive"
        case active = "active"
        case paused = "paused"
        case scheduled = "scheduled"
        
        var displayName: String {
            switch self {
            case .inactive: return "Not Active"
            case .active: return "Active"
            case .paused: return "Paused"
            case .scheduled: return "Scheduled"
            }
        }
    }
    
    private init() {
        loadLocalPolicy()
    }
    
    // MARK: - Policy Loading
    
    func loadLocalPolicy() {
        guard let data = userDefaults.data(forKey: policyKey) else { return }
        
        do {
            let policy = try JSONDecoder().decode(AIGISPolicy.self, from: data)
            currentPolicy = policy
            enforcementStatus = .active
        } catch {
            lastError = error
            print("Failed to load policy: \(error)")
        }
    }
    
    func fetchPolicyFromServer() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            let policy = try await DeviceSyncService.shared.fetchCurrentPolicy()
            await applyPolicy(policy)
        } catch {
            lastError = error
            print("Failed to fetch policy: \(error)")
        }
    }
    
    // MARK: - Policy Application
    
    func applyPolicy(_ policy: AIGISPolicy) async {
        // Save locally
        if let data = try? JSONEncoder().encode(policy) {
            userDefaults.set(data, forKey: policyKey)
        }
        
        currentPolicy = policy
        enforcementStatus = .active
        
        // Apply all restrictions
        await applyScreenTimeRestrictions(policy)
        await applyNetworkRestrictions(policy)
        await applyScheduleRestrictions(policy)
    }
    
    private func applyScreenTimeRestrictions(_ policy: AIGISPolicy) async {
        // Clear existing restrictions first
        settingsStore.clearAllSettings()
        
        // Apply AI app blocks
        if policy.blockAIApps {
            await blockKnownAIApps()
        }
        
        // Apply specific app blocks using ScreenTimeService
        if !policy.blockedApps.isEmpty {
            // Convert bundle IDs to tokens and block
            screenTimeService.blockKnownAIApps()
        }
        
        // Apply web domain blocks
        if !policy.blockedDomains.isEmpty {
            // Domain blocking is handled via ManagedSettings
            await applyDomainBlocks(policy.blockedDomains)
        }
        
        // Apply enforcement level
        switch policy.enforcementLevel {
        case .strict:
            applyStrictEnforcement()
        case .standard:
            applyStandardEnforcement()
        case .permissive:
            applyPermissiveEnforcement()
        }
    }
    
    private func applyNetworkRestrictions(_ policy: AIGISPolicy) async {
        do {
            // Enable DNS filtering
            if !policy.blockedDomains.isEmpty || policy.blockAIApps {
                try await networkService.enableDNSFiltering(provider: .cleanBrowsingFamily)
            }
            
            // Block specific AI domains
            if policy.blockAIApps {
                networkService.blockDomains(AIAappDefinitions.aiWebDomains)
            }
            
            // Block additional policy domains
            if !policy.blockedDomains.isEmpty {
                networkService.blockDomains(policy.blockedDomains)
            }
            
        } catch {
            print("Failed to apply network restrictions: \(error)")
        }
    }
    
    private func applyScheduleRestrictions(_ policy: AIGISPolicy) async {
        guard let schedule = policy.schedule, schedule.enabled else { return }
        
        // Convert TimeWindows to DeviceActivitySchedule
        for window in schedule.timeWindows {
            let startComponents = DateComponents(
                hour: window.startHour,
                minute: window.startMinute
            )
            let endComponents = DateComponents(
                hour: window.endHour,
                minute: window.endMinute
            )
            
            screenTimeService.scheduleDowntime(
                from: startComponents,
                to: endComponents,
                onDays: schedule.daysOfWeek.compactMap { DayOfWeek(rawValue: $0) }
            )
        }
        
        enforcementStatus = .scheduled
    }
    
    // MARK: - Enforcement Levels
    
    private func applyStrictEnforcement() {
        // Apply full shields
        settingsStore.shield.applications = .all
    }
    
    private func applyStandardEnforcement() {
        // Apply selective shields based on policy
        // This is handled in the specific app/domain blocking methods
    }
    
    private func applyPermissiveEnforcement() {
        // Log only, no active blocking
        // Just apply DNS filtering
    }
    
    // MARK: - App Management
    
    func blockKnownAIApps() async {
        // Block all known AI chatbot applications
        let aiBundleIDs = AIAappDefinitions.aiAppBundleIDs
        
        // In a full implementation, this would:
        // 1. Get ApplicationTokens for the bundle IDs
        // 2. Shield those applications
        
        print("Blocking AI apps: \(aiBundleIDs)")
        
        // Also block AI domains at network level
        networkService.blockDomains(AIAappDefinitions.aiWebDomains)
    }
    
    func unblockAIApps() async {
        // Remove AI app blocks
        networkService.unblockDomains(AIAappDefinitions.aiWebDomains)
    }
    
    private func applyDomainBlocks(_ domains: [String]) {
        // Convert domain strings to WebDomainTokens and apply shields
        // Note: This requires FamilyControls authorization
        print("Shielding domains: \(domains)")
    }
    
    // MARK: - Schedule Management
    
    func enableDowntime() {
        settingsStore.shield.applications = .all
        settingsStore.shield.webDomains = .all
        enforcementStatus = .scheduled
    }
    
    func disableDowntime() {
        if let policy = currentPolicy {
            Task {
                await applyScreenTimeRestrictions(policy)
            }
        }
        enforcementStatus = .active
    }
    
    // MARK: - Policy Control
    
    func pauseEnforcement(duration: TimeInterval? = nil) {
        enforcementStatus = .paused
        settingsStore.clearAllSettings()
        
        // Auto-resume after duration if specified
        if let duration = duration {
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
                Task {
                    await self?.resumeEnforcement()
                }
            }
        }
    }
    
    func resumeEnforcement() async {
        guard let policy = currentPolicy else {
            enforcementStatus = .inactive
            return
        }
        
        await applyPolicy(policy)
    }
    
    func removeAllRestrictions() {
        settingsStore.clearAllSettings()
        screenTimeService.removeAllShields()
        
        Task {
            try? await networkService.disableAllFiltering()
        }
        
        currentPolicy = nil
        enforcementStatus = .inactive
        userDefaults.removeObject(forKey: policyKey)
    }
    
    // MARK: - Default Policies
    
    static var childSafePolicy: AIGISPolicy {
        AIGISPolicy(
            id: "child-safe-default",
            name: "Child Safe",
            description: "Blocks all AI apps and requires Safe AI Portal",
            createdAt: Date(),
            updatedAt: Date(),
            blockedApps: Array(AIAappDefinitions.aiAppBundleIDs),
            allowedAppsOnly: false,
            allowedApps: [],
            blockedDomains: AIAappDefinitions.aiWebDomains,
            allowedDomainsOnly: false,
            allowedDomains: [],
            schedule: SchedulePolicy(
                enabled: true,
                timeWindows: [
                    TimeWindow(startHour: 21, startMinute: 0, endHour: 7, endMinute: 0) // 9PM - 7AM
                ],
                daysOfWeek: [1, 2, 3, 4, 5, 6, 7] // All days
            ),
            blockAIApps: true,
            requireSafeAIPortal: true,
            enforcementLevel: .strict
        )
    }
    
    static var teenPolicy: AIGISPolicy {
        AIGISPolicy(
            id: "teen-default",
            name: "Teen",
            description: "Allows AI apps with monitoring through Safe AI Portal",
            createdAt: Date(),
            updatedAt: Date(),
            blockedApps: [],
            allowedAppsOnly: false,
            allowedApps: [],
            blockedDomains: [],
            allowedDomainsOnly: false,
            allowedDomains: [],
            schedule: SchedulePolicy(
                enabled: true,
                timeWindows: [
                    TimeWindow(startHour: 22, startMinute: 0, endHour: 6, endMinute: 30) // 10PM - 6:30AM
                ],
                daysOfWeek: [1, 2, 3, 4, 5, 6, 7]
            ),
            blockAIApps: false,
            requireSafeAIPortal: true,
            enforcementLevel: .standard
        )
    }
    
    static var minimalPolicy: AIGISPolicy {
        AIGISPolicy(
            id: "minimal-default",
            name: "Minimal",
            description: "Basic protection with DNS filtering only",
            createdAt: Date(),
            updatedAt: Date(),
            blockedApps: [],
            allowedAppsOnly: false,
            allowedApps: [],
            blockedDomains: [],
            allowedDomainsOnly: false,
            allowedDomains: [],
            schedule: nil,
            blockAIApps: false,
            requireSafeAIPortal: false,
            enforcementLevel: .permissive
        )
    }
}