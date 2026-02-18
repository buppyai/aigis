//
//  PolicyModels.swift
//  AIGIS
//
//  Data models for policies and restrictions
//

import Foundation
import FamilyControls
import ManagedSettings

// MARK: - Policy

struct AIGISPolicy: Codable, Identifiable {
    let id: String
    let name: String
    let description: String?
    let createdAt: Date
    let updatedAt: Date
    
    // App restrictions
    let blockedApps: [String] // Bundle identifiers
    let allowedAppsOnly: Bool
    let allowedApps: [String]
    
    // Web restrictions
    let blockedDomains: [String]
    let allowedDomainsOnly: Bool
    let allowedDomains: [String]
    
    // Schedule
    let schedule: SchedulePolicy?
    
    // AI-specific restrictions
    let blockAIApps: Bool
    let requireSafeAIPortal: Bool
    
    // Enforcement
    let enforcementLevel: EnforcementLevel
}

enum EnforcementLevel: String, Codable {
    case permissive = "permissive"      // Log only
    case standard = "standard"          // Block with warning
    case strict = "strict"              // Block with shield overlay
}

// MARK: - Schedule Policy

struct SchedulePolicy: Codable {
    let enabled: Bool
    let timeWindows: [TimeWindow]
    let daysOfWeek: [Int] // 1 = Sunday, 7 = Saturday
    
    func isWithinSchedule() -> Bool {
        let now = Date()
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: now)
        
        guard daysOfWeek.contains(weekday) else { return false }
        
        let currentTime = calendar.dateComponents([.hour, .minute], from: now)
        let currentMinutes = currentTime.hour! * 60 + currentTime.minute!
        
        return timeWindows.contains { window in
            let startMinutes = window.startHour * 60 + window.startMinute
            let endMinutes = window.endHour * 60 + window.endMinute
            return currentMinutes >= startMinutes && currentMinutes <= endMinutes
        }
    }
}

struct TimeWindow: Codable {
    let startHour: Int
    let startMinute: Int
    let endHour: Int
    let endMinute: Int
    
    var displayString: String {
        String(format: "%02d:%02d - %02d:%02d", startHour, startMinute, endHour, endMinute)
    }
}

// MARK: - Device Profile

struct DeviceProfile: Codable, Identifiable {
    let id: String
    let deviceId: String
    let deviceName: String
    let userName: String?
    let policyId: String?
    let isActive: Bool
    let lastSync: Date?
    let createdAt: Date
}

// MARK: - AI App Definitions

struct AIAappDefinitions {
    static let knownAIApps: [String: String] = [
        "com.openai.chatgpt": "ChatGPT",
        "com.anthropic.claude": "Claude",
        "com.google.bard": "Gemini",
        "com.deepseek.chat": "DeepSeek",
        "com.microsoft.copilot": "Copilot",
        "com.perplexity.ai": "Perplexity",
        "com.character.ai": "Character.AI",
        "com.anthropic.claude.voice": "Claude Voice"
    ]
    
    static let aiWebDomains: [String] = [
        "chat.openai.com",
        "chatgpt.com",
        "claude.ai",
        "gemini.google.com",
        "deepseek.com",
        "copilot.microsoft.com",
        "perplexity.ai",
        "character.ai",
        "poe.com",
        "huggingface.co"
    ]
    
    static var aiAppBundleIDs: [String] {
        Array(knownAIApps.keys)
    }
}

// MARK: - Violation Event

struct ViolationEvent: Codable, Identifiable {
    let id: String
    let deviceId: String
    let timestamp: Date
    let type: ViolationType
    let severity: ViolationSeverity
    let details: String?
    let appBundleId: String?
    let url: String?
}

enum ViolationType: String, Codable {
    case blockedAppOpened = "blocked_app_opened"
    case blockedWebsiteVisited = "blocked_website_visited"
    case scheduleViolation = "schedule_violation"
    case jailbreakAttempt = "jailbreak_attempt"
    case explicitContent = "explicit_content"
    case selfHarm = "self_harm"
}

enum ViolationSeverity: String, Codable {
    case low = "low"
    case medium = "medium"
    case high = "high"
    case critical = "critical"
}
