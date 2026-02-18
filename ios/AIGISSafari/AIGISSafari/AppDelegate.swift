//
//  AppDelegate.swift
//  AIGISSafari
//
//  AI Guardian & Insight System for Safari
//

import UIKit
import SafariServices

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    
    var window: UIWindow?
    
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        
        // Configure app appearance
        configureAppearance()
        
        // Register for notifications
        registerForNotifications()
        
        return true
    }
    
    // MARK: UISceneSession Lifecycle
    
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
    
    func application(
        _ application: UIApplication,
        didDiscardSceneSessions sceneSessions: Set<UISceneSession>
    ) {
        // Called when the user discards a scene session
    }
    
    // MARK: - Configuration
    
    private func configureAppearance() {
        // Configure navigation bar appearance
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor.systemIndigo
        appearance.titleTextAttributes = [.foregroundColor: UIColor.white]
        appearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
    }
    
    private func registerForNotifications() {
        // Register for AIGIS internal notifications
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAIGISEvent(_:)),
            name: .aigisEventReceived,
            object: nil
        )
    }
    
    @objc private func handleAIGISEvent(_ notification: Notification) {
        if let event = notification.object as? AIGISEvent {
            AIGISLogger.shared.log(event: event)
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let aigisEventReceived = Notification.Name("com.aigis.eventReceived")
    static let aigisPolicyUpdated = Notification.Name("com.aigis.policyUpdated")
    static let aigisBlockRequested = Notification.Name("com.aigis.blockRequested")
}