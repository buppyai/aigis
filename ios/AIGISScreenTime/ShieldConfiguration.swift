//
//  ShieldConfiguration.swift
//  AIGISScreenTime
//
//  Custom branded blocking overlay configuration
//

import Foundation
import ManagedSettings
import ManagedSettingsUI
import UIKit

class ShieldConfigurationDataSource: ShieldConfigurationDataSource {
    
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        // Return configuration for app blocking overlay
        return createAppShieldConfiguration(for: application)
    }
    
    override func configuration(
        shielding application: Application,
        in category: ActivityCategory
    ) -> ShieldConfiguration {
        // Return configuration for category blocking overlay
        return createCategoryShieldConfiguration(for: application, category: category)
    }
    
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        // Return configuration for web domain blocking overlay
        return createWebDomainShieldConfiguration(for: webDomain)
    }
    
    // MARK: - Configuration Builders
    
    private func createAppShieldConfiguration(for application: Application) -> ShieldConfiguration {
        let appName = application.localizedDisplayName ?? "This app"
        
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterial,
            backgroundColor: UIColor(red: 0.18, green: 0.20, blue: 0.35, alpha: 1.0), // AIGIS dark blue
            icon: UIImage(named: "ShieldIcon"),
            title: ShieldConfiguration.Text(
                "App Blocked",
                font: .systemFont(ofSize: 28, weight: .bold),
                color: .white
            ),
            subtitle: ShieldConfiguration.Text(
                "\(appName) is currently blocked by AIGIS protection settings.",
                font: .systemFont(ofSize: 16, weight: .regular),
                color: .lightGray
            ),
            primaryButtonLabel: ShieldConfiguration.Text(
                "Request Access",
                font: .systemFont(ofSize: 17, weight: .semibold),
                color: .white
            ),
            primaryButtonBackgroundColor: UIColor(red: 0.35, green: 0.40, blue: 0.95, alpha: 1.0), // AIGIS indigo
            secondaryButtonLabel: ShieldConfiguration.Text(
                "Dismiss",
                font: .systemFont(ofSize: 17, weight: .regular),
                color: .lightGray
            )
        )
    }
    
    private func createCategoryShieldConfiguration(
        for application: Application,
        category: ActivityCategory
    ) -> ShieldConfiguration {
        let categoryName = category.localizedDisplayName ?? "This category"
        let appName = application.localizedDisplayName ?? "This app"
        
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterialDark,
            backgroundColor: UIColor(red: 0.12, green: 0.14, blue: 0.25, alpha: 1.0),
            icon: UIImage(named: "CategoryShieldIcon"),
            title: ShieldConfiguration.Text(
                "Category Blocked",
                font: .systemFont(ofSize: 28, weight: .bold),
                color: .white
            ),
            subtitle: ShieldConfiguration.Text(
                "\(appName) is in the \(categoryName) category, which is currently restricted.",
                font: .systemFont(ofSize: 16, weight: .regular),
                color: .lightGray
            ),
            primaryButtonLabel: ShieldConfiguration.Text(
                "Request Access",
                font: .systemFont(ofSize: 17, weight: .semibold),
                color: .white
            ),
            primaryButtonBackgroundColor: UIColor(red: 0.35, green: 0.40, blue: 0.95, alpha: 1.0),
            secondaryButtonLabel: ShieldConfiguration.Text(
                "Dismiss",
                font: .systemFont(ofSize: 17, weight: .regular),
                color: .lightGray
            )
        )
    }
    
    private func createWebDomainShieldConfiguration(for webDomain: WebDomain) -> ShieldConfiguration {
        let domainName = webDomain.domain ?? "This website"
        
        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(red: 0.10, green: 0.12, blue: 0.20, alpha: 1.0),
            icon: UIImage(named: "WebShieldIcon"),
            title: ShieldConfiguration.Text(
                "Website Blocked",
                font: .systemFont(ofSize: 28, weight: .bold),
                color: .white
            ),
            subtitle: ShieldConfiguration.Text(
                "\(domainName) is blocked by AIGIS web filtering.",
                font: .systemFont(ofSize: 16, weight: .regular),
                color: .lightGray
            ),
            primaryButtonLabel: ShieldConfiguration.Text(
                "Request Access",
                font: .systemFont(ofSize: 17, weight: .semibold),
                color: .white
            ),
            primaryButtonBackgroundColor: UIColor(red: 0.35, green: 0.40, blue: 0.95, alpha: 1.0),
            secondaryButtonLabel: ShieldConfiguration.Text(
                "Go Back",
                font: .systemFont(ofSize: 17, weight: .regular),
                color: .lightGray
            )
        )
    }
    
    // MARK: - Downtime Configuration
    
    func downtimeConfiguration() -> DowntimeShieldConfiguration {
        return DowntimeShieldConfiguration(
            backgroundBlurStyle: .systemMaterialDark,
            backgroundColor: UIColor(red: 0.08, green: 0.10, blue: 0.18, alpha: 1.0),
            icon: UIImage(named: "ClockShieldIcon"),
            title: ShieldConfiguration.Text(
                "Time's Up",
                font: .systemFont(ofSize: 32, weight: .bold),
                color: .white
            ),
            message: ShieldConfiguration.Text(
                "You've reached your daily time limit for this app.",
                font: .systemFont(ofSize: 16, weight: .regular),
                color: .lightGray
            ),
            primaryButtonLabel: ShieldConfiguration.Text(
                "Ask for More Time",
                font: .systemFont(ofSize: 17, weight: .semibold),
                color: .white
            ),
            primaryButtonBackgroundColor: UIColor(red: 0.35, green: 0.40, blue: 0.95, alpha: 1.0)
        )
    }
}

