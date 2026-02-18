//
//  ContentView.swift
//  AIGIS
//
//  Main content view with navigation
//

import SwiftUI
import FamilyControls

struct ContentView: View {
    @EnvironmentObject var authManager: AuthorizationManager
    @EnvironmentObject var policyStore: PolicyStore
    
    var body: some View {
        Group {
            switch authManager.authorizationState {
            case .notDetermined:
                OnboardingView()
            case .denied:
                AuthorizationDeniedView()
            case .authorized:
                MainTabView()
            }
        }
    }
}

// MARK: - Main Tab View

struct MainTabView: View {
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "shield.checkered")
                }
                .tag(0)
            
            AppRestrictionsView()
                .tabItem {
                    Label("Apps", systemImage: "app.badge.checkmark")
                }
                .tag(1)
            
            WebFilteringView()
                .tabItem {
                    Label("Web", systemImage: "network")
                }
                .tag(2)
            
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(3)
        }
        .accentColor(.indigo)
    }
}

// MARK: - Authorization Denied View

struct AuthorizationDeniedView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.shield")
                .font(.system(size: 60))
                .foregroundColor(.orange)
            
            Text("Authorization Required")
                .font(.title)
                .fontWeight(.bold)
            
            Text("AIGIS needs Screen Time authorization to protect this device. Please enable it in Settings.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.indigo)
            .padding(.top)
        }
        .padding()
    }
}

// MARK: - Preview

#Preview {
    ContentView()
        .environmentObject(AuthorizationManager.shared)
        .environmentObject(PolicyStore.shared)
}
