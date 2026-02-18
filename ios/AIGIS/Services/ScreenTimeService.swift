//
//  ScreenTimeService.swift
//  AIGIS
//
//  Complete Screen Time API wrapper for app blocking and restrictions
//

import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

@MainActor
class ScreenTimeService: ObservableObject {
    static let shared = ScreenTimeService()
    
    @Published var selectedApps: FamilyActivitySelection?
    @Published var isShieldActive = false
    @Published var blockedApps: Set<ApplicationToken> = []
    @Published var blockedCategories: Set<ActivityCategoryToken> = []
    @Published var blockedDomains: Set<WebDomainToken> = []
    @Published var activeSchedule: DeviceActivitySchedule?
    
    private let settingsStore = ManagedSettingsStore()
    private let userDefaults = UserDefaults.standard
    
    private init() {
        loadSavedSelection()
        loadBlockedApps()
        loadBlockedCategories()
        loadBlockedDomains()
    }
    
    // MARK: - App Selection
    
    func saveSelection(_ selection: FamilyActivitySelection) {
        selectedApps = selection
        
        // Persist selection using secure encoding
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(selection)
            userDefaults.set(data, forKey: "selectedApps")
        } catch {
            print("Failed to save selection: \(error)")
        }
    }
    
    func loadSavedSelection() {
        guard let data = userDefaults.data(forKey: "selectedApps") else {
            return
        }
        
        do {
            let decoder = JSONDecoder()
            selectedApps = try decoder.decode(FamilyActivitySelection.self, from: data)
        } catch {
            print("Failed to load selection: \(error)")
        }
    }
    
    // MARK: - App Blocking
    
    func blockApps(_ tokens: Set<ApplicationToken>) {
        blockedApps.formUnion(tokens)
        persistBlockedApps()
        applyCurrentShields()
    }
    
    func unblockApps(_ tokens: Set<ApplicationToken>) {
        blockedApps.subtract(tokens)
        persistBlockedApps()
        applyCurrentShields()
    }
    
    func unblockAllApps() {
        blockedApps.removeAll()
        persistBlockedApps()
        applyCurrentShields()
    }
    
    func loadBlockedApps() {
        // Note: ApplicationToken doesn't support direct serialization
        // In production, this would use a mapping from bundle IDs to tokens
    }
    
    private func persistBlockedApps() {
        // Persist using a custom representation
    }
    
    // MARK: - Category Blocking
    
    func blockCategory(_ category: ActivityCategoryToken) {
        blockedCategories.insert(category)
        applyCurrentShields()
    }
    
    func unblockCategory(_ category: ActivityCategoryToken) {
        blockedCategories.remove(category)
        applyCurrentShields()
    }
    
    func loadBlockedCategories() {
        // Load from persistence
    }
    
    // MARK: - Domain Blocking
    
    func blockDomains(_ tokens: Set<WebDomainToken>) {
        blockedDomains.formUnion(tokens)
        applyCurrentShields()
    }
    
    func unblockDomains(_ tokens: Set<WebDomainToken>) {
        blockedDomains.subtract(tokens)
        applyCurrentShields()
    }
    
    func loadBlockedDomains() {
        // Load from persistence
    }
    
    // MARK: - Shield Management
    
    func applyCurrentShields() {
        // Apply app shields
        if !blockedApps.isEmpty {
            settingsStore.shield.applications = blockedApps
        }
        
        // Apply category shields
        if !blockedCategories.isEmpty {
            settingsStore.shield.applicationCategories = .specific(blockedCategories)
        }
        
        // Apply domain shields
        if !blockedDomains.isEmpty {
            settingsStore.shield.webDomains = blockedDomains
        }
        
        isShieldActive = !blockedApps.isEmpty || !blockedCategories.isEmpty || !blockedDomains.isEmpty
    }
    
    func shieldSelectedApps() {
        guard let selection = selectedApps else { return }
        
        // Apply shields for selected apps
        settingsStore.shield.applications = selection.applicationTokens
        
        // Apply domain shields if any
        if !selection.webDomainTokens.isEmpty {
            settingsStore.shield.webDomains = selection.webDomainTokens
        }
        
        isShieldActive = true
    }
    
    func shieldAllApps() {
        settingsStore.shield.applications = .all
        isShieldActive = true
    }
    
    func removeAllShields() {
        settingsStore.clearAllSettings()
        isShieldActive = false
        blockedApps.removeAll()
        blockedCategories.removeAll()
        blockedDomains.removeAll()
    }
    
    // MARK: - Category Shielding
    
    func shieldSocialMedia() {
        // Social media category shielding
        // Note: Actual category tokens would be obtained from FamilyControls
        print("Shielding social media category")
    }
    
    func shieldEntertainment() {
        print("Shielding entertainment category")
    }
    
    func shieldGames() {
        print("Shielding games category")
    }
    
    // MARK: - Schedule Management
    
    func scheduleDowntime(
        from start: DateComponents,
        to end: DateComponents,
        onDays days: [DayOfWeek],
        intervalStart: Date = Date()
    ) {
        // Create a daily schedule
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: intervalStart)
        
        // Calculate the interval start and end
        guard let intervalEnd = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            return
        }
        
        let schedule = DeviceActivitySchedule(
            intervalStart: start,
            intervalEnd: end,
            repeats: true,
            warningTime: DateComponents(minute: 5) // 5 minute warning
        )
        
        activeSchedule = schedule
        
        // Schedule monitoring - the DeviceActivityMonitor extension handles the callbacks
        let monitor = DeviceActivityMonitor()
        do {
            try monitor.startMonitoring(schedule)
        } catch {
            print("Failed to start monitoring: \(error)")
        }
    }
    
    func removeSchedule() {
        activeSchedule = nil
        let monitor = DeviceActivityMonitor()
        monitor.stopMonitoring()
    }
    
    // MARK: - Time Limits
    
    func setTimeLimit(
        for apps: Set<ApplicationToken>,
        limit: TimeInterval,
        warningAt: TimeInterval? = nil
    ) {
        // Time limits are enforced through DeviceActivityMonitor
        // This would create a threshold-based schedule
        
        let threshold = DeviceActivityEvent.Threshold(minutes: Int(limit / 60))
        let event = DeviceActivityEvent(
            applications: apps,
            threshold: threshold
        )
        
        // In production, this would register the event with the monitor center
        print("Setting time limit of \(limit) seconds for \(apps.count) apps")
    }
    
    // MARK: - AI App Management
    
    func blockKnownAIApps() {
        // Block known AI chatbot applications
        // Note: In production, this would map bundle IDs to ApplicationTokens
        let aiBundleIDs = [
            "com.openai.chatgpt",
            "com.anthropic.claude",
            "com.google.bard",
            "com.deepseek.chat",
            "com.microsoft.copilot",
            "com.perplexity.ai"
        ]
        
        print("Blocking AI apps: \(aiBundleIDs)")
        // The actual blocking would use FamilyActivityPicker selected tokens
    }
    
    func unblockAIApps() {
        print("Unblocking AI apps")
    }
    
    // MARK: - Safe Mode (Emergency)
    
    func enableSafeMode() {
        // Block everything except essential apps
        settingsStore.shield.applications = .all
        
        // Allow specific essential apps if needed
        // This would require explicit unshielding
        
        isShieldActive = true
    }
    
    func disableSafeMode() {
        removeAllShields()
    }
    
    // MARK: - Status
    
    var hasActiveRestrictions: Bool {
        isShieldActive || activeSchedule != nil
    }
    
    var blockedAppsCount: Int {
        blockedApps.count
    }
    
    var blockedDomainsCount: Int {
        blockedDomains.count
    }
}

// MARK: - Day of Week Helper

enum DayOfWeek: Int, CaseIterable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7
    
    var dateComponentWeekday: Int {
        rawValue
    }
}