// MARK: - Shield Action Delegate

class ShieldActionDelegate: ShieldActionDelegate {
    
    override func handle(action: ShieldAction, for application: Application) {
        switch action {
        case .primaryButtonPressed:
            handlePrimaryButton(for: application)
        case .secondaryButtonPressed:
            handleSecondaryButton(for: application)
        @unknown default:
            break
        }
    }
    
    override func handle(action: ShieldAction, for webDomain: WebDomain) {
        switch action {
        case .primaryButtonPressed:
            handleWebDomainPrimaryButton(for: webDomain)
        case .secondaryButtonPressed:
            handleWebDomainSecondaryButton(for: webDomain)
        @unknown default:
            break
        }
    }
    
    // MARK: - Action Handlers
    
    private func handlePrimaryButton(for application: Application) {
        // Handle "Request Access" button press
        // This could trigger a notification to the admin/parent
        
        print("AIGIS: Access requested for \(application.localizedDisplayName ?? "app")")
        
        // Notify the main app about the request
        notifyMainApp(event: "access_requested", target: application.bundleIdentifier ?? "unknown")
        
        // Dismiss the shield (user will be notified when approved)
        dismissShield()
    }
    
    private func handleSecondaryButton(for application: Application) {
        // Handle "Dismiss" button press
        // Simply close the shield and return to home screen
        dismissShield()
    }
    
    private func handleWebDomainPrimaryButton(for webDomain: WebDomain) {
        print("AIGIS: Access requested for \(webDomain.domain ?? "website")")
        notifyMainApp(event: "access_requested", target: webDomain.domain ?? "unknown")
        dismissShield()
    }
    
    private func handleWebDomainSecondaryButton(for webDomain: WebDomain) {
        // Go back - just dismiss the shield
        dismissShield()
    }
    
    private func dismissShield() {
        // The shield is automatically dismissed when the action is handled
        // This method exists for clarity
    }
    
    private func notifyMainApp(event: String, target: String) {
        // Use Darwin notifications or shared UserDefaults to communicate with main app
        if let sharedDefaults = UserDefaults(suiteName: "group.com.aigis.ios.AIGIS") {
            sharedDefaults.set(target, forKey: "shield_request_target")
            sharedDefaults.set(event, forKey: "shield_request_type")
            sharedDefaults.set(Date(), forKey: "shield_request_timestamp")
        }
        
        let notificationCenter = CFNotificationCenterGetDarwinNotifyCenter()
        let notificationName = CFNotificationName("com.aigis.ios.AIGIS.shield_action" as CFString)
        
        CFNotificationCenterPostNotification(
            notificationCenter,
            notificationName,
            nil,
            nil,
            true
        )
    }
}

// MARK: - Additional Shield Types

extension ShieldConfiguration {
    
    /// Creates a shield configuration for schedule-based blocking (downtime)
    static func downtimeConfiguration() -> ShieldConfiguration {
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterialDark,
            backgroundColor: UIColor(red: 0.15, green: 0.18, blue: 0.30, alpha: 1.0),
            title: ShieldConfiguration.Text(
                "Scheduled Downtime",
                font: .systemFont(ofSize: 28, weight: .bold),
                color: .white
            ),
            subtitle: ShieldConfiguration.Text(
                "This app is unavailable during scheduled downtime.",
                font: .systemFont(ofSize: 16, weight: .regular),
                color: .lightGray
            ),
            primaryButtonLabel: ShieldConfiguration.Text(
                "Request Exception",
                font: .systemFont(ofSize: 17, weight: .semibold),
                color: .white
            ),
            primaryButtonBackgroundColor: UIColor(red: 0.35, green: 0.40, blue: 0.95, alpha: 1.0),
            secondaryButtonLabel: ShieldConfiguration.Text(
                "Dismiss",
                font: .systemFont(ofSize: 17, weight: .regular),
                color: .lightGray
            )
        )
    }
    
    /// Creates a shield configuration for AI app blocking
    static func aiAppBlockedConfiguration(appName: String) -> ShieldConfiguration {
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterialDark,
            backgroundColor: UIColor(red: 0.20, green: 0.15, blue: 0.30, alpha: 1.0),
            icon: UIImage(systemName: "brain.head.profile"),
            title: ShieldConfiguration.Text(
                "AI App Blocked",
                font: .systemFont(ofSize: 28, weight: .bold),
                color: .white
            ),
            subtitle: ShieldConfiguration.Text(
                "\(appName) is blocked. Use AIGIS Safe AI Portal for supervised AI access.",
                font: .systemFont(ofSize: 16, weight: .regular),
                color: .lightGray
            ),
            primaryButtonLabel: ShieldConfiguration.Text(
                "Open Safe Portal",
                font: .systemFont(ofSize: 17, weight: .semibold),
                color: .white
            ),
            primaryButtonBackgroundColor: UIColor(red: 0.35, green: 0.40, blue: 0.95, alpha: 1.0),
            secondaryButtonLabel: ShieldConfiguration.Text(
                "Dismiss",
                font: .systemFont(ofSize: 17, weight: .regular),
                color: .lightGray
            )
        )
    }
}