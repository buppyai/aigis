//
//  OnboardingView.swift
//  AIGIS
//
//  Initial setup and authorization flow
//

import SwiftUI
import FamilyControls

struct OnboardingView: View {
    @EnvironmentObject var authManager: AuthorizationManager
    @State private var currentStep = 0
    @State private var isRequestingAuth = false
    @State private var authError: Error?
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress indicator
            ProgressView(value: Double(currentStep + 1), total: 3)
                .padding()
            
            // Step content
            TabView(selection: $currentStep) {
                WelcomeStepView()
                    .tag(0)
                
                AuthorizationStepView(
                    isRequestingAuth: $isRequestingAuth,
                    authError: $authError,
                    onRequestAuth: requestAuthorization
                )
                .tag(1)
                
                SetupCompleteView()
                    .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            
            // Navigation buttons
            HStack {
                if currentStep > 0 {
                    Button("Back") {
                        withAnimation {
                            currentStep -= 1
                        }
                    }
                    .buttonStyle(.bordered)
                }
                
                Spacer()
                
                if currentStep < 2 {
                    Button("Next") {
                        withAnimation {
                            currentStep += 1
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(currentStep == 1 && authManager.authorizationState != .authorized)
                }
            }
            .padding()
        }
    }
    
    private func requestAuthorization() {
        isRequestingAuth = true
        authError = nil
        
        Task {
            do {
                try await authManager.requestAuthorization()
                // Move to next step on success
                withAnimation {
                    currentStep = 2
                }
            } catch {
                authError = error
            }
            isRequestingAuth = false
        }
    }
}

// MARK: - Welcome Step

struct WelcomeStepView: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "shield.checkered")
                .font(.system(size: 80))
                .foregroundStyle(.indigo)
            
            Text("Welcome to AIGIS")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("AI-Guided Integrity System")
                .font(.title3)
                .foregroundStyle(.secondary)
            
            VStack(alignment: .leading, spacing: 16) {
                FeatureRow(icon: "app.badge.checkmark", text: "Block unsafe apps and websites")
                FeatureRow(icon: "network", text: "Filter AI services and content")
                FeatureRow(icon: "clock.arrow.circlepath", text: "Set healthy time schedules")
                FeatureRow(icon: "eye.fill", text: "Monitor activity safely")
            }
            .padding(.horizontal)
            .padding(.top)
            
            Spacer()
        }
        .padding()
    }
}

// MARK: - Authorization Step

struct AuthorizationStepView: View {
    @Binding var isRequestingAuth: Bool
    @Binding var authError: Error?
    let onRequestAuth: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 80))
                .foregroundStyle(.orange)
            
            Text("Authorization Required")
                .font(.title)
                .fontWeight(.bold)
            
            Text("AIGIS needs permission to help protect this device using Screen Time features.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            
            VStack(alignment: .leading, spacing: 12) {
                Text("This allows AIGIS to:")
                    .fontWeight(.semibold)
                
                Label("Block specific apps", systemImage: "checkmark.circle.fill")
                Label("Filter websites", systemImage: "checkmark.circle.fill")
                Label("Set app time limits", systemImage: "checkmark.circle.fill")
            }
            .padding()
            .background(Color(.secondarySystemBackground))
            .cornerRadius(12)
            .padding(.horizontal)
            
            if let error = authError {
                Text("Authorization failed: \(error.localizedDescription)")
                    .foregroundStyle(.red)
                    .font(.caption)
            }
            
            Button {
                onRequestAuth()
            } label: {
                if isRequestingAuth {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Text("Authorize Screen Time")
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.indigo)
            .disabled(isRequestingAuth)
            .padding(.top)
            
            Spacer()
        }
        .padding()
    }
}

// MARK: - Setup Complete Step

struct SetupCompleteView: View {
    @EnvironmentObject var policyStore: PolicyStore
    
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green)
            
            Text("Setup Complete!")
                .font(.title)
                .fontWeight(.bold)
            
            Text("AIGIS is now protecting this device.")
                .foregroundStyle(.secondary)
            
            VStack(spacing: 12) {
                Button("Apply Child-Safe Policy") {
                    Task {
                        await policyStore.applyPolicy(PolicyStore.childSafePolicy)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
                
                Button("Apply Teen Policy") {
                    Task {
                        await policyStore.applyPolicy(PolicyStore.teenPolicy)
                    }
                }
                .buttonStyle(.bordered)
            }
            .padding(.top)
            
            Spacer()
        }
        .padding()
    }
}

// MARK: - Feature Row

struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.indigo)
                .frame(width: 32)
            
            Text(text)
                .font(.body)
            
            Spacer()
        }
    }
}

// MARK: - Preview

#Preview {
    OnboardingView()
        .environmentObject(AuthorizationManager.shared)
        .environmentObject(PolicyStore.shared)
}
