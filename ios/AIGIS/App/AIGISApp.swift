//
//  AIGISApp.swift
//  AIGIS
//
//  AIGIS iOS Consumer Tier - Main App Entry Point
//

import SwiftUI
import FamilyControls

@main
struct AIGISApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    @StateObject private var authManager = AuthorizationManager.shared
    @StateObject private var policyStore = PolicyStore.shared
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authManager)
                .environmentObject(policyStore)
        }
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Configure appearance
        configureAppearance()
        
        // Register for remote notifications (admin commands)
        registerForPushNotifications()
        
        return true
    }
    
    private func configureAppearance() {
        // Set up custom appearance if needed
        UINavigationBar.appearance().tintColor = .systemIndigo
    }
    
    private func registerForPushNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            if granted {
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
    }
    
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        // Send device token to AIGIS backend
        let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        Task {
            await DeviceSyncService.shared.registerDeviceToken(tokenString)
        }
    }
}
