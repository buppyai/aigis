//
//  AuthorizationManager.swift
//  AIGIS
//
//  Enhanced FamilyControls authorization management
//

import Foundation
import FamilyControls
import ManagedSettings

@MainActor
class AuthorizationManager: ObservableObject {
    static let shared = AuthorizationManager()
    
    @Published var authorizationState: AuthorizationState = .notDetermined
    @Published var isRequestingAuthorization = false
    @Published var lastError: AuthorizationError?
    
    private let center = AuthorizationCenter.shared
    private let userDefaults = UserDefaults.standard
    private let authStateKey = "aigis_authorization_state"
    
    private init() {
        // Load cached state first for immediate UI response
        loadCachedAuthorizationState()
        // Then verify actual status
        Task {
            await verifyAuthorizationStatus()
        }
    }
    
    // MARK: - Authorization State
    
    enum AuthorizationState: String, Codable {
        case notDetermined
        case denied
        case authorized
    }
    
    enum AuthorizationError: Error, LocalizedError {
        case deniedByUser
        case parentalControlsUnavailable
        case alreadyRequesting
        case systemError(Error)
        
        var errorDescription: String? {
            switch self {
            case .deniedByUser:
                return "Screen Time access was denied. AIGIS needs this permission to protect the device."
            case .parentalControlsUnavailable:
                return "Screen Time features are not available on this device."
            case .alreadyRequesting:
                return "Authorization request is already in progress."
            case .systemError(let error):
                return "System error: \(error.localizedDescription)"
            }
        }
    }
    
    // MARK: - State Management
    
    private func loadCachedAuthorizationState() {
        if let rawValue = userDefaults.string(forKey: authStateKey),
           let cachedState = AuthorizationState(rawValue: rawValue) {
            self.authorizationState = cachedState
        }
    }
    
    private func saveAuthorizationState(_ state: AuthorizationState) {
        userDefaults.set(state.rawValue, forKey: authStateKey)
    }
    
    // MARK: - Authorization Verification
    
    /// Verifies the actual authorization status by attempting to access ManagedSettings
    func verifyAuthorizationStatus() async {
        do {
            // Try to access the shield settings - this will throw if not authorized
            let store = ManagedSettingsStore()
            _ = store.shield.applications
            
            // If we get here, we're authorized
            await MainActor.run {
                authorizationState = .authorized
                saveAuthorizationState(.authorized)
            }
        } catch {
            await MainActor.run {
                // Check if this is a denial or just not determined
                if let nsError = error as NSError?,
                   nsError.domain == "FamilyControlsErrorDomain" {
                    switch nsError.code {
                    case 1: // Not authorized
                        authorizationState = .notDetermined
                    case 2: // Denied
                        authorizationState = .denied
                        saveAuthorizationState(.denied)
                    default:
                        authorizationState = .notDetermined
                    }
                } else {
                    authorizationState = .notDetermined
                }
            }
        }
    }
    
    /// Requests FamilyControls authorization from the user
    func requestAuthorization() async throws {
        guard !isRequestingAuthorization else {
            throw AuthorizationError.alreadyRequesting
        }
        
        await MainActor.run {
            isRequestingAuthorization = true
            lastError = nil
        }
        
        defer {
            Task { @MainActor in
                isRequestingAuthorization = false
            }
        }
        
        do {
            // Request authorization for individual use (consumer tier)
            try await center.requestAuthorization(for: .individual)
            
            await MainActor.run {
                authorizationState = .authorized
                saveAuthorizationState(.authorized)
            }
        } catch {
            await MainActor.run {
                let authError: AuthorizationError
                if let nsError = error as NSError? {
                    switch nsError.code {
                    case 2: // Denied
                        authError = .deniedByUser
                        authorizationState = .denied
                    default:
                        authError = .systemError(error)
                        authorizationState = .denied
                    }
                } else {
                    authError = .systemError(error)
                    authorizationState = .denied
                }
                
                lastError = authError
                saveAuthorizationState(.denied)
            }
            throw error
        }
    }
    
    /// Opens the app's settings page in system Settings
    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    
    /// Resets authorization state (useful for testing)
    func resetAuthorizationState() {
        authorizationState = .notDetermined
        lastError = nil
        userDefaults.removeObject(forKey: authStateKey)
    }
    
    // MARK: - Authorization Status Checks
    
    var isAuthorized: Bool {
        authorizationState == .authorized
    }
    
    var isDenied: Bool {
        authorizationState == .denied
    }
    
    var needsAuthorization: Bool {
        authorizationState == .notDetermined
    }
}