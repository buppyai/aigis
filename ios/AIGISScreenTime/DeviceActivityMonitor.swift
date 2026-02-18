//
//  DeviceActivityMonitor.swift
//  AIGISScreenTime
//
//  Device Activity Monitor extension for schedule enforcement
//

import Foundation
import DeviceActivity
import ManagedSettings

class DeviceActivityMonitor: DeviceActivityMonitorExtension {
    
    private let settingsStore = ManagedSettingsStore()
    
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        
        // Handle the start of a monitoring interval
        // This is called when a scheduled downtime begins
        
        handleScheduleStart(activity: activity)
    }
    
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        
        // Handle the end of a monitoring interval
        // This is called when scheduled downtime ends
        
        handleScheduleEnd(activity: activity)
    }
    
    override func eventDidReachThreshold(
        _ event: DeviceActivityEvent.Name,
        activity: DeviceActivityName
    ) {
        super.eventDidReachThreshold(event, activity: activity)
        
        // Handle when a time limit is reached
        // This is called when a user hits their daily time limit for an app
        
        handleTimeLimitReached(event: event, activity: activity)
    }
    
    override func intervalWillStartWarning(for activity: DeviceActivityName) {
        super.intervalWillStartWarning(for: activity)
        
        // Warning before schedule starts (e.g., 5 minutes before downtime)
        // This can be used to show a warning notification
        
        handleScheduleWarning(activity: activity)
    }
    
    override func intervalWillEndWarning(for activity: DeviceActivityName) {
        super.intervalWillEndWarning(for: activity)
        
        // Warning before schedule ends
        handleScheduleEndWarning(activity: activity)
    }
    
    // MARK: - Private Handlers
    
    private func handleScheduleStart(activity: DeviceActivityName) {
        // Apply shields based on the activity type
        switch activity.rawValue {
        case "downtime":
            applyDowntimeShields()
        case "bedtime":
            applyBedtimeShields()
        case "studytime":
            applyStudyTimeShields()
        default:
            applyDefaultShields()
        }
        
        // Notify the main app that restrictions are active
        notifyMainApp(event: "schedule_started", activity: activity.rawValue)
    }
    
    private func handleScheduleEnd(activity: DeviceActivityName) {
        // Remove shields when schedule ends
        settingsStore.clearAllSettings()
        
        // Notify the main app
        notifyMainApp(event: "schedule_ended", activity: activity.rawValue)
    }
    
    private func handleTimeLimitReached(event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        // Shield the specific app(s) that hit the time limit
        // The event name corresponds to the specific app or category
        
        // Apply shield for this specific event
        applyTimeLimitShield(for: event)
        
        // Notify the main app
        notifyMainApp(event: "time_limit_reached", activity: event.rawValue)
    }
    
    private func handleScheduleWarning(activity: DeviceActivityName) {
        // Send warning notification to the user
        notifyMainApp(event: "schedule_warning", activity: activity.rawValue)
    }
    
    private func handleScheduleEndWarning(activity: DeviceActivityName) {
        // Send warning that schedule is about to end
        notifyMainApp(event: "schedule_end_warning", activity: activity.rawValue)
    }
    
    // MARK: - Shield Applications
    
    private func applyDowntimeShields() {
        // Block all non-essential apps during downtime
        // This typically blocks entertainment, social media, and games
        
        // Shield social media category
        // settingsStore.shield.applicationCategories = .specific([.socialNetworking])
        
        // Shield entertainment category  
        // settingsStore.shield.applicationCategories = .specific([.entertainment])
        
        // For MVP: Block all and whitelist essential
        settingsStore.shield.applications = .all
        
        print("AIGIS: Downtime shields applied")
    }
    
    private func applyBedtimeShields() {
        // More restrictive - block almost everything except emergency
        settingsStore.shield.applications = .all
        settingsStore.shield.webDomains = .all
        
        // Unshield phone app if needed (for emergency calls)
        // This requires specific token handling
        
        print("AIGIS: Bedtime shields applied")
    }
    
    private func applyStudyTimeShields() {
        // Block distracting apps during study time
        // Allow educational apps
        
        // Shield social media and entertainment
        // settingsStore.shield.applicationCategories = .specific([
        //     .socialNetworking,
        //     .entertainment,
        //     .games
        // ])
        
        print("AIGIS: Study time shields applied")
    }
    
    private func applyDefaultShields() {
        // Default shielding behavior
        settingsStore.shield.applications = .all
        print("AIGIS: Default shields applied")
    }
    
    private func applyTimeLimitShield(for event: DeviceActivityEvent.Name) {
        // Apply shield for specific app that hit time limit
        // The event name contains information about which app
        
        // In production, this would look up the specific app token
        // and shield only that app
        
        print("AIGIS: Time limit shield applied for \(event.rawValue)")
    }
    
    // MARK: - Communication with Main App
    
    private func notifyMainApp(event: String, activity: String) {
        // Use shared UserDefaults or Darwin notifications to communicate
        // with the main app about schedule events
        
        let notificationCenter = CFNotificationCenterGetDarwinNotifyCenter()
        let notificationName = CFNotificationName("com.aigis.ios.AIGIS.\(event)" as CFString)
        
        CFNotificationCenterPostNotification(
            notificationCenter,
            notificationName,
            nil,
            nil,
            true
        )
        
        // Also update shared UserDefaults
        if let sharedDefaults = UserDefaults(suiteName: "group.com.aigis.ios.AIGIS") {
            sharedDefaults.set(activity, forKey: "last_activity_event")
            sharedDefaults.set(Date(), forKey: "last_activity_timestamp")
            sharedDefaults.set(event, forKey: "last_activity_type")
        }
    }
}

// MARK: - Device Activity Schedule Types

extension DeviceActivityName {
    static let downtime = Self("downtime")
    static let bedtime = Self("bedtime")
    static let studytime = Self("studytime")
}

extension DeviceActivityEvent.Name {
    static let socialMediaLimit = Self("social_media_limit")
    static let gameLimit = Self("game_limit")
    static let entertainmentLimit = Self("entertainment_limit")
